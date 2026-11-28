"""Efekty magii: znacznik overrideFx (nifloader – węzły z pierwszym NiTexturingProperty korzenia), modele efektów
z MGEF w eksporcie (objects.json) i tekstury cząsteczek PTEX."""
from types import SimpleNamespace

from mwconv.gltf import read_glb
from mwconv.nif.reader import parse
from mwconv.nif.writer import NifBuilder
from mwconv.nif2gltf import NifToGltf
from mwconv.pipeline import VFX_CONVERTER, MODEL_CONVERTER, KF_CONVERTER, _magic_particle_textures, _magic_vfx, converter_for
from mwconv.synthetic import box


def _fx_nif() -> bytes:
    nb = NifBuilder()
    src = nb.add("NiSourceTexture", name="", file="tx_a.tga")
    tp = nb.add("NiTexturingProperty", name="", textures={"base": {"source": src}})
    src2 = nb.add("NiSourceTexture", name="", file="tx_b.tga")
    tp2 = nb.add("NiTexturingProperty", name="", textures={"base": {"source": src2}})
    V, N, UV, T = box((8, 8, 8), (0, 0, 4))
    d = nb.add("NiTriShapeData", vertices=V, normals=N, uvs=[UV], triangles=T)
    same = nb.add("NiTriShape", name="tri same", data=d, properties=[tp])
    other = nb.add("NiTriShape", name="tri other", data=d, properties=[tp2])
    inner = nb.add("NiNode", name="Inner", properties=[tp], children=[other])
    root = nb.add("NiNode", name="FxRoot", properties=[tp], children=[same, inner])
    nb.roots = [root]
    return nb.to_bytes()


def _extras(doc, name):
    for n in doc["nodes"]:
        if n.get("extras", {}).get("mw_name") == name:
            return n["extras"]
    raise KeyError(name)


def test_override_fx_marks_nodes_sharing_root_texturing_property():
    glb, rep = NifToGltf(parse(_fx_nif(), "fx.nif"), "fx.nif", lambda n: None).convert()
    doc, _ = read_glb(glb)
    assert not _extras(doc, "FxRoot").get("mw_override_fx")          # korzeń sam nie jest oznaczany
    assert _extras(doc, "tri same").get("mw_override_fx") is True
    assert _extras(doc, "Inner").get("mw_override_fx") is True
    assert not _extras(doc, "tri other").get("mw_override_fx")


def test_vfx_converter_version_only_for_effect_meshes():
    assert converter_for("meshes/e/magic_cast_dst.nif", MODEL_CONVERTER) == VFX_CONVERTER
    assert converter_for("meshes/x/house.nif", MODEL_CONVERTER) == MODEL_CONVERTER
    assert converter_for("meshes/e/x.kf", MODEL_CONVERTER) == KF_CONVERTER
    from mwconv import pipeline
    pipeline.VFX_MODELS.add("meshes/w/magic_target_dst.nif")
    try:
        assert converter_for("meshes/w/magic_target_dst.nif", MODEL_CONVERTER) == VFX_CONVERTER
        assert converter_for("meshes/w/w_dagger.nif", MODEL_CONVERTER) == MODEL_CONVERTER
    finally:
        pipeline.VFX_MODELS.clear()


def test_magic_vfx_objects_and_particle_textures():
    world = SimpleNamespace(
        records={"MGEF": {"14": {"cast_vfx": "VFX_DestructCast", "bolt_vfx": "VFX_DestructBolt", "hit_vfx": "VFX_Missing",
                                 "particle": "vfx_firealpha00A.tga"},
                          "1": {"particle": "missing.tga"}}},
        objects={"vfx_destructcast": {}, "vfx_destructbolt": {}, "vfx_defaultcast": {}, "vfx_hands": {},
                 "vfx_multiple3": {}, "chair": {}})
    assert _magic_vfx(world) == {"vfx_destructcast", "vfx_destructbolt", "vfx_defaultcast", "vfx_hands", "vfx_multiple3"}
    vfs = SimpleNamespace(resolve_texture=lambda n: "textures/vfx_firealpha00a.tga" if "fire" in n.lower() else None)
    assert _magic_particle_textures(world, vfs) == {"textures/vfx_firealpha00a.tga"}
