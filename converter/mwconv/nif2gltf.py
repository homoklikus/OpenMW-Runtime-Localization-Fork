"""Konwersja modelu NIF (Morrowind, 4.0.0.2) → glTF 2.0 (GLB).

Zasady (zgodne z tym, jak silnik gry interpretuje NIF-y):
* hierarchia węzłów zostaje zachowana 1:1 (każdy NiAVObject → węzeł glTF); oryginalna nazwa i numer
  bloku trafiają do `extras` (`mw_name`, `mw_block`), bo Godot może zmieniać nazwy duplikatów;
* współrzędne: Z-up/jednostki gry → Y-up/metry (coords.py) – przeliczane są wierzchołki, normalne,
  transformacje węzłów, macierze skinu i klatki kluczowe, a NIE dodawany jest węzeł-korzeń z obrotem;
* transformacja korzenia NiNode (rekord 0) jest zerowana jak w silniku (node.cpp), chyba że nazywa się „Bip01”;
  korzeń-kształt zachowuje transformację;
* właściwości (materiał, tekstury, alfa, stencil, kolor wierzchołków) są dziedziczone w dół drzewa;
* poddrzewo RootCollisionNode → węzły z `extras.mw_collision = true` (siatki bez materiału);
* wszystko, czego nie dało się bezstratnie przenieść, ląduje w raporcie diagnostycznym.
"""

from __future__ import annotations

import json
import math
from dataclasses import dataclass, field
from typing import Callable, Optional

import numpy as np

from . import controllers as ctl
from . import coords
from .gltf import ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER, FLOAT, UBYTE, UINT, USHORT, GltfBuilder
from .nif.reader import (NODE_TYPES, PARTICLE_TYPES, TRI_TYPES, Block, NifFile, controller_chain, extra_chain,
                         strips_to_triangles)

# NiAlphaProperty – funkcje mieszania (nif.xml AlphaFunction)
BLEND_NAMES = ["ONE", "ZERO", "SRC_COLOR", "INV_SRC_COLOR", "DEST_COLOR", "INV_DEST_COLOR", "SRC_ALPHA",
               "INV_SRC_ALPHA", "DEST_ALPHA", "INV_DEST_ALPHA", "SRC_ALPHA_SATURATE"]
TEST_NAMES = ["ALWAYS", "LESS", "EQUAL", "LEQUAL", "GREATER", "NOTEQUAL", "GEQUAL", "NEVER"]

GL_NEAREST, GL_LINEAR = 9728, 9729
GL_LINEAR_MIPMAP_LINEAR, GL_NEAREST_MIPMAP_NEAREST = 9987, 9984
GL_LINEAR_MIPMAP_NEAREST, GL_NEAREST_MIPMAP_LINEAR = 9985, 9986
GL_REPEAT, GL_CLAMP = 10497, 33071

C4 = np.eye(4)
C4[:3, :3] = coords.M * coords.SCALE
C4_INV = np.linalg.inv(C4)


def collision_nodes(nif) -> set:
    """NiNode::findRootCollisionNode (OpenMW 0.52): kolizją jest ostatnie dziecko korzenia typu RootCollisionNode;
    przy napisie „RCN” w danych korzenia – szukane w całym drzewie (od ostatniego dziecka). Inne węzły tego typu
    są zwykłą widoczną geometrią."""
    def find(b, recursive, seen):
        for c in reversed(b.get("children", []) or []):
            cb = nif.block(c) if c >= 0 else None
            if cb is None:
                continue
            if cb.type == "RootCollisionNode":
                return c
            if recursive and cb.type in NODE_TYPES and c not in seen:
                r = find(cb, True, seen | {c})
                if r is not None:
                    return r
        return None
    out = set()
    for r in nif.roots:
        b = nif.block(r)
        if b is None or b.type not in NODE_TYPES:
            continue
        rcn = any(e.type == "NiStringExtraData" and e.get("string") == "RCN" for e in extra_chain(nif, b.get("extra", -1)))
        c = find(b, rcn, {r})
        if c is not None:
            out.add(c)
    return out


def vertex_color_mode(prop: Optional[dict], has_colors: bool) -> dict:
    """NiVertexColorProperty → tryb jak applyMaterialProperties OpenMW 0.51: bez właściwości – AMBIENT_AND_DIFFUSE,
    gdy siatka ma kolory; SrcIgnore – OFF; SrcEmissive – EMISSION; SrcAmbDif – AMBIENT_AND_DIFFUSE albo (tryb
    oświetlenia Emissive) OFF z diffuse i ambient 0. Bez kolorów wierzchołków tryb wymagający kolorów daje kolor
    domyślny (ambient i diffuse = 1 albo emisja = 1) i OFF. Wynik: mode (off/amb_diff/emission – z kolorami),
    light_emissive, missing (tryb, którego kolorów brakowało)."""
    mode = "amb_diff" if has_colors else "off"
    light_emissive = False
    if prop is not None:
        vm = int(prop.get("vertex_mode", 2))
        if vm == 0:
            mode = "off"
        elif vm == 1:
            mode = "emission"
        else:
            if int(prop.get("lighting_mode", 1)) == 0:
                mode = "off"
                light_emissive = True
            else:
                mode = "amb_diff"
    missing = None
    if not has_colors:
        if mode in ("amb_diff", "emission") and prop is not None:
            missing = mode
        mode = "off"
    return {"mode": mode, "light_emissive": light_emissive, "missing": missing}
@dataclass

class TextureRef:
    uri: str              # ścieżka względem pliku GLB (np. "../textures/tx_wood.png")
    has_alpha: bool = False
    source_path: str = ""  # ścieżka w VFS gry


TextureResolver = Callable[[str], Optional[TextureRef]]


@dataclass
class Report:
    model: str
    ok: bool = True
    nodes: int = 0
    meshes: int = 0
    triangles: int = 0
    vertices: int = 0
    collision_meshes: int = 0
    materials: int = 0
    textures: list = field(default_factory=list)
    missing_textures: list = field(default_factory=list)
    animations: int = 0
    skins: int = 0
    aabb_min: Optional[list] = None
    aabb_max: Optional[list] = None
    aabb_mw_units: Optional[dict] = None
    lossy: list = field(default_factory=list)       # elementy przeniesione w przybliżeniu
    unsupported: list = field(default_factory=list)  # elementy pominięte
    skipped_shapes: list = field(default_factory=list)
    text_keys: list = field(default_factory=list)

    def note(self, kind: str, msg: str):
        lst = self.lossy if kind == "lossy" else self.unsupported
        if msg not in lst:
            lst.append(msg)

    def to_dict(self) -> dict:
        return dict(self.__dict__)


# Typy wczytywane przez Nif::NiNode::read (NiNode i pochodne) – tylko one mają zerowany korzeń.
NINODE_FAMILY = {"NiNode", "NiBillboardNode", "NiBSAnimationNode", "NiBSParticleNode", "RootCollisionNode",
                 "AvoidNode", "NiSwitchNode", "NiLODNode", "NiFltAnimationNode", "NiSortAdjustNode",
                 "NiCollisionSwitch"}


def root_discarded(b: Optional[Block], bi: int) -> bool:
    """Jak OpenMW (components/nif/node.cpp, NiNode::read): transformacja węzła NiNode o numerze rekordu 0 jest
    odrzucana, chyba że nazywa się „Bip01”. Korzeń-kształt (np. NiTriShape w częściach ciała z modów) zachowuje
    swoją transformację (nifloader.cpp: MatrixTransform)."""
    return b is not None and bi == 0 and b.type in NINODE_FAMILY and b.get("name", "").lower() != "bip01"


def _local_matrix_nif(b: Block, is_root: bool, bi: int = -1) -> np.ndarray:
    if is_root and root_discarded(b, bi):
        return np.eye(4)
    return coords.trs_matrix(b["translation"], b["rotation"], b["scale"])


def root_is_identity(nif) -> bool:
    """Czy transformacja korzenia jest jednostkowa (wtedy wynik nie zależy od zasady zerowania)."""
    r = nif.block(nif.roots[0]) if nif.roots else None
    if r is None or r.get("translation") is None:
        return True
    try:
        return bool(np.allclose(coords.trs_matrix(r["translation"], r["rotation"], r["scale"]), np.eye(4), atol=1e-6))
    except (KeyError, TypeError):
        return True


def root_is_discarded(nif) -> bool:
    """Czy silnik odrzuca transformację korzenia tego modelu (NiNode o numerze 0, nie Bip01)."""
    if not nif.roots:
        return False
    return root_discarded(nif.block(nif.roots[0]), nif.roots[0])


def _to_g4(m_nif: np.ndarray) -> np.ndarray:
    return C4 @ m_nif @ C4_INV


def _finite_colors(c) -> np.ndarray:
    """Kolory wierzchołków z NaN/Inf (25 modeli Tamriel Data): barwa 0 (clamp w shaderze GPU), krycie 1."""
    c = np.asarray(c, np.float32)
    return c if np.isfinite(c).all() else np.where(np.isfinite(c), c, np.array([0, 0, 0, 1], np.float32)[: c.shape[1]])


EXTRA_SLOTS = ("dark", "detail", "gloss", "bump", "decal0", "decal1", "decal2", "decal3")


def uv_order(textures: dict, count: int) -> list:
    """Kolejność zestawów UV w pliku wynikowym: pierwszy – zestaw tekstury podstawowej (materiał Godota i MWLit czytają
    ją z UV), dalej pozostałe według numeru, najwyżej 4 (UV, UV2, CUSTOM0.xy, CUSTOM0.zw). Nieistniejący numer = 0,
    jak nifloader.cpp („Out of bounds UV set”)."""
    def idx(slot):
        k = int((textures.get(slot) or {}).get("uv_set", 0))
        return k if k < count else 0
    if count == 0:
        return []
    order = [idx("base")] if "base" in textures else [0]
    used = {idx(k) for k in textures if k == "glow" or k in EXTRA_SLOTS}
    for k in sorted(range(count), key=lambda k: (k not in used and k > 1, k)):
        if k not in order and (k in used or k < 2):
            order.append(k)
    return order[:4]


class NifToGltf:
    def __init__(self, nif: NifFile, name: str, resolve_texture: Optional[TextureResolver] = None,
                 embed_name_extras: bool = True):
        self.nif = nif
        self.name = name
        self.resolve = resolve_texture or (lambda _n: None)
        self.g = GltfBuilder("mwconv (Morrowind NIF → glTF)")
        self.rep = Report(model=name)
        self.node_of_block: dict[int, int] = {}
        self.world_nif: dict[int, np.ndarray] = {}   # macierz świata węzła w układzie NIF (poza)
        self.material_cache: dict[str, int] = {}
        self.pending_skins: list[tuple[int, Block, Block, int]] = []  # (gltf mesh node, shape, skininst, nvert)
        self.markers = False
        self._embedded: dict[int, int] = {}
        self.pending_channels: list[tuple] = []  # (gltf node, path, times, values, interp)
        self.aabb = [np.full(3, np.inf), np.full(3, -np.inf)]
        self._coll_nodes = collision_nodes(self.nif)
        self._no_coll = 0            # > 0: poddrzewo dalszych dzieci przełącznika (bez kolizji)
        self._uv_map: dict = {}      # numer zestawu UV w NIF → w glTF (uv_order), bieżący kształt
        self._env: list = []         # stos map otoczenia (NiTextureEffect) węzłów nad bieżącym
        self.root_texturing = None   # pierwszy NiTexturingProperty korzenia (nifloader: mFirstRootTextureIndex)

    # ------------------------------------------------------------------------------------------
    def convert(self) -> tuple[bytes, Report]:
        nif = self.nif
        roots = nif.roots or ([0] if nif.blocks else [])
        if not roots:
            self.rep.ok = False
            self.rep.note("unsupported", "plik bez bloków")
            return self.g.to_glb(), self.rep
        root_block = nif.block(roots[0])
        # znacznik MRK w korzeniu ⇒ pomijamy siatki „tri editormarker*”
        if root_block is not None and root_block.type in NODE_TYPES:
            for e in extra_chain(nif, root_block.get("extra", -1)):
                if e.type == "NiStringExtraData" and e.get("string", "").upper().startswith("MRK"):
                    self.markers = True
                if e.type == "NiTextKeyExtraData":
                    self.rep.text_keys = [[float(t), s] for t, s in e.get("keys", [])]

        for ri, r in enumerate(roots):
            b = nif.block(r)
            if b is None or b.type not in NODE_TYPES | TRI_TYPES:
                if b is not None:
                    self.rep.note("unsupported", f"korzeń typu {b.type} pominięty")
                continue
            idx = self._visit(r, np.eye(4), {}, is_root=(ri == 0 and r == roots[0]), collision=False)
            if idx is not None:
                self.g.add_root(idx)

        self._build_skins()
        self._build_animations()
        if np.all(np.isfinite(self.aabb[0])):
            self.rep.aabb_min = [round(float(x), 6) for x in self.aabb[0]]
            self.rep.aabb_max = [round(float(x), 6) for x in self.aabb[1]]
            mn = coords.pos_from_godot(self.aabb[0])
            mx = coords.pos_from_godot(self.aabb[1])
            lo, hi = np.minimum(mn, mx), np.maximum(mn, mx)
            self.rep.aabb_mw_units = {"min": [round(float(x), 3) for x in lo], "max": [round(float(x), 3) for x in hi]}
        self.g.doc["scenes"][0]["name"] = self.name
        self.g.doc["scenes"][0]["extras"] = {
            "mw_source": self.name,
            "mw_text_keys": self.rep.text_keys,
            "mw_units_per_meter": coords.UNITS_PER_METER,
            "mw_aabb_min": self.rep.aabb_min, "mw_aabb_max": self.rep.aabb_max,
        }
        self.rep.materials = len(self.g.doc.get("materials", []))
        return self.g.to_glb(), self.rep

    # ------------------------------------------------------------------------------------------
    def _visit(self, bi: int, parent_world: np.ndarray, props: dict, is_root: bool, collision: bool,
               hidden: bool = False) -> Optional[int]:
        b = self.nif.block(bi)
        if b is None:
            return None
        if bi in self.node_of_block:
            self.rep.note("lossy", f"blok {bi} ma wielu rodziców – użyto pierwszego wystąpienia")
            return None
        t = b.type
        local = _local_matrix_nif(b, is_root, bi)
        world = parent_world @ local
        self.world_nif[bi] = world

        # właściwości dziedziczone
        props = dict(props)
        for pr in b.get("properties", []):
            pb = self.nif.block(pr)
            if pb is not None:
                props[pb.type] = pb

        extras = {"mw_name": b.get("name", ""), "mw_block": bi, "mw_type": t}
        # nifloader handleNode: pierwszy NiTexturingProperty korzenia; węzły z tą samą właściwością dostają
        # „overrideFx” – ich teksturę podmienia tekstura cząsteczek efektu magii (overrideFirstRootTexture)
        for pr in b.get("properties", []):
            pb = self.nif.block(pr)
            if pb is None or pb.type != "NiTexturingProperty":
                continue
            if is_root and self.root_texturing is None:
                self.root_texturing = pr
            elif pr == self.root_texturing:
                extras["mw_override_fx"] = True
        if self._no_coll and t in TRI_TYPES:
            extras["mw_no_collision"] = True
        flags = b.get("flags", 0)
        if flags & 1:
            extras["mw_hidden"] = True
        # BulletNifLoader::findBoundingBox: węzeł „Bounding Box” z prostopadłościanem (wszystkie półwymiary > 0) –
        # kształt kolizji aktora (mCollisionBox: półwymiary i środek = mMeshTranslation), poziom pływania
        bv = b.get("bounds")
        if str(b.get("name", "")).lower() == "bounding box":
            if isinstance(bv, dict) and bv.get("type") == "box" and all(float(e) > 0 for e in bv["extents"]):
                e = [float(x) * coords.SCALE for x in bv["extents"]]
                extras["mw_bounding_box"] = {"center": [round(float(x), 6) for x in coords.pos_to_godot(bv["center"])],
                                             "extents": [round(e[0], 6), round(e[2], 6), round(e[1], 6)]}
            else:
                self.rep.note("lossy", "nieprawidłowe granice węzła Bounding Box – kolizja aktora z siatki")
                extras["mw_bounding_box"] = None
        if t == "RootCollisionNode" and bi in self._coll_nodes:
            collision = True
        if collision:
            extras["mw_collision"] = True
        if t == "NiBillboardNode":
            extras["mw_billboard"] = True
            if (flags >> 5) & 3:         # NiBillboardNode::mMode: 0 AlwaysFaceCamera, 1 RotateAboutUp, 2 RigidFaceCamera
                extras["mw_billboard_mode"] = (flags >> 5) & 3
            self.rep.note("lossy", "NiBillboardNode – obrót do kamery realizuje loader Godota (extras.mw_billboard)")
        if t == "NiSwitchNode":
            extras["mw_switch_initial"] = b.get("initial_index", 0)
        if t == "NiLODNode":
            extras["mw_lod_center"] = [float(x) for x in coords.pos_to_godot(b.get("lod_center", (0, 0, 0)))]
            extras["mw_lod_levels"] = [[float(a) * coords.SCALE, float(c) * coords.SCALE] for a, c in b.get("lod_levels", [])]
        if t in ("NiBSAnimationNode", "NiBSParticleNode"):
            extras["mw_bs_flags"] = flags
        for e in extra_chain(self.nif, b.get("extra", -1)):
            if e.type == "NiStringExtraData":
                extras.setdefault("mw_strings", []).append(e.get("string", ""))

        node_kw = {"name": self._unique_name(b.get("name", "") or f"{t}_{bi}")}
        self._set_trs(node_kw, local, b, is_root)
        gi = self.g.node(**node_kw, extras=extras)
        self.node_of_block[bi] = gi
        self.rep.nodes += 1

        if t in TRI_TYPES:
            self._shape(b, gi, world, props, collision, hidden or bool(flags & 1))
        elif t in PARTICLE_TYPES:
            pj = self._particles(b, props)
            if pj:
                extras["mw_particles"] = pj
                self.rep.note("lossy", "system cząsteczek → CPUParticles3D (parametry przybliżone, extras.mw_particles)")
            else:
                self.rep.note("unsupported", f"system cząsteczek {t} ({b.get('name', '')}) bez kontrolera – pominięty")
        elif t == "NiLines":
            self.rep.note("unsupported", "NiLines – pominięte")

        if t in NODE_TYPES:
            children = []
            # efekty węzła działają na jego dzieci (nifloader.cpp handleNode/handleEffect); bliższy węzeł wygrywa
            env = self._env_map(b)
            self._env.append(env or (self._env[-1] if self._env else None))
            for ci, c in enumerate(b.get("children", [])):
                if c < 0:
                    continue
                cb = self.nif.block(c)
                if cb is None:
                    continue
                if cb.type in ("NiCamera",) or "Light" in cb.type or cb.type == "NiTextureEffect":
                    if cb.type != "NiTextureEffect":     # działa przez listę efektów węzła (_env_map)
                        self.rep.note("unsupported", f"{cb.type} w drzewie – pominięty")
                    continue
                child_hidden = hidden
                if t == "NiSwitchNode" and ci != b.get("initial_index", 0):
                    child_hidden = True
                # BulletNifLoader: kolizja z siatek przełącznika i NiFltAnimationNode – tylko pierwsze dziecko
                skip = int(ci > 0 and t in ("NiSwitchNode", "NiFltAnimationNode"))
                self._no_coll += skip
                cg = self._visit(c, world, props, False, collision, child_hidden)
                self._no_coll -= skip
                if cg is not None:
                    if t == "NiLODNode":
                        self.g.doc["nodes"][cg].setdefault("extras", {})["mw_lod_child"] = ci
                    if t == "NiSwitchNode":
                        cex = self.g.doc["nodes"][cg].setdefault("extras", {})
                        if cex.get("mw_hidden"):
                            cex["mw_flag_hidden"] = True       # ukryte flagą – przełącznik go nie pokaże
                        if ci != b.get("initial_index", 0):
                            cex["mw_hidden"] = True
                    children.append(cg)
            self._env.pop()
            if children:
                self.g.doc["nodes"][gi]["children"] = children
        return gi

    _names: set

    def _env_map(self, b: Block) -> Optional[str]:
        """URI mapy otoczenia z efektów węzła: NiTextureEffect typu EnvironmentMap ze współrzędnymi SphereMap (jedyne
        obsługiwane przez OpenMW – handleEffect). Ostatni pasujący efekt wygrywa (kolejne StateSet::merge)."""
        out = None
        for e in b.get("effects") or []:
            eb = self.nif.block(e)
            if eb is None:
                continue
            if eb.type != "NiTextureEffect":
                self.rep.note("unsupported", f"efekt {eb.type} przypięty do węzła – pominięty (jak OpenMW)")
                continue
            if eb.get("effect_type") != 2 or eb.get("coord_gen") != 2:
                self.rep.note("unsupported", "NiTextureEffect inny niż mapa sferyczna otoczenia – pominięty (jak OpenMW)")
                continue
            sb = self.nif.block(eb.get("source", -1))
            if sb is None or not sb.get("external") or not sb.get("file"):
                continue
            tr = self.resolve(sb["file"])
            if tr is None:
                if sb["file"] not in self.rep.missing_textures:
                    self.rep.missing_textures.append(sb["file"])
                continue
            if tr.source_path and tr.source_path not in self.rep.textures:
                self.rep.textures.append(tr.source_path)
            out = tr.uri
        return out

    def _particles(self, b: Block, props: dict) -> Optional[dict]:
        ctrl = None
        for c in controller_chain(self.nif, b.get("controller", -1)):
            if c.type in ("NiParticleSystemController", "NiBSPArrayController"):
                ctrl = c
                break
        if ctrl is None:
            return None
        em = self.nif.block(ctrl.get("emitter", -1))
        emitter = em.get("name", "") if em is not None else ""
        tex_uri = None
        texp = props.get("NiTexturingProperty")
        if texp is not None and "base" in texp.get("textures", {}):
            src = self.nif.block(texp["textures"]["base"].get("source", -1))
            if src is not None and src.get("external"):
                tr = self.resolve(src.get("file") or "")
                if tr:
                    tex_uri = tr.uri
                    if tr.source_path and tr.source_path not in self.rep.textures:
                        self.rep.textures.append(tr.source_path)
                elif src.get("file") not in self.rep.missing_textures:
                    self.rep.missing_textures.append(src.get("file"))
        blend = "alpha"
        al = props.get("NiAlphaProperty")
        if al is not None and al["flags"] & 1:
            dst = (al["flags"] >> 5) & 0xF
            blend = "add" if dst == 0 else "alpha"
        mods, color_keys = [], None
        for ref in ("particle_modifier", "particle_collider"):
            for m in extra_chain(self.nif, ctrl.get(ref, -1)):
                mj = ctl.modifier_json(m, self.nif)
                if mj:
                    mods.append(mj)
                    if not mj.get("supported", True):
                        self.rep.note("lossy", f"modyfikator cząsteczek {m.type} – pominięty")
                if m.type == "NiParticleColorModifier":
                    cd = self.nif.block(m.get("data", -1))
                    if cd is not None:
                        color_keys = ctl.keys_json(cd.get("keys"))
        out = ctl.particles(ctrl, b, emitter, tex_uri, blend, mods, color_keys, self.nif.block(b.get("data", -1)))
        mat = props.get("NiMaterialProperty")
        if mat is not None:
            # NiMaterialProperty cząsteczek: oświetlenie jak w OpenMW (efekty pogody – SkyManager::AlphaFader zeruje
            # składową rozproszoną: kolor = otoczenie × ambient + emissive)
            out["material"] = {k: [float(x) for x in mat[k]] for k in ("ambient", "diffuse", "emissive")}
            out["material"]["alpha"] = float(mat.get("alpha", 1.0))
        # kolor cząsteczki jako kolor wierzchołka (handleParticleSystem: applyDrawableProperties z hasVertexColors)
        vc = vertex_color_mode(props.get("NiVertexColorProperty"), True)
        if vc["mode"] != "amb_diff" or vc["light_emissive"]:
            out["vc_mode"] = "emissive_light" if vc["light_emissive"] else vc["mode"]
        return out

    def _unique_name(self, n: str) -> str:
        if not hasattr(self, "_names"):
            self._names = set()
        base, k = n, 1
        while n in self._names:
            k += 1
            n = f"{base}.{k:03d}"
        self._names.add(n)
        return n

    def _set_trs(self, kw: dict, local_nif: np.ndarray, b: Block, is_root: bool):
        if np.allclose(local_nif, np.eye(4), atol=1e-9):
            return
        R = local_nif[:3, :3]
        s = float(np.cbrt(abs(np.linalg.det(R)))) if np.linalg.det(R) != 0 else 0.0
        Rn = R / s if s else R
        if s and coords.is_orthonormal(Rn, 1e-4):
            t = coords.pos_to_godot(local_nif[:3, 3])
            if not np.allclose(t, 0):
                kw["translation"] = [float(x) for x in t]
            q = coords.mat_to_quat(coords.rot_to_godot(Rn))
            if not np.allclose(q, [0, 0, 0, 1]):
                kw["rotation"] = [float(x) for x in q]
            if abs(s - 1) > 1e-9:
                kw["scale"] = [s, s, s]
        else:
            g = _to_g4(local_nif)
            kw["matrix"] = [float(x) for x in g.T.reshape(16)]
            self.rep.note("lossy", f"węzeł {b.get('name', '')}: macierz nieortonormalna – zapisana jako matrix")

    # ------------------------------------------------------------------------------------------
    def _shape(self, b: Block, gi: int, world: np.ndarray, props: dict, collision: bool, hidden: bool):
        name = b.get("name", "")
        lname = name.lower()
        if self.markers and lname.startswith("tri editormarker"):
            self.rep.skipped_shapes.append({"name": name, "reason": "editor marker (MRK)"})
            return
        if lname.startswith("shadow") or lname.startswith("tri shadow"):
            self.rep.skipped_shapes.append({"name": name, "reason": "cień (shadow*)"})
            return
        d = self.nif.block(b.get("data", -1))
        if d is None or d.get("vertices") is None:
            self.rep.skipped_shapes.append({"name": name, "reason": "brak danych geometrii"})
            return
        if b.type == "NiTriShape":
            if d.type != "NiTriShapeData":
                self.rep.note("unsupported", f"{name}: niezgodny typ danych {d.type}")
                return
            tris = np.asarray(d["triangles"], dtype=np.uint32)
        else:
            if d.type != "NiTriStripsData":
                self.rep.note("unsupported", f"{name}: niezgodny typ danych {d.type}")
                return
            tris = strips_to_triangles(d["strips"])
        n = d["num_vertices"]
        if len(tris) == 0 or n == 0:
            self.rep.skipped_shapes.append({"name": name, "reason": "brak trójkątów"})
            return
        if tris.max() >= n:
            bad = int((tris >= n).any(axis=1).sum())
            self.rep.note("lossy", f"{name}: {bad} trójkątów z indeksem poza zakresem – usunięte")
            tris = tris[(tris < n).all(axis=1)]

        pos = coords.pos_to_godot(d["vertices"]).astype(np.float32)
        attrs = {"POSITION": self.g.accessor(pos, FLOAT, ARRAY_BUFFER, minmax=True)}
        if d.get("normals") is not None:
            src = np.asarray(d["normals"], np.float64)
            if not np.isfinite(src).all():         # NaN w pliku (Tamriel Data) – jak normalna zerowa
                src = np.where(np.isfinite(src).all(axis=1)[:, None], src, 0.0)
            nrm = coords.dir_to_godot(src).astype(np.float32)
            ln = np.linalg.norm(nrm, axis=1, keepdims=True)
            bad = ln[:, 0] < 1e-8
            nrm = np.where(bad[:, None], np.array([0, 1, 0], np.float32), nrm / np.maximum(ln, 1e-8))
            if bad.any():
                self.rep.note("lossy", f"{name}: {int(bad.sum())} zerowych normalnych zastąpiono (0,1,0)")
            attrs["NORMAL"] = self.g.accessor(nrm.astype(np.float32), FLOAT, ARRAY_BUFFER)
        uvs = d.get("uvs") or []
        texp = None if collision else props.get("NiTexturingProperty")
        order = uv_order((texp.get("textures") or {}) if texp is not None else {}, len(uvs))
        self._uv_map = {src_k: k for k, src_k in enumerate(order)}
        for k, src_k in enumerate(order):
            uv = uvs[src_k]
            uv = np.asarray(uv, np.float32)
            if not np.isfinite(uv).all():
                self.rep.note("lossy", f"{name}: współrzędne UV NaN/Inf zastąpiono zerem")
                uv = np.where(np.isfinite(uv), uv, 0.0).astype(np.float32)
            attrs[f"TEXCOORD_{k}"] = self.g.accessor(uv, FLOAT, ARRAY_BUFFER)

        material = None
        if not collision:
            vc = vertex_color_mode(props.get("NiVertexColorProperty"), d.get("colors") is not None)
            if vc["mode"] != "off":
                attrs["COLOR_0"] = self.g.accessor(np.clip(_finite_colors(d["colors"]), 0, 1).astype(np.float32), FLOAT, ARRAY_BUFFER)
            material = self._material(props, name, has_vc="COLOR_0" in attrs, vc=vc)

        skin_inst = self.nif.block(b.get("skin", -1))
        if skin_inst is not None and not collision:
            joints, weights = self._skin_weights(skin_inst, n, name)
            if joints is not None:
                attrs["JOINTS_0"] = self.g.accessor(joints.astype(np.uint16), USHORT, ARRAY_BUFFER)
                attrs["WEIGHTS_0"] = self.g.accessor(weights.astype(np.float32), FLOAT, ARRAY_BUFFER)

        ind = self.g.accessor(tris.reshape(-1).astype(np.uint32 if n > 65535 else np.uint16),
                              UINT if n > 65535 else USHORT, ELEMENT_ARRAY_BUFFER)
        prim = {"attributes": attrs, "indices": ind, "mode": 4}
        if material is not None:
            prim["material"] = material
        morph_weights = None
        for c in controller_chain(self.nif, b.get("controller", -1)):
            if c.type == "NiGeomMorpherController" and not collision:
                morph_weights = self._morph(c, d, prim, n, name)
        mextras = {"mw_shape": name}
        if collision:
            mextras["mw_collision"] = True
        mi = self.g.mesh(name or f"mesh_{b.index}", [prim], mextras)
        self.g.doc["nodes"][gi]["mesh"] = mi
        if morph_weights is not None:
            ntg, times, w = morph_weights
            self.g.doc["meshes"][mi]["weights"] = [0.0] * ntg
            if times is not None:
                self.pending_channels.append((gi, "weights", times, w.reshape(-1), "LINEAR"))
        if skin_inst is not None and "JOINTS_0" in attrs:
            self.pending_skins.append((gi, b, skin_inst, n))
        if collision:
            self.rep.collision_meshes += 1
        else:
            self.rep.meshes += 1
            self.rep.triangles += int(len(tris))
            self.rep.vertices += int(n)
            if not hidden and not (skin_inst is not None):
                wv = (np.c_[d["vertices"], np.ones(n)] @ world.T)[:, :3]
                wg = coords.pos_to_godot(wv)
                self.aabb[0] = np.minimum(self.aabb[0], wg.min(axis=0))
                self.aabb[1] = np.maximum(self.aabb[1], wg.max(axis=0))
            elif skin_inst is not None:
                # w pozie wiązania skin = geometria w układzie kształtu
                wv = (np.c_[d["vertices"], np.ones(n)] @ world.T)[:, :3]
                wg = coords.pos_to_godot(wv)
                self.aabb[0] = np.minimum(self.aabb[0], wg.min(axis=0))
                self.aabb[1] = np.maximum(self.aabb[1], wg.max(axis=0))

    def _morph(self, c: Block, d: Block, prim: dict, n: int, shape: str):
        md = self.nif.block(c.get("data", -1))
        if md is None or md.type != "NiMorphData" or len(md["morphs"]) < 2:
            return None
        base = md["morphs"][0]["vertices"].astype(np.float64)
        rel = bool(md.get("relative", 1))
        targets, keysets = [], []
        for m in md["morphs"][1:]:
            v = m["vertices"].astype(np.float64)
            if len(v) != n:
                self.rep.note("unsupported", f"{shape}: morf o innej liczbie wierzchołków – pominięty")
                return None
            delta = v if rel else v - base
            acc = self.g.accessor((coords.dir_to_godot(delta) * coords.SCALE).astype(np.float32), FLOAT,
                                  ARRAY_BUFFER, minmax=True)
            targets.append({"POSITION": acc})
            keysets.append(m["keys"])
        prim["targets"] = targets
        ts = sorted({float(t) for k in keysets if k.get("times") is not None for t in k["times"]})
        if not ts:
            return len(targets), None, None
        w = np.array([[float(ctl.sample_keys(k, t, 1)[0]) if k.get("times") is not None and len(k["times"]) else 0.0
                       for k in keysets] for t in ts], dtype=np.float32)
        times = scene_time(np.array(ts, np.float64), c)
        if not rel:
            self.rep.note("lossy", f"{shape}: morfy bezwzględne zamienione na względne")
        return len(targets), times.astype(np.float32), w

    # ------------------------------------------------------------------------------------------
    def _tex(self, slot: dict, slot_name: str, shape: str) -> Optional[dict]:
        src = self.nif.block(slot.get("source", -1))
        if src is None:
            return None
        embedded = None
        if not src.get("external"):
            embedded = self._embedded_image(src, shape, slot_name)
            if embedded is None:
                return None
            fname = f"<wewnętrzna {src.get('pixel_data')}>"
            tr = None
        else:
            fname = src.get("file") or ""
            tr = self.resolve(fname)
            if tr is None:
                if fname not in self.rep.missing_textures:
                    self.rep.missing_textures.append(fname)
                return None
            if tr.source_path and tr.source_path not in self.rep.textures:
                self.rep.textures.append(tr.source_path)
        clamp = slot.get("clamp", 3)
        filt = slot.get("filter", 2)
        mag, minf = {0: (GL_NEAREST, GL_NEAREST), 1: (GL_LINEAR, GL_LINEAR),
                     2: (GL_LINEAR, GL_LINEAR_MIPMAP_LINEAR), 3: (GL_NEAREST, GL_NEAREST_MIPMAP_NEAREST),
                     4: (GL_NEAREST, GL_NEAREST_MIPMAP_LINEAR), 5: (GL_LINEAR, GL_LINEAR_MIPMAP_NEAREST)}.get(
            filt, (GL_LINEAR, GL_LINEAR_MIPMAP_LINEAR))
        smp = self.g.sampler({"magFilter": mag, "minFilter": minf,
                              "wrapS": GL_CLAMP if clamp in (0, 1) else GL_REPEAT,
                              "wrapT": GL_CLAMP if clamp in (0, 2) else GL_REPEAT})
        img = embedded if embedded is not None else self.g.image_uri(tr.uri, fname)
        tex = self.g.texture(img, smp)
        info = {"index": tex}
        k = self._uv_map.get(int(slot.get("uv_set", 0)), self._uv_map.get(0, 0))
        if k:
            info["texCoord"] = k
        return {"info": info, "ref": tr or TextureRef(uri=f"#embedded{img}"), "file": fname}

    def _embedded_image(self, src: Block, shape: str, slot: str) -> Optional[int]:
        """NiPixelData (RGB/RGBA, pierwszy poziom mip) → PNG osadzony w GLB."""
        key = src.get("pixel_data", -1)
        if key in self._embedded:
            return self._embedded[key]
        pd = self.nif.block(key)
        if pd is None or pd.type != "NiPixelData" or not pd.get("mipmaps"):
            self.rep.note("unsupported", f"{shape}: tekstura wewnętrzna bez NiPixelData ({slot})")
            return None
        fmt, bpp = pd["format"], pd["bytes_per_pixel"]
        w, h, off = pd["mipmaps"][0]
        mode = {(0, 3): "RGB", (1, 4): "RGBA"}.get((fmt, bpp))
        if mode is None:
            self.rep.note("unsupported", f"tekstura wewnętrzna w formacie {fmt}/{bpp} B (paleta/DXT) – pominięta")
            return None
        import io

        from PIL import Image
        raw = pd["pixels"][off:off + w * h * bpp]
        if len(raw) < w * h * bpp:
            self.rep.note("unsupported", f"{shape}: uszkodzone NiPixelData")
            return None
        buf = io.BytesIO()
        Image.frombytes(mode, (w, h), raw).save(buf, "PNG")
        idx = self.g.image_bytes(buf.getvalue(), "image/png", f"embedded_{key}")
        self._embedded[key] = idx
        self.rep.note("lossy", "tekstura wewnętrzna (NiPixelData) osadzona w GLB jako PNG")
        return idx

    def _material(self, props: dict, shape: str, has_vc: bool, vc: Optional[dict] = None) -> int:
        mat = props.get("NiMaterialProperty")
        texp = props.get("NiTexturingProperty")
        alpha = props.get("NiAlphaProperty")
        stencil = props.get("NiStencilProperty")
        spec = props.get("NiSpecularProperty")
        wire = props.get("NiWireframeProperty")
        zbuf = props.get("NiZBufferProperty")

        pbr = {"metallicFactor": 0.0, "roughnessFactor": 1.0}
        m = {"pbrMetallicRoughness": pbr}
        ex = {}
        name_parts = []
        if mat is not None:
            dif = [float(x) for x in mat["diffuse"]]
            a = float(mat["alpha"])
            pbr["baseColorFactor"] = [min(1, max(0, c)) for c in dif] + [min(1, max(0, a))]
            em = [float(x) for x in mat["emissive"]]
            if any(c > 0 for c in em):
                m["emissiveFactor"] = [min(1, max(0, c)) for c in em]
            ex["mw_material"] = {"name": mat.get("name", ""), "ambient": list(mat["ambient"]), "diffuse": dif,
                                 "specular": list(mat["specular"]), "emissive": em,
                                 "glossiness": float(mat["glossiness"]), "alpha": a}
            name_parts.append(mat.get("name", ""))
        if texp is not None:
            slots = texp.get("textures", {})
            glow_uv = 0
            if "base" in slots:
                t = self._tex(slots["base"], "base", shape)
                if t:
                    pbr["baseColorTexture"] = t["info"]
                    name_parts.append(t["file"])
            if "glow" in slots:
                t = self._tex(slots["glow"], "glow", shape)
                if t:
                    m["emissiveTexture"] = t["info"]
                    m["emissiveFactor"] = [1.0, 1.0, 1.0]
                    glow_uv = t["info"].get("texCoord", 0)
            extra_slots = {}
            if glow_uv:                      # świecenie z innego zestawu UV niż tekstura podstawowa
                extra_slots["glow"] = {"uri": t["ref"].uri, "texCoord": glow_uv}
            for sname in EXTRA_SLOTS:
                if sname in slots:
                    t = self._tex(slots[sname], sname, shape)
                    if t:
                        extra_slots[sname] = {"uri": t["ref"].uri, "texCoord": t["info"].get("texCoord", 0)}
                        if slots[sname].get("clamp", 3) != 3:
                            extra_slots[sname]["clamp"] = int(slots[sname]["clamp"])      # 0 – S i T, 1 – S, 2 – T
                        if sname == "bump":
                            extra_slots[sname]["matrix"] = [float(x) for x in slots[sname].get("bump_matrix", (1, 0, 0, 1))]
                            extra_slots[sname]["luma"] = [float(slots[sname].get("luma_scale", 0.0)),
                                                          float(slots[sname].get("luma_offset", 1.0))]
            if extra_slots:
                ex["mw_extra_textures"] = extra_slots
            ex["mw_apply_mode"] = texp.get("apply_mode", 2)
        if self._env and self._env[-1]:
            ex["mw_env_map"] = {"uri": self._env[-1]}
        if alpha is not None:
            fl = alpha["flags"]
            blend = bool(fl & 1)
            src = BLEND_NAMES[(fl >> 1) & 0xF] if ((fl >> 1) & 0xF) < len(BLEND_NAMES) else "?"
            dst = BLEND_NAMES[(fl >> 5) & 0xF] if ((fl >> 5) & 0xF) < len(BLEND_NAMES) else "?"
            test = bool(fl & (1 << 9))
            func = TEST_NAMES[(fl >> 10) & 0x7]
            thr = alpha["threshold"]
            ex["mw_alpha"] = {"blend": blend, "src": src, "dst": dst, "test": test, "func": func,
                              "threshold": thr, "no_sort": bool(fl & (1 << 13))}
            if test:
                m["alphaMode"] = "MASK"
                m["alphaCutoff"] = round(thr / 255.0, 6)
                if func not in ("GREATER", "GEQUAL"):
                    self.rep.note("lossy", f"test alfa {func} przybliżony jako MASK (≥ próg)")
            elif blend:
                m["alphaMode"] = "BLEND"
                if not (src == "SRC_ALPHA" and dst == "INV_SRC_ALPHA"):
                    ex["mw_blend_mode"] = f"{src}/{dst}"
                    self.rep.note("lossy", f"mieszanie {src}/{dst} – glTF zna tylko BLEND; loader ustawia tryb wg extras")
        if stencil is not None:
            dm = stencil.get("draw_mode", 0)
            if dm == 3:
                m["doubleSided"] = True
            elif dm == 2:
                ex["mw_cull"] = "front"
                self.rep.note("lossy", "NiStencilProperty DRAW_CW – odwrócone nawinięcie obsługiwane przez extras")
            if stencil.get("enabled"):
                self.rep.note("unsupported", "test stencil – pominięty")
        if spec is not None:
            ex["mw_specular_enabled"] = bool(spec["flags"] & 1)
        if wire is not None and wire["flags"] & 1:
            ex["mw_wireframe"] = True
        if zbuf is not None:
            ex["mw_zbuffer"] = {"test": bool(zbuf["flags"] & 1), "write": bool(zbuf["flags"] & 2)}
        ex["mw_vertex_colors"] = has_vc
        if vc is not None:
            # applyMaterialProperties (OpenMW nifloader.cpp): tryb koloru wierzchołków materiału (off / amb_diff /
            # emission), tryb oświetlenia Emissive (diffuse i ambient 0) i kolor domyślny bez kolorów wierzchołków
            ex["mw_color_mode"] = vc["mode"]
            if vc["light_emissive"]:
                ex["mw_light_emissive"] = True
            if vc["missing"]:
                ex["mw_vc_missing"] = vc["missing"]
        mctl = []
        if mat is not None:
            for c in controller_chain(self.nif, mat.get("controller", -1)):
                d = self.nif.block(c.get("data", -1))
                j = ctl.alpha(c, d) if c.type == "NiAlphaController" else \
                    ctl.mat_color(c, d) if c.type == "NiMaterialColorController" else None
                if j:
                    mctl.append(j)
                    if j["type"] == "alpha" and "alphaMode" not in m:
                        m["alphaMode"] = "BLEND"
                else:
                    self.rep.note("unsupported", f"kontroler {c.type} na NiMaterialProperty – pominięty")
        if texp is not None:
            for c in controller_chain(self.nif, texp.get("controller", -1)):
                if c.type == "NiFlipController":
                    uris = []
                    for sref in c.get("sources", []):
                        sb = self.nif.block(sref)
                        tr = self.resolve(sb.get("file") or "") if sb is not None and sb.get("external") else None
                        uris.append(tr.uri if tr else None)
                        if tr and tr.source_path and tr.source_path not in self.rep.textures:
                            self.rep.textures.append(tr.source_path)
                    mctl.append(ctl.flip(c, uris))
                else:
                    self.rep.note("unsupported", f"kontroler {c.type} na NiTexturingProperty – pominięty")
        if mctl:
            ex["mw_mat_controllers"] = mctl
        if ex:
            m["extras"] = ex
        key = json.dumps(m, sort_keys=True)
        if key in self.material_cache:
            return self.material_cache[key]
        m["name"] = "|".join(p for p in name_parts if p) or f"mat_{len(self.material_cache)}"
        idx = self.g.material(m)
        self.material_cache[key] = idx
        return idx

    # ------------------------------------------------------------------------------------------
    def _skin_weights(self, inst: Block, n: int, shape: str):
        data = self.nif.block(inst.get("data", -1))
        if data is None or data.type != "NiSkinData":
            self.rep.note("unsupported", f"{shape}: NiSkinInstance bez NiSkinData")
            return None, None
        per_vertex: list[list[tuple[float, int]]] = [[] for _ in range(n)]
        for bi, bone in enumerate(data["bones"]):
            for vi, w in zip(bone["indices"], bone["weights"]):
                if 0 <= vi < n and w > 0:
                    per_vertex[vi].append((float(w), bi))
        joints = np.zeros((n, 4), np.uint16)
        weights = np.zeros((n, 4), np.float32)
        over = 0
        unweighted = 0
        for vi, infl in enumerate(per_vertex):
            if len(infl) > 4:
                over += 1
            infl.sort(reverse=True)
            infl = infl[:4]
            s = sum(w for w, _ in infl)
            if s <= 0:
                unweighted += 1
                joints[vi, 0] = 0
                weights[vi, 0] = 1.0
                continue
            for k, (w, j) in enumerate(infl):
                joints[vi, k] = j
                weights[vi, k] = w / s
        if over:
            self.rep.note("lossy", f"{shape}: {over} wierzchołków z >4 wpływami kości – zachowano 4 najsilniejsze")
        if unweighted:
            self.rep.note("lossy", f"{shape}: {unweighted} wierzchołków bez wag – przypisano do pierwszej kości")
        return joints, weights

    def _build_skins(self):
        for gi, shape, inst, n in self.pending_skins:
            data = self.nif.block(inst["data"])
            bones = inst.get("bones", [])
            joints = []
            ibms = []
            T = data["transform"]
            T_skin = coords.trs_matrix(T["translation"], T["rotation"], T["scale"])
            W_geom = self.world_nif.get(shape.index, np.eye(4))
            L = W_geom @ T_skin @ np.linalg.inv(W_geom)
            approx = not np.allclose(T_skin, np.eye(4), atol=1e-5)
            ok = True
            for k, bref in enumerate(bones):
                if bref not in self.node_of_block:
                    self.rep.note("unsupported", f"{shape.get('name', '')}: kość (blok {bref}) poza drzewem – skin pominięty")
                    ok = False
                    break
                joints.append(self.node_of_block[bref])
                bt = data["bones"][k]["transform"]
                IB = coords.trs_matrix(bt["translation"], bt["rotation"], bt["scale"])
                J = self.world_nif[bref]
                ibm_nif = np.linalg.inv(J) @ L @ J @ IB if approx else IB
                ibms.append(_to_g4(ibm_nif))
            if not ok or not joints:
                prim = self.g.doc["meshes"][self.g.doc["nodes"][gi]["mesh"]]["primitives"][0]
                prim["attributes"].pop("JOINTS_0", None)
                prim["attributes"].pop("WEIGHTS_0", None)
                continue
            if approx:
                self.rep.note("lossy", "NiSkinData z nietrywialną transformacją całego skinu – przeliczono w pozie wiązania")
            arr = np.array([m.T.reshape(16) for m in ibms], dtype=np.float32)
            acc = self.g.accessor(arr, FLOAT)
            root = inst.get("root", -1)
            skin = {"joints": joints, "inverseBindMatrices": acc, "name": f"skin_{shape.get('name', '')}"}
            if root in self.node_of_block:
                skin["skeleton"] = self.node_of_block[root]
            si = self.g.skin(skin)
            self.g.doc["nodes"][gi]["skin"] = si
            self.rep.skins += 1

    # ------------------------------------------------------------------------------------------
    def _build_animations(self):
        channels, samplers = [], []
        tmin, tmax = math.inf, -math.inf
        for bi, gi in self.node_of_block.items():
            b = self.nif.block(bi)
            for c in controller_chain(self.nif, b.get("controller", -1)):
                if c.type == "NiKeyframeController":
                    d = self.nif.block(c.get("data", -1))
                    if d is None:
                        continue
                    if abs(c.get("frequency", 1.0) - 1.0) > 1e-6 or abs(c.get("phase", 0.0)) > 1e-6:
                        self.rep.note("lossy", "kontroler z częstotliwością/fazą ≠ 1/0 – czas przeskalowany")
                    for path, arr_t, arr_v, interp in self._kf_tracks(d, b):
                        if arr_t is None or len(arr_t) == 0:
                            continue
                        ttimes = scene_time(arr_t, c).astype(np.float32)
                        tmin, tmax = min(tmin, float(ttimes.min())), max(tmax, float(ttimes.max()))
                        ia = self.g.accessor(ttimes, FLOAT, minmax=True)
                        oa = self.g.accessor(arr_v.astype(np.float32), FLOAT)
                        samplers.append({"input": ia, "output": oa, "interpolation": interp})
                        channels.append({"sampler": len(samplers) - 1, "target": {"node": gi, "path": path}})
                elif c.type in ("NiVisController", "NiUVController", "NiLookAtController", "NiRollController"):
                    d = self.nif.block(c.get("data", -1))
                    if c.type == "NiVisController":
                        j = ctl.vis(c, d)
                    elif c.type == "NiUVController":
                        j = ctl.uv(c, d)
                    elif c.type == "NiLookAtController":
                        tb = self.nif.block(c.get("lookat", -1))
                        j = {"type": "lookat", **ctl.timing(c), "target": tb.get("name", "") if tb else "",
                             "look_flags": (int(c.get("flags", 0)) >> 4) & 7}      # 1 – odwrócenie, 2 – oś y, 4 – oś z
                    else:
                        j = {"type": "roll", **ctl.timing(c), "keys": ctl.keys_json(d.get("keys")) if d else None}
                        self.rep.note("lossy", "NiRollController – zapisany w extras (loader: obrót wokół osi X)")
                    if j:
                        self.g.doc["nodes"][gi].setdefault("extras", {}).setdefault("mw_controllers", []).append(j)
                elif c.type == "NiPathController":
                    tr = ctl.path_track(c, self.nif.block(c.get("path_data", -1)), self.nif.block(c.get("percent_data", -1)))
                    if tr is not None:
                        ts, pos = tr
                        ts = scene_time(ts, c).astype(np.float32)
                        self.pending_channels.append((gi, "translation", ts, coords.pos_to_godot(pos), "LINEAR"))
                        self.rep.note("lossy", "NiPathController – próbkowany do ścieżki translacji (30 Hz)")
                elif c.type in ("NiGeomMorpherController", "NiParticleSystemController", "NiBSPArrayController"):
                    pass  # obsłużone przy geometrii / cząsteczkach
                elif c.type != "NiKeyframeController":
                    self.rep.note("unsupported", f"kontroler {c.type} – jeszcze nie konwertowany")
        for gi, path, ts, vals, interp in self.pending_channels:
            tmin, tmax = min(tmin, float(ts.min())), max(tmax, float(ts.max()))
            ia = self.g.accessor(np.asarray(ts, np.float32), FLOAT, minmax=True)
            oa = self.g.accessor(np.asarray(vals, np.float32), FLOAT)
            samplers.append({"input": ia, "output": oa, "interpolation": interp})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": gi, "path": path}})
        if channels:
            anim = {"name": "default", "channels": channels, "samplers": samplers,
                    "extras": {"mw_text_keys": self.rep.text_keys, "mw_time_range": [tmin, tmax]}}
            self.g.animation(anim)
            self.rep.animations = 1

    def _kf_tracks(self, d: Block, node: Block):
        out = []
        rot = d["rotations"]
        if rot.get("interp") == 4 and rot.get("xyz"):
            # XYZ: próbkowanie na wspólnej osi czasu → kwaterniony (LINEAR)
            groups = rot["xyz"]
            ts = sorted({float(t) for g in groups if g["times"] is not None for t in g["times"]})
            # między kluczami OpenMW interpoluje kąty, nie kwaterniony: przedziały z dużym obrotem albo krzywą – co 1/30 s
            dense = ts[:1]
            for t0, t1 in zip(ts, ts[1:]):
                n = max(1, int(np.ceil((t1 - t0) * 30 - 1e-6)))
                turn = max(abs(_sample_scalar(g, t1) - _sample_scalar(g, t0)) for g in groups)
                if n > 1 and (turn > 0.1 or any(g["interp"] in (2, 3) for g in groups if g["times"] is not None)):
                    dense += [t0 + (t1 - t0) * k / n for k in range(1, n)]
                dense.append(t1)
            ts = dense
            if ts:
                q = []
                for t in ts:
                    ang = [float(_sample_scalar(g, t)) for g in groups]
                    # najpierw obrót wokół X, potem Y, potem Z (wektory kolumnowe: R = Rz·Ry·Rx)
                    R = coords._rz(ang[2]) @ coords._ry(ang[1]) @ coords._rx(ang[0])
                    q.append(coords.mat_to_quat(coords.rot_to_godot(R)))
                q = _fix_quat_signs(np.array(q))
                out.append(("rotation", np.array(ts, np.float32), q, "LINEAR"))
                self.rep.note("lossy", "obroty XYZ (Euler) zamienione na kwaterniony próbkowane w kluczach")
        elif rot.get("times") is not None:
            q = np.array([coords.nif_quat_to_godot(v) for v in rot["values"]])
            q = _fix_quat_signs(q)
            interp = "STEP" if rot["interp"] == 5 else "LINEAR"
            if rot["interp"] == 3:
                self.rep.note("lossy", "obroty TBC – interpolowane liniowo (slerp)")
            out.append(("rotation", rot["times"], q, interp))
        tr = d["translations"]
        if tr.get("times") is not None:
            vals = coords.pos_to_godot(tr["values"])
            out.append(_hermite_track("translation", tr, vals, lambda v: coords.pos_to_godot(v), self.rep))
        sc = d["scales"]
        if sc.get("times") is not None:
            s = np.repeat(sc["values"].reshape(-1, 1), 3, axis=1)
            out.append(_hermite_track("scale", sc, s, lambda v: np.repeat(np.asarray(v).reshape(-1, 1), 3, axis=1), self.rep))
        return out


def scene_time(key_times, c) -> np.ndarray:
    """Czas klucza kontrolera → czas sceny: t_klucza = t_sceny · frequency + phase."""
    f = float(c.get("frequency", 1.0)) or 1.0
    return (np.asarray(key_times, np.float64) - float(c.get("phase", 0.0))) / f


def _fix_quat_signs(q: np.ndarray) -> np.ndarray:
    q = q.copy()
    for i in range(1, len(q)):
        if np.dot(q[i], q[i - 1]) < 0:
            q[i] = -q[i]
    return q


def _sample_scalar(g: dict, t: float) -> float:
    times = g["times"]
    if times is None or len(times) == 0:      # oś XYZ bez kluczy (np. młyny Tamriel Data): kąt 0
        return 0.0
    vals = g["values"].reshape(-1)
    if t <= times[0]:
        return float(vals[0])
    if t >= times[-1]:
        return float(vals[-1])
    i = int(np.searchsorted(times, t) - 1)
    t0, t1 = times[i], times[i + 1]
    x = (t - t0) / (t1 - t0) if t1 > t0 else 0
    if g["interp"] == 5:
        return float(vals[i])
    if g["interp"] in (2, 3):
        a, b = vals[i], vals[i + 1]
        if g["interp"] == 2:
            m0, m1 = g["out"].reshape(-1)[i], g["in"].reshape(-1)[i + 1]
        else:
            ti, to = _tbc_tangents(times, vals.reshape(-1, 1), g["tbc"])
            m0, m1 = to[i, 0], ti[i + 1, 0]
        x2, x3 = x * x, x * x * x
        return float((2 * x3 - 3 * x2 + 1) * a + (x3 - 2 * x2 + x) * m0 + (-2 * x3 + 3 * x2) * b + (x3 - x2) * m1)
    return float(vals[i] + (vals[i + 1] - vals[i]) * x)


def _hermite_track(path: str, g: dict, vals: np.ndarray, conv, rep: Report):
    times = g["times"]
    interp = g["interp"]
    if interp == 5:
        return (path, times, vals, "STEP")
    if interp in (2, 3) and len(times) >= 2:
        n = len(times)
        if interp == 2:
            tin, tout = conv(g["in"]), conv(g["out"])
        else:
            tin, tout = _tbc_tangents(times, vals, g["tbc"])
            tin, tout = np.asarray(tin), np.asarray(tout)
            rep.note("lossy", f"klucze TBC ({path}) zamienione na CUBICSPLINE")
        # styczne NIF odnoszą się do znormalizowanego przedziału; glTF: na sekundę (mnożone przez Δt)
        dt_prev = np.r_[times[1] - times[0], np.diff(times)]
        dt_next = np.r_[np.diff(times), times[-1] - times[-2]]
        dt_prev = np.where(dt_prev > 0, dt_prev, 1)
        dt_next = np.where(dt_next > 0, dt_next, 1)
        a = np.asarray(tin) / dt_prev[:, None]
        b = np.asarray(tout) / dt_next[:, None]
        out = np.stack([a, vals, b], axis=1).reshape(n * 3, -1)
        return (path, times, out, "CUBICSPLINE")
    return (path, times, vals, "LINEAR")


def _tbc_tangents(times, vals, tbc):
    """Styczne Kochanka–Bartelsa jak nifkey.hpp generateTCBTangents (w jednostkach znormalizowanego przedziału):
    klucze skrajne z jedyną różnicą, środkowe z wagą długości sąsiednich przedziałów."""
    vals = np.asarray(vals, np.float64)
    n = len(times)
    tin = np.zeros_like(vals)
    tout = np.zeros_like(vals)
    if n < 2:
        return tin, tout
    for i in range(n):
        T, C, B = (float(x) for x in tbc[i])
        a, b = (1 - T) * (1 - C) * (1 + B), (1 - T) * (1 + C) * (1 - B)
        c, d = (1 - T) * (1 + C) * (1 + B), (1 - T) * (1 - C) * (1 - B)
        if i in (0, n - 1):
            delta = vals[1] - vals[0] if i == 0 else vals[-1] - vals[-2]
            tin[i], tout[i] = delta * ((a + b) * 0.5), delta * ((c + d) * 0.5)
            continue
        span = float(times[i + 1] - times[i - 1])
        if span == 0.0:
            continue
        d0, d1 = vals[i] - vals[i - 1], vals[i + 1] - vals[i]
        tin[i] = (d0 * a + d1 * b) * (float(times[i] - times[i - 1]) / span)
        tout[i] = (d0 * c + d1 * d) * (float(times[i + 1] - times[i]) / span)
    return tin, tout


def sample_hermite(times, vals, tin, tout, step=1 / 30.0, rel=1e-3):
    """Krzywa Hermite'a (styczne znormalizowanego przedziału – controller.hpp interpolate) → klucze liniowe: każdy
    przedział dzielony co najwyżej co `step` s, a przedziały, których łuk leży na cięciwie (rel zakresu wartości), bez podziału."""
    times = np.asarray(times, np.float64)
    vals, tin, tout = (np.asarray(x, np.float64).reshape(len(times), -1) for x in (vals, tin, tout))
    eps = max(float(np.ptp(vals, axis=0).max()) if len(vals) else 0.0, 1e-9) * rel
    ot, ov = [times[0]], [vals[0]]
    for i in range(len(times) - 1):
        dt = times[i + 1] - times[i]
        n = max(1, int(np.ceil(dt / step - 1e-6)))
        t = np.arange(1, n + 1)[:, None] / n
        t2, t3 = t * t, t * t * t
        v = vals[i] * (2 * t3 - 3 * t2 + 1) + vals[i + 1] * (-2 * t3 + 3 * t2) + tout[i] * (t3 - 2 * t2 + t) + tin[i + 1] * (t3 - t2)
        v[-1] = vals[i + 1]
        if n == 1 or np.abs(v - (vals[i] + (vals[i + 1] - vals[i]) * t)).max() <= eps:
            t, v = t[-1:], v[-1:]
        for a, b in zip(t[:, 0], v):
            ot.append(times[i] + dt * a)
            ov.append(b)
    return np.array(ot), np.array(ov)


def convert_nif_bytes(data: bytes, name: str, resolve_texture: Optional[TextureResolver] = None):
    from .nif.reader import parse
    nif = parse(data, name)
    return NifToGltf(nif, name, resolve_texture).convert()
