"""NIF → glTF: odczyt, geometria, skala, orientacja, materiały, transformacje, skin, animacje."""

import math

import numpy as np
import pytest

from mwconv import coords
from mwconv.gltf import accessor_array, read_glb
from mwconv.nif.reader import parse
from mwconv.nif2gltf import NifToGltf, TextureRef
from mwconv.synthetic import MODELS, make_hut, make_skinned, make_windmill

U = coords.UNITS_PER_METER


def conv(data, name="m.nif"):
    nif = parse(data, name)
    glb, rep = NifToGltf(nif, name, lambda n: TextureRef("../textures/" + n.lower(), source_path=n)).convert()
    doc, binc = read_glb(glb)
    return nif, doc, binc, rep


def node_by_name(doc, name):
    for i, n in enumerate(doc["nodes"]):
        if n.get("extras", {}).get("mw_name") == name:
            return i, n
    raise KeyError(name)


def world_matrices(doc):
    """Macierze świata węzłów glTF (4×4)."""
    parent = {}
    for i, n in enumerate(doc["nodes"]):
        for c in n.get("children", []):
            parent[c] = i

    def local(n):
        if "matrix" in n:
            return np.array(n["matrix"]).reshape(4, 4).T
        m = np.eye(4)
        q = n.get("rotation", [0, 0, 0, 1])
        s = n.get("scale", [1, 1, 1])
        m[:3, :3] = coords.quat_to_mat(q) @ np.diag(s)
        m[:3, 3] = n.get("translation", [0, 0, 0])
        return m

    out = {}

    def w(i):
        if i not in out:
            out[i] = (w(parent[i]) if i in parent else np.eye(4)) @ local(doc["nodes"][i])
        return out[i]

    for i in range(len(doc["nodes"])):
        w(i)
    return out


@pytest.mark.parametrize("model", sorted(MODELS))
def test_parse_byte_exact(model):
    data = MODELS[model]()
    nif = parse(data, model)
    assert nif.trailing == 0
    assert nif.blocks[0].type == "NiNode"


def test_hut_scale_orientation_and_bounds():
    nif, doc, binc, rep = conv(make_hut(), "test_hut.nif")
    # ściany 256 jedn. → 3.6576 m; dach z okapem ±144 jedn.; wysokość 192 + 96 = 288 jedn.
    assert rep.aabb_min[1] == pytest.approx(0.0, abs=1e-6)
    assert rep.aabb_max[1] == pytest.approx(288 / U, abs=1e-5)
    assert rep.aabb_max[0] == pytest.approx(144 / U, abs=1e-5)
    # ściany: dokładnie 3.6576 m szerokości
    i, n = node_by_name(doc, "tri walls")
    pos = accessor_array(doc, binc, doc["meshes"][n["mesh"]]["primitives"][0]["attributes"]["POSITION"])
    assert pos[:, 0].max() - pos[:, 0].min() == pytest.approx(256 / U, abs=1e-5)
    assert pos[:, 1].max() == pytest.approx(192 / U, abs=1e-5)  # Z (góra) MW → Y Godota


def test_axis_mapping_north_is_minus_z():
    # wierzchołek na północ (+Y MW) musi trafić na -Z w Godocie
    p = coords.pos_to_godot([0, 100, 0])
    assert p == pytest.approx([0, 0, -100 / U])
    p = coords.pos_to_godot([0, 0, 70])
    assert p[1] == pytest.approx(70 / U)


def test_normals_and_winding_consistent():
    nif, doc, binc, rep = conv(make_hut(), "test_hut.nif")
    i, n = node_by_name(doc, "tri walls")
    prim = doc["meshes"][n["mesh"]]["primitives"][0]
    pos = accessor_array(doc, binc, prim["attributes"]["POSITION"])
    nrm = accessor_array(doc, binc, prim["attributes"]["NORMAL"])
    idx = accessor_array(doc, binc, prim["indices"]).reshape(-1, 3)
    for a, b, c in idx:
        fn = np.cross(pos[b] - pos[a], pos[c] - pos[a])
        assert np.dot(fn, nrm[a]) > 0, "nawinięcie CCW musi zgadzać się z normalną"


def test_node_transform_converted():
    nif, doc, binc, rep = conv(make_hut(), "test_hut.nif")
    i, n = node_by_name(doc, "SignNode")
    assert n["translation"] == pytest.approx([100 / U, 150 / U, 160 / U], abs=1e-6)
    assert n["scale"] == pytest.approx([1.5] * 3)
    # 30° wokół Z (MW) = 30° wokół Y (Godot), ten sam zwrot
    q = n["rotation"]
    assert q == pytest.approx([0, math.sin(math.radians(15)), 0, math.cos(math.radians(15))], abs=1e-6)


def test_materials_alpha_doublesided_vertex_colors_and_collision():
    nif, doc, binc, rep = conv(make_hut(), "test_hut.nif")
    mats = doc["materials"]
    i, sign = node_by_name(doc, "tri sign")
    m = mats[doc["meshes"][sign["mesh"]]["primitives"][0]["material"]]
    assert m["alphaMode"] == "MASK" and m["alphaCutoff"] == pytest.approx(128 / 255, abs=1e-6)
    assert m.get("doubleSided") is True
    assert "baseColorTexture" in m["pbrMetallicRoughness"]
    i, roof = node_by_name(doc, "tri roof")
    prim = doc["meshes"][roof["mesh"]]["primitives"][0]
    assert "COLOR_0" in prim["attributes"]
    assert mats[prim["material"]].get("doubleSided") is True
    # marker edytora pominięty, kolizja oznaczona i bez materiału
    assert any(s["reason"].startswith("editor marker") for s in rep.skipped_shapes)
    i, col = node_by_name(doc, "tri collision")
    assert col["extras"]["mw_collision"] is True
    assert "material" not in doc["meshes"][col["mesh"]]["primitives"][0]
    assert rep.collision_meshes == 1
    uris = {im["uri"] for im in doc["images"]}
    assert "../textures/tx_synth_sign.tga" in uris


def test_skin_bind_pose_matches_rigid():
    nif, doc, binc, rep = conv(make_skinned(), "test_skinned.nif")
    assert rep.skins == 1
    wm = world_matrices(doc)
    i, tube = node_by_name(doc, "tri tube")
    prim = doc["meshes"][tube["mesh"]]["primitives"][0]
    pos = accessor_array(doc, binc, prim["attributes"]["POSITION"]).astype(np.float64)
    J = accessor_array(doc, binc, prim["attributes"]["JOINTS_0"])
    Wt = accessor_array(doc, binc, prim["attributes"]["WEIGHTS_0"])
    skin = doc["skins"][tube["skin"]]
    ibm = accessor_array(doc, binc, skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    joint_mats = [wm[j] @ ibm[k] for k, j in enumerate(skin["joints"])]
    for v, jj, ww in zip(pos, J, Wt):
        p = sum(w * (joint_mats[j] @ np.r_[v, 1])[:3] for j, w in zip(jj, ww))
        # geometria rury jest w korzeniu bez transformacji ⇒ wynik = pozycja w GLB
        assert p == pytest.approx(v, abs=1e-5)
    assert np.allclose(Wt.sum(axis=1), 1.0, atol=1e-6)


def test_animation_rotation_axis_converted():
    nif, doc, binc, rep = conv(make_windmill(), "test_windmill.nif")
    assert rep.animations == 1
    anim = doc["animations"][0]
    i, blades = node_by_name(doc, "Blades")
    rot = [c for c in anim["channels"] if c["target"]["node"] == i and c["target"]["path"] == "rotation"][0]
    smp = anim["samplers"][rot["sampler"]]
    q = accessor_array(doc, binc, smp["output"])
    # 90° wokół +Y MW = 90° wokół -Z Godota
    s = math.sin(math.radians(45))
    assert q[1] == pytest.approx([0, 0, -s, s], abs=1e-6)
    tr = [c for c in anim["channels"] if c["target"]["node"] == i and c["target"]["path"] == "translation"][0]
    smp = anim["samplers"][tr["sampler"]]
    assert smp["interpolation"] == "CUBICSPLINE"
    out = accessor_array(doc, binc, smp["output"]).reshape(-1, 3, 3)
    assert out[1, 1] == pytest.approx(coords.pos_to_godot([0, -64, 360]), abs=1e-6)
    assert anim["extras"]["mw_text_keys"][0] == [0.0, "Idle: Start"]


def test_ref_rotation_roundtrip_and_sign():
    rng = np.random.default_rng(3)
    for _ in range(50):
        rot = tuple(rng.uniform(-1.4, 1.4, 3))
        R = coords.mw_ref_rotation(rot)
        assert coords.mw_ref_rotation(coords.mw_ref_rotation_inverse(R)) == pytest.approx(R, abs=1e-9)
    # rz = +90°: obrót zgodny z ruchem wskazówek zegara widziany z góry: +X → -Y
    R = coords.mw_ref_rotation((0, 0, math.pi / 2))
    assert R @ [1, 0, 0] == pytest.approx([0, -1, 0], abs=1e-12)


def _vc_shape(vc_mode, light_mode, colors=True):
    """Skrzynka z NiMaterialProperty i (opcjonalnie) NiVertexColorProperty – tryby kolorów wierzchołków."""
    from mwconv.nif.writer import NifBuilder
    from mwconv.synthetic import box
    nb = NifBuilder()
    root = nb.add("NiNode", name="vc_test")
    V, N, UV, T = box((64, 64, 64), (0, 0, 32))
    col = np.tile(np.array([[0.2, 0.4, 0.6, 1.0]], np.float32), (len(V), 1)) if colors else None
    d = nb.add("NiTriShapeData", vertices=V, normals=N, uvs=[UV], triangles=T, colors=col)
    mat = nb.add("NiMaterialProperty", name="m", ambient=(0.5, 0.5, 0.5), diffuse=(0.7, 0.6, 0.5),
                 specular=(0, 0, 0), emissive=(0.1, 0.0, 0.0), glossiness=10.0, alpha=0.8)
    props = [mat]
    if vc_mode is not None:
        props.append(nb.add("NiVertexColorProperty", name="", vertex_mode=vc_mode, lighting_mode=light_mode))
    sh = nb.add("NiTriShape", name="tri vc", data=d, properties=props)
    nb.set(root, children=[sh])
    return nb.to_bytes()


@pytest.mark.parametrize("vc_mode,light_mode,colors,mode,emissive,missing,has_color", [
    (None, 1, True, "amb_diff", False, None, True),       # bez właściwości: AMBIENT_AND_DIFFUSE z kolorami
    (None, 1, False, "off", False, None, False),          # bez właściwości i bez kolorów: OFF
    (0, 1, True, "off", False, None, False),              # SrcIgnore
    (1, 1, True, "emission", False, None, True),          # SrcEmissive: kolory jako emisja
    (2, 1, True, "amb_diff", False, None, True),          # SrcAmbDif + EmiAmbDif
    (2, 0, True, "off", True, None, False),               # SrcAmbDif + Emissive: OFF, diffuse/ambient 0
    (2, 1, False, "off", False, "amb_diff", False),       # brak kolorów: ambient/diffuse = 1
    (1, 1, False, "off", False, "emission", False),       # brak kolorów: emisja = 1
])
def test_vertex_color_modes_like_openmw(vc_mode, light_mode, colors, mode, emissive, missing, has_color):
    from mwconv.nif2gltf import vertex_color_mode
    prop = None if vc_mode is None else {"vertex_mode": vc_mode, "lighting_mode": light_mode}
    r = vertex_color_mode(prop, colors)
    assert (r["mode"], r["light_emissive"], r["missing"]) == (mode, emissive, missing)
    nif, doc, binc, rep = conv(_vc_shape(vc_mode, light_mode, colors), "vc.nif")
    i, n = node_by_name(doc, "tri vc")
    prim = doc["meshes"][n["mesh"]]["primitives"][0]
    ex = doc["materials"][prim["material"]]["extras"]
    assert ("COLOR_0" in prim["attributes"]) == has_color
    assert ex["mw_color_mode"] == mode
    assert ex.get("mw_light_emissive", False) == emissive
    assert ex.get("mw_vc_missing") == missing


def test_switch_nodes_exported_hidden_and_without_collision():
    """NightDaySwitch/HerbalismSwitch: wszystkie stany w pliku, dalsze ukryte i bez kolizji (BulletNifLoader)."""
    from mwconv.nif.writer import NifBuilder
    from mwconv.synthetic_actor import _shape
    nb = NifBuilder()
    root = nb.add("NiNode", name="switch")
    bars = [_shape(nb, f"Tri bar{i}", (40, 40, 40), (0, 0, 20)) for i in range(3)]
    nb.set(root, children=[nb.add("NiSwitchNode", name="NightDaySwitch", children=bars, initial_index=0)])
    _nif, doc, _bin, _rep = conv(nb.to_bytes(), "switch.nif")
    _i, sw = node_by_name(doc, "NightDaySwitch")
    kids = [doc["nodes"][c].get("extras", {}) for c in sw["children"]]
    assert len(kids) == 3
    assert not kids[0].get("mw_hidden") and not kids[0].get("mw_no_collision")
    assert all(k.get("mw_hidden") and k.get("mw_no_collision") and not k.get("mw_flag_hidden") for k in kids[1:])


def test_curve_sampling_matches_openmw_hermite_and_tcb():
    """Klucze kwadratowe i TBC: przebieg jak controller.hpp interpolate i nifkey.hpp generateTCBTangents (skrzekacz –
    trzy klucze przesunięcia korzenia, prędkość lotu wynika z krzywej, nie z cięciw)."""
    from mwconv.nif2gltf import _tbc_tangents, sample_hermite
    ts, v = sample_hermite([0.0, 1.0], [[0.0], [10.0]], [[0.0], [0.0]], [[20.0], [0.0]])
    assert len(ts) == 31 and v[0, 0] == 0 and v[-1, 0] == 10
    t = ts[10]
    assert v[10, 0] == pytest.approx(10 * (-2 * t**3 + 3 * t**2) + 20 * (t**3 - 2 * t**2 + t))
    ts, v = sample_hermite([0.0, 1.0, 3.0], [[0.0], [1.0], [3.0]], [[1.0], [1.0], [2.0]], [[1.0], [2.0], [2.0]])
    assert len(ts) == 3                                   # odcinek prosty – bez dodatkowych kluczy
    tin, tout = _tbc_tangents([0.0, 1.0, 3.0], [[0.0], [2.0], [3.0]], [[0, 0, 0]] * 3)
    assert tin[:, 0].tolist() == pytest.approx([2.0, 1.0, 1.0]) and tout[:, 0].tolist() == pytest.approx([2.0, 2.0, 1.0])


def test_model_cache_013_reused_only_without_curves_and_switches():
    from mwconv import pipeline as P
    from mwconv.nif.writer import NifBuilder

    class V:
        def __init__(self, d): self.d = d
        def read(self, k): return self.d

    assert P._converter_ok("nif2gltf-0.1.3", P.MODEL_CONVERTER, V(make_hut()), "meshes/a.nif")
    assert not P._converter_ok("nif2gltf-0.1.3", P.MODEL_CONVERTER, V(make_windmill()), "meshes/b.nif")   # Hermite
    nb = NifBuilder()
    root = nb.add("NiNode", name="r")
    nb.set(root, children=[nb.add("NiSwitchNode", name="NightDaySwitch", children=[], initial_index=0)])
    assert not P._converter_ok("nif2gltf-0.1.3", P.MODEL_CONVERTER, V(nb.to_bytes()), "meshes/c.nif")


def test_particle_models_are_reconverted_for_material():
    """Modele z cząstkami sprzed 0.1.8 mogły nie mieć mw_particles.material – nie wolno ich przenosić bez konwersji."""
    from mwconv import pipeline as pl
    from mwconv.nif.reader import Block, NifFile

    class V:
        def read(self, key):
            return key.encode()

    def fake(data, key):
        t = "NiRotatingParticles" if "snow" in key else "NiTriShape"
        return NifFile(version=0x04000002, header="", blocks=[Block(index=0, type=t, f={})], roots=[0])
    old, pl.parse = pl.parse, fake
    try:
        for prev in ("nif2gltf-0.1.3", "nif2gltf-0.1.6"):
            assert not pl._converter_ok(prev, pl.MODEL_CONVERTER, V(), "meshes/snow.nif")
            assert pl._converter_ok(prev, pl.MODEL_CONVERTER, V(), "meshes/rock.nif")
        for prev in ("nif2gltf-0.1.5", "nif2gltf-0.1.7"):
            assert not pl._converter_ok(prev, pl.VFX_CONVERTER, V(), "meshes/e/snow.nif")
            assert pl._converter_ok(prev, pl.VFX_CONVERTER, V(), "meshes/e/rock.nif")
    finally:
        pl.parse = old
