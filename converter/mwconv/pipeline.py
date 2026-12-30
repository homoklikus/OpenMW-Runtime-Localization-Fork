"""Potok konwersji instalacji gracza → katalog danych dla Godota.

  wyniki/
    meshes/**.glb           modele (jeden GLB na plik NIF, tekstury jako zewnętrzne PNG)
    textures/**.png         tekstury
    world/                  model danych świata (patrz world.py)
    reports/                raport konwersji, diagnostyka modeli, benchmark
    .mwconv/cache.sqlite    pamięć podręczna (SHA-256, wznawianie)

Etapy: (1) VFS, (2) ESM/ESP → świat, (3) wybór komórek → potrzebne modele, (4) modele (równolegle),
(5) tekstury (równolegle), (6) zapis komórek/terenu/indeksu, (7) raport.
Każdy etap pomija zasoby, których SHA-256 i wersja konwertera się nie zmieniły.
"""

from __future__ import annotations
import dataclasses

import concurrent.futures as cf
import hashlib
import json
import os
import resource
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Optional

import numpy as np

from . import __version__
from .cache import Cache
from .install import InstallConfig
from .nif.reader import PARTICLE_TYPES, NifError, parse
from .nif2gltf import EXTRA_SLOTS, NifToGltf, TextureRef
from .textures import convert_texture, dedupe_textures, texture_out_rel
from .vfs import Vfs, norm
from .world import (ContentError, cell_file_rel, cell_to_json, content_fingerprint, content_problems, load_world,
                    select_cells, terrain_to_json, write_json)

# Wersje konwerterów zasobów – zmiana wymusza ponowną konwersję modeli/tekstur, więc są niezależne od wersji
# pakietu. Eksport świata ma własną wersję (WORLD_EXPORT_VERSION): nowe dane świata bez ponownej konwersji zasobów.
MODEL_CONVERTER = "nif2gltf-0.3.2"     # 0.3.2: kolidery i bomba cząsteczek (_compat_030); 0.3.0: OpenMW 0.52 – tryb kolorów cząsteczek, tryb NiBillboardNode, dzieci NiLODNode, NiLookAtController, wybór RootCollisionNode (_compat_020); 0.2.0: mapy otoczenia NiTextureEffect, parametry bump, normalne/UV/kolory NaN (_compat_018); 0.1.8: materiał cząstek we wszystkich modelach (_compat_016); 0.1.6: krzywe kwadratowe/TBC i kąty Eulera próbkowane jak OpenMW, stany NiSwitchNode; 0.1.3: extras.mw_bounding_box (węzeł „Bounding Box” – kolizja aktora)
# Starsze wersje, których wynik jest identyczny dla danego modelu (bez ponownej konwersji całej instalacji):
# 0.1.0 zerowało transformację każdego korzenia (poza Bip01) – identyczne, gdy korzeń jest jednostkowy albo silnik
# też go zeruje (NiNode o numerze 0); 0.1.1 stosowało transformację każdego korzenia – identyczne, gdy korzeń jest
# jednostkowy albo silnik go nie zeruje (korzeń-kształt). 0.1.2: zerowanie jak OpenMW (node.cpp).
_ROOT_CHECK: dict = {}


def _root_info(vfs, key: str) -> tuple:
    if key not in _ROOT_CHECK:
        from .nif2gltf import root_is_discarded, root_is_identity
        try:
            nif = parse(vfs.read(key), key)
            _ROOT_CHECK[key] = (root_is_identity(nif), root_is_discarded(nif))
        except Exception:
            _ROOT_CHECK[key] = (False, None)
    return _ROOT_CHECK[key]


def _compat_010(vfs, key: str) -> bool:
    ident, disc = _root_info(vfs, key)
    return ident or disc is True


def _compat_011(vfs, key: str) -> bool:
    ident, disc = _root_info(vfs, key)
    return ident or disc is False


def _compat_018(vfs, key: str, nif=None) -> bool:
    """0.2.0 daje ten sam wynik, gdy model nie ma map otoczenia (NiTextureEffect), tekstury bump, tekstur z
    innego zestawu UV (podstawowa, świecenie; każda od trzeciego zestawu), dodatkowych tekstur bez powtarzania ani wartości NaN/Inf
    w normalnych, współrzędnych tekstur i kolorach."""
    if nif is None:
        try:
            nif = parse(vfs.read(key), key)
        except Exception:
            return False
    for b in nif.blocks:
        if b.type == "NiTextureEffect":
            return False
        if b.type == "NiTexturingProperty":
            tx = b.get("textures") or {}
            if "bump" in tx or any(int(t.get("uv_set", 0)) > 1 for t in tx.values()) \
                    or int((tx.get("base") or {}).get("uv_set", 0)) or int((tx.get("glow") or {}).get("uv_set", 0)) \
                    or any(k in EXTRA_SLOTS and int(t.get("clamp", 3)) != 3 for k, t in tx.items()):
                return False
        if b.type in ("NiTriShapeData", "NiTriStripsData"):
            for f in ("normals", "uvs", "colors"):
                v = b.get(f)
                if v is not None and len(v) and not np.isfinite(np.asarray(v, dtype=np.float32)).all():
                    return False
    return True


def _compat_016(vfs, key: str, nif=None) -> bool:
    """0.1.8 dokłada pewność składowej świecenia cząstek (mw_particles.material): starsze modele z cząstkami bywały
    przenoszone bez niej, bo pole doszło bez zmiany wersji (śnieg, popiół, dym, para – 166 modeli gry)."""
    if nif is None:
        try:
            nif = parse(vfs.read(key), key)
        except Exception:
            return False
    return not any(b.type in PARTICLE_TYPES for b in nif.blocks) and _compat_018(vfs, key, nif)


def _compat_013(vfs, key: str) -> bool:
    """0.1.6 daje ten sam wynik, gdy model nie ma krzywych kwadratowych/TBC, obrotów Eulera ani węzłów przełączanych."""
    try:
        nif = parse(vfs.read(key), key)
    except Exception:
        return False

    def curved(v) -> bool:
        if isinstance(v, dict):
            if v.get("interp") in (2, 3, 4) and (v.get("xyz") or v.get("times") is not None):
                return True
            return any(curved(x) for x in v.values())
        return isinstance(v, (list, tuple)) and any(curved(x) for x in v if isinstance(x, (dict, list, tuple)))
    if not _compat_016(vfs, key, nif):
        return False
    for b in nif.blocks:
        if b.type in ("NiSwitchNode", "NiFltAnimationNode"):
            return False
        if b.type.endswith("Data") and "Shape" not in b.type and "Strips" not in b.type and any(curved(v) for v in b.f.values()):
            return False
    return True


def _compat_020(vfs, key: str) -> bool:
    """0.3.0 daje ten sam wynik, gdy model nie ma cząsteczek z kolorem innym niż AmbientAndDiffuse, billboardów w trybie
    innym niż AlwaysFaceCamera, NiLODNode, NiLookAtController ani RootCollisionNode, który nie jest dziś wybrany
    (findRootCollisionNode: ostatnie dziecko korzenia albo dowolne z napisem RCN)."""
    try:
        nif = parse(vfs.read(key), key)
    except Exception:
        return False
    types = {b.type for b in nif.blocks}
    if types & {"NiLODNode", "NiLookAtController"}:
        return False
    if any(b.type == "NiBillboardNode" and (int(b.get("flags", 0)) >> 5) & 3 for b in nif.blocks):
        return False
    if types & set(PARTICLE_TYPES) and any(
            b.type == "NiVertexColorProperty" and (int(b.get("vertex_mode", 2)) != 2 or int(b.get("lighting_mode", 1)) == 0) for b in nif.blocks):
        return False
    rc = {i for i, b in enumerate(nif.blocks) if b.type == "RootCollisionNode"}
    if rc:
        from .nif2gltf import collision_nodes
        return rc == collision_nodes(nif)
    return True


def _compat_030(vfs, key: str) -> bool:
    """0.3.2 daje ten sam wynik, gdy cząsteczki modelu nie mają koliderów ani bomby."""
    try:
        nif = parse(vfs.read(key), key)
    except Exception:
        return False
    return not {b.type for b in nif.blocks} & {"NiPlanarCollider", "NiSphericalCollider", "NiParticleBomb"}


# Starsza wersja zgodna z 0.2.0 dla danego modelu (None – 0.2.0 / 0.2.1)
_TO_020 = {"nif2gltf-0.1.0": lambda v, k: _compat_010(v, k) and _compat_013(v, k),
           "nif2gltf-0.1.1": lambda v, k: _compat_011(v, k) and _compat_013(v, k),
           "nif2gltf-0.1.3": _compat_013,
           "nif2gltf-0.1.6": _compat_016,
           "nif2gltf-0.1.8": _compat_018,
           "nif2gltf-0.2.0": None, "nif2gltf-0.3.0": None}
_VFX_TO_021 = {"nif2gltf-0.1.5": _compat_013, "nif2gltf-0.1.7": _compat_016, "nif2gltf-0.1.9": _compat_018,
               "nif2gltf-0.2.1": None, "nif2gltf-0.3.1": None}


def _converter_ok(prev_conv: str, converter: str, vfs, key: str) -> bool:
    if prev_conv == converter:
        return True
    table = {MODEL_CONVERTER: _TO_020, VFX_CONVERTER: _VFX_TO_021}.get(converter, {})
    if prev_conv not in table:
        return False
    chk = table[prev_conv]
    return (chk is None or chk(vfs, key)) and (prev_conv in ("nif2gltf-0.3.0", "nif2gltf-0.3.1") or _compat_020(vfs, key)) and _compat_030(vfs, key)


TEXTURE_CONVERTER = "tex2png-0.1.0"
# Animacje .kf (rodzaj „model”) mają własną wersję – zmiana nie wymusza konwersji wszystkich modeli.
KF_CONVERTER = "kf2anim-0.3.0"          # 0.3.0: krzywe kwadratowe/TBC próbkowane co 1/30 s (np. prędkość lotu skrzekacza); 0.2.0: grupy bez kluczy „start”/„stop” (broń, czary: Equip Start, Chop Start…)


# Modele efektów magii (meshes/e/) mają własną wersję – zmiana nie wymusza konwersji wszystkich modeli.
VFX_CONVERTER = "nif2gltf-0.3.3"        # 0.3.3: jak model 0.3.2; 0.3.1: jak model 0.3.0; 0.2.1: jak model 0.2.0; 0.1.9: jak model 0.1.8; 0.1.7: jak model 0.1.6; 0.1.5: mw_particles.initial (cząsteczki zapisane w NIF – handleParticleInitialState); 0.1.4: extras.mw_override_fx (tekstura cząsteczek efektu – overrideFirstRootTexture)


# Modele efektów spoza meshes/e/ (pociski WEAP VFX_*Bolt w meshes/w/) – ustawiane przy planowaniu konwersji świata.
VFX_MODELS: set = set()


def converter_for(key: str, converter: str) -> str:
    if converter != MODEL_CONVERTER:
        return converter
    if key.endswith(".kf"):
        return KF_CONVERTER
    return VFX_CONVERTER if key.startswith("meshes/e/") or key in VFX_MODELS else converter
WORLD_EXPORT_VERSION = 35         # 35: obiekty z wyników rozmów w refindex.json; 34: tekst skryptu do pierwszego NUL (ESMReader::getStringView); 33: pisownia identyfikatorów jak w globalnej puli RefId OpenMW (refids.py); 32: objects.json i modele wszystkich obiektów danych (także nieumieszczonych w żadnej komórce), liczba referencji w refindex.json („n”), składniki bez atrybutu/umiejętności efektów, które ich nie mają (audyt 2026-12); 31: rekordy w kolejności wczytania zamiast alfabetycznej (magazyny ESMStore, etap 11B); 30: regions.json – wszystkie regiony, tekst źródłowy skryptów (core.regions, core.mwscripts – etap 11B, blok D); 29: pathgrid „auto” (PathGridPoint.autoGenerated), modele 1. osoby (xbase_anim.1st), listy LEVC wbudowanych skryptów Lua (etap 11B, blok C); 28: index.json „exteriors” – siatka wszystkich komórek zewnętrznych danych (onNewExterior, etap 11B); 27: modele i tekstury krwi (GMST Blood_Model_*, Blood_Texture_*) do combat/local.lua (etap 11B); 26: dodatkowe źródła animacji (records/index.json „additional_anims”, etap 11); 25: walidacja rekordów jak ESMStore::validate, klucze MISC z referencji (etap 11); 24: daleki teren world/distant/land.{json,bin}, skóry wilkołaka w modelach; 23: VFX_Reflect (activespells.cpp) w objects.json; 22: modele pocisków efektów spoza meshes/e/ z wersją VFX (export_state vfx_models); 21: modele efektów magii (STAT/WEAP z MGEF: Casting/Bolt/Hit/Area Visual, VFX_Default*, VFX_Multiple*, VFX_Hands) w objects.json, tekstury cząsteczek PTEX; 20: obiekty stawiane przez skrypty (PlaceAtPC/PlaceAtMe/PlaceItem/PlaceItemCell) w objects.json; 19: stworzenia przywołań (GMST sMagic…ID) w objects.json; 18: części ciała wszystkich grywalnych ras (okno rasy tworzenia postaci);
                                  # 17: filmy (video/*.ogv – lokalnie przez ffmpeg), ekrany ładowania (splash/), fallback Movies_*;
# 16: tekstury interfejsu i ikony (icons/), FontColor; 15: tekstury wody (textures/water); 14: fallbacki pogody/wody/księżyców, tekstury nieba i słońca; 13: SNDG (generatory dźwięków stworzeń); 12: world/fallbacks.json (pytania o klasę, awans); 11: mapa świata (world/map/); 10: głosy (sound/vo), muzyka (music/), szanse dźwięków regionów (etap 10); 9: stworzenia z punktów LEVC i znaczniki (etap 8); 8: siatki ścieżek PGRD w komórkach (etap 8); 2: world/records/ (etap 1); 3: rekordy etapu 3, dźwięki (sound/); 4: SPEL (etap 4); 5: skrypty; 6: dialogi (etap 6); 7: MGEF, ENCH (etap 7)

_VFS: Optional[Vfs] = None
_OUT: Optional[Path] = None
_BASE: Optional[Path] = None
_BASE_TEX: frozenset = frozenset()
CANCEL = False  # ustawiane przez SIGTERM/SIGINT – bezpieczne przerwanie po bieżących zasobach


class Cancelled(Exception):
    pass


def _worker_init(cfg: dict, out: str, base: str = "", base_tex: frozenset = frozenset()):
    import signal
    global _VFS, _OUT, _BASE, _BASE_TEX
    signal.signal(signal.SIGINT, signal.SIG_IGN)  # przerwanie obsługuje proces główny
    _VFS = Vfs.from_install(cfg["data_dirs"], cfg["archives"])
    _OUT = Path(out)
    _BASE = Path(base) if base else None
    _BASE_TEX = base_tex


def _rss_mb() -> float:
    return resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1024.0


def convert_model_job(key: str) -> dict:
    """Konwersja jednego NIF (wywoływana w procesie roboczym)."""
    t0 = time.perf_counter()
    vfs, out = _VFS, _OUT
    data = vfs.read(key)
    sha = hashlib.sha256(data).hexdigest()
    rel = key.rsplit(".", 1)[0] + ".glb"
    out_path = out / rel
    deps: list[str] = []

    def resolve(name: str):
        k = vfs.resolve_texture(name)
        if k is None:
            return None
        if k not in deps:
            deps.append(k)
        # tekstura dostępna w bazowej (współdzielonej) konwersji ⇒ odwołanie do niej zamiast kopii
        png = (_BASE if (_BASE is not None and k in _BASE_TEX) else out) / texture_out_rel(k)
        uri = os.path.relpath(png, out_path.parent).replace(os.sep, "/")
        return TextureRef(uri=uri, source_path=k)

    if key.endswith(".kf"):
        return _convert_kf_job(key, data, sha, out, t0)
    try:
        nif = parse(data, key)
        glb, rep = NifToGltf(nif, key, resolve).convert()
        out_path.parent.mkdir(parents=True, exist_ok=True)
        tmp = out_path.with_suffix(".glb.tmp")
        tmp.write_bytes(glb)
        os.replace(tmp, out_path)
        r = rep.to_dict()
        status = "ok"
        err = None
        size = len(glb)
    except (NifError, Exception) as e:  # noqa: BLE001 – błąd zasobu nie może przerwać całej konwersji
        r, status, err, size = None, "error", f"{type(e).__name__}: {e}", 0
    return {"key": key, "sha256": sha, "status": status, "error": err, "report": r, "deps": deps,
            "outputs": [rel] if status == "ok" else [], "out_size": size, "in_size": len(data),
            "duration_ms": (time.perf_counter() - t0) * 1000, "rss_mb": _rss_mb()}


def kf_out_rel(key: str) -> str:
    return key.rsplit(".", 1)[0] + ".anim.json"


def sibling_kf(vfs: Vfs, mesh_key: str) -> Optional[str]:
    """Konwencja gry: animacje modelu „dir/name.nif” leżą w „dir/xname.kf”."""
    d, _, f = mesh_key.rpartition("/")
    k = f"{d}/x{f.rsplit('.', 1)[0]}.kf" if d else f"x{f.rsplit('.', 1)[0]}.kf"
    return k if k in vfs.files else None


def additional_kfs(vfs: Vfs, kf_key: str) -> list[str]:
    """Animation::loadAdditionalAnimations (OpenMW, [Game] use additional anim sources): dla „meshes/X.kf” wszystkie
    pliki .kf z „animations/X/” (rekurencyjnie, kolejność VFS – alfabetyczna); późniejsze źródła mają pierwszeństwo."""
    if not kf_key.startswith("meshes/") or "." not in kf_key.rsplit("/", 1)[-1]:
        return []
    d = "animations/" + kf_key[len("meshes/"):].rsplit(".", 1)[0] + "/"
    return sorted(vfs.list(d, ".kf"))


def _convert_kf_job(key, data, sha, out, t0):
    from .kf2anim import convert_kf
    rel = kf_out_rel(key)
    try:
        doc, rep = convert_kf(parse(data, key), key)
        p = out / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        tmp = p.with_suffix(".tmp")
        tmp.write_text(json.dumps(doc, ensure_ascii=False, separators=(",", ":")))
        os.replace(tmp, p)
        r, status, err, size = rep.to_dict(), "ok", None, p.stat().st_size
    except Exception as e:  # noqa: BLE001
        r, status, err, size = None, "error", f"{type(e).__name__}: {e}", 0
    return {"key": key, "sha256": sha, "status": status, "error": err, "report": r, "deps": [],
            "outputs": [rel] if status == "ok" else [], "out_size": size, "in_size": len(data),
            "duration_ms": (time.perf_counter() - t0) * 1000, "rss_mb": _rss_mb()}


def convert_texture_job(key: str) -> dict:
    t0 = time.perf_counter()
    vfs, out = _VFS, _OUT
    data = vfs.read(key)
    sha = hashlib.sha256(data).hexdigest()
    rel = texture_out_rel(key)
    try:
        info = convert_texture(data, out / rel)
        status, err = "ok", None
        size = (out / rel).stat().st_size
    except Exception as e:  # noqa: BLE001
        info, status, err, size = None, "error", f"{type(e).__name__}: {e}", 0
    return {"key": key, "sha256": sha, "status": status, "error": err, "report": info, "deps": [],
            "outputs": [rel] if status == "ok" else [], "out_size": size, "in_size": len(data),
            "duration_ms": (time.perf_counter() - t0) * 1000, "rss_mb": _rss_mb()}


@dataclass
class Options:
    out: Path
    cells: list[str] = field(default_factory=list)
    grids: list[tuple] = field(default_factory=list)
    all_cells: bool = False
    all_models: bool = False
    all_textures: bool = False
    jobs: int = 0
    verify_hash: bool = False
    base_out: Optional[Path] = None  # współdzielona konwersja bazowa (profil = nakładka tylko z różnicami)
    bake_godot: str = ""        # ścieżka do binarki Godota ⇒ wypiekanie GLB → .scn z teksturami VRAM
    bake_project: str = ""      # katalog projektu Godota (z tools/bake_models.gd)
    bake_compress: str = "s3tc"   # True: liczy SHA-256 zawsze; False: pomija pliki o tym samym rozmiarze i mtime
    max_tasks_per_child: int = 200
    flora: Optional[dict] = None  # ustawienia roślinności (flora.Settings) – None = wyłączona


PROGRESS_JSON = False  # True: postęp jako linie JSON na stdout (launcher Godota)


def emit(event: str, **kw):
    if PROGRESS_JSON:
        print("MWPROGRESS " + json.dumps({"event": event, **kw}, ensure_ascii=False), flush=True)


class Progress:
    def __init__(self, label: str, total: int, log: Callable[[str], None]):
        self.label, self.total, self.log = label, total, log
        self.done = 0
        self.t0 = time.perf_counter()
        self.last = 0.0

    def step(self, n: int = 1):
        self.done += n
        now = time.perf_counter()
        if PROGRESS_JSON and (now - self.last > 0.25 or self.done == self.total):
            emit("progress", stage=self.label, done=self.done, total=self.total)
        if now - self.last > 1.0 or self.done == self.total:
            self.last = now
            el = now - self.t0
            rate = self.done / el if el > 0 else 0
            eta = (self.total - self.done) / rate if rate > 0 else 0
            pct = 100.0 * self.done / self.total if self.total else 100
            self.log(f"[{self.label}] {self.done}/{self.total} ({pct:.1f}%) {rate:.1f}/s, pozostało ~{eta:.0f} s")


def _needs(cache: Cache, kind: str, key: str, vfs: Vfs, converter: str, verify: bool, out: Path) -> tuple[bool, str]:
    info = vfs.info(key)
    prev = cache.get(kind, key)
    if prev is None or prev["status"] != "ok" or not _converter_ok(prev["converter"], converter, vfs, key):
        return True, "nowy/zmiana wersji/poprzedni błąd" if prev else "nowy"
    if prev["converter"] != converter:
        cache.set_converter(kind, key, converter)
    if any(not (out / o).exists() for o in (prev["outputs"] or [])):
        return True, "brak pliku wynikowego"
    if prev["source"] != info.source:
        return True, "zmiana źródła (inny mod/archiwum)"
    if not verify and prev["size"] == info.size and abs((prev["mtime"] or 0) - info.mtime) < 1e-3:
        return False, "bez zmian (rozmiar+mtime)"
    sha = vfs.sha256(key)
    if sha != prev["sha256"]:
        return True, "zmiana zawartości (SHA-256)"
    return False, "bez zmian (SHA-256)"


def _run_jobs(fn, keys: list[str], cfg: InstallConfig, opts: Options, label: str, log, cache: Cache, kind: str,
              converter: str, vfs: Vfs, stats: dict, base_tex: frozenset = frozenset()):
    jobs = opts.jobs or max(1, min(4, (os.cpu_count() or 2)))
    prog = Progress(label, len(keys), log)
    results = []
    emit("stage", stage=label, total=len(keys))
    if not keys:
        return results
    t0 = time.perf_counter()
    initargs = (cfg.to_dict(), str(opts.out), str(opts.base_out or ""), base_tex)
    executor = None
    cancelled = False

    def record(res):
        info = vfs.info(res["key"])
        cache.put(kind, res["key"], source=info.source, sha256=res["sha256"], size=info.size, mtime=info.mtime,
                  converter=converter_for(res["key"], converter), status=res["status"], error=res["error"], outputs=res["outputs"],
                  deps=res["deps"], report=res["report"], duration_ms=res["duration_ms"])
        results.append(res)
        if res["status"] != "ok":
            emit("asset_error", stage=label, key=res["key"], error=res["error"])
        prog.step()

    try:
        if jobs == 1:
            _worker_init(*initargs)
            import signal
            signal.signal(signal.SIGINT, _on_signal)
            for k in keys:
                if CANCEL:
                    cancelled = True
                    break
                record(fn(k))
        else:
            extra = {}
            if sys.version_info >= (3, 11):  # recykling procesów (ograniczenie RAM); Python 3.10 go nie ma
                extra["max_tasks_per_child"] = opts.max_tasks_per_child
            executor = cf.ProcessPoolExecutor(max_workers=jobs, initializer=_worker_init, initargs=initargs, **extra)
            pending = set()
            it = iter(keys)
            for _ in range(jobs * 4):  # ograniczona kolejka – szybka reakcja na anulowanie, kontrola RAM
                k = next(it, None)
                if k is None:
                    break
                pending.add(executor.submit(fn, k))
            while pending:
                done, pending = cf.wait(pending, timeout=0.5, return_when=cf.FIRST_COMPLETED)
                for f in done:
                    record(f.result())
                if CANCEL:
                    cancelled = True
                    for f in pending:
                        f.cancel()
                    for f in cf.as_completed([f for f in pending if not f.cancelled()]):
                        record(f.result())  # dokończone zadania też zapisujemy
                    break
                for _ in range(len(done)):
                    k = next(it, None)
                    if k is not None:
                        pending.add(executor.submit(fn, k))
    except cf.process.BrokenProcessPool:
        cancelled = True  # procesy robocze zabite (np. sygnał do grupy procesów)
    finally:
        if executor:
            executor.shutdown(wait=True, cancel_futures=True)
    el = time.perf_counter() - t0
    ok = [r for r in results if r["status"] == "ok"]
    stats[label] = {
        "converted": len(results), "ok": len(ok), "errors": len(results) - len(ok), "seconds": round(el, 3),
        "per_second": round(len(results) / el, 2) if el > 0 else None,
        "input_mb": round(sum(r["in_size"] for r in results) / 1e6, 3),
        "output_mb": round(sum(r["out_size"] for r in results) / 1e6, 3),
        "worker_peak_rss_mb": round(max((r["rss_mb"] for r in results), default=0), 1),
        "mean_ms": round(sum(r["duration_ms"] for r in results) / len(results), 2),
        "max_ms": round(max(r["duration_ms"] for r in results), 2) if results else 0, "jobs": jobs,
    } if results else {"converted": 0, "ok": 0, "errors": 0, "seconds": round(el, 3), "jobs": jobs}
    if cancelled:
        stats[label]["cancelled"] = True
        raise Cancelled(label)
    return results


def _on_signal(signum, frame):
    global CANCEL
    CANCEL = True


def _write_lua_config(cfg: InstallConfig, wdir: Path) -> int:
    """etap 11B: skrypty Lua OpenMW zweryfikowanych modów – katalogi VFS i pliki .omwscripts dla gry (main.gd)."""
    lua_cfg = wdir / "lua.json"
    if cfg.lua_scripts:
        write_json(lua_cfg, {"format": "mwgodot-lua", "version": 1, "data_dirs": list(cfg.data_dirs),
                             "omwscripts": list(cfg.lua_scripts)})
    elif lua_cfg.exists():
        lua_cfg.unlink()
    return len(cfg.lua_scripts)


def _check_cancel(label: str) -> None:
    """Etapy poza pulą zasobów (świat, roślinność): przerwanie także między komórkami i etapami."""
    if CANCEL:
        raise Cancelled(label)


def _in_base(base_cache: Optional[Cache], base_out: Optional[Path], kind: str, key: str, vfs: Vfs,
             converter: str) -> bool:
    """Czy zasób jest już poprawnie przekonwertowany w bazie i pochodzi z tego samego pliku źródłowego."""
    if base_cache is None:
        return False
    prev = base_cache.get(kind, key)
    info = vfs.info(key)
    if prev is None or info is None or prev["status"] != "ok" or not _converter_ok(prev["converter"], converter, vfs, key):
        return False
    if prev["source"] != info.source or prev["size"] != info.size or abs((prev["mtime"] or 0) - info.mtime) > 1e-3:
        return False
    return all((base_out / o).exists() for o in (prev["outputs"] or []))


class _Base:
    """Dostęp do współdzielonej konwersji bazowej (tylko do odczytu)."""
    cache: Optional[Cache] = None
    out: Optional[Path] = None
    tex: frozenset = frozenset()


def _drop_overlay_output(cache: Cache, kind: str, key: str, out: Path) -> int:
    """Nakładka profilu: usuwa wynik zasobu zapisany wcześniej w profilu (np. przez mod, który już nie jest aktywny
    albo został zaktualizowany do pliku identycznego z bazą) i jego wpis w pamięci podręcznej profilu – inaczej plik
    w profilu zasłaniałby wersję z bazy (gra szuka najpierw w profilu)."""
    prev = cache.get(kind, key)
    if prev is None:
        return 0
    n = 0
    for o in prev.get("outputs") or []:
        p = Path(out) / o
        if p.is_file():
            p.unlink()
            n += 1
            d = p.parent                                # puste katalogi po usuniętym zasobie
            while d != Path(out) and d.is_dir() and not any(d.iterdir()):
                d.rmdir()
                d = d.parent
    cache.db.execute("DELETE FROM assets WHERE kind=? AND key=?", (kind, key))
    return n


OVERLAY_STALE: dict = {}


def _purge_stale_overlay(cache: Cache, kind: str, vfs: Vfs, out: Path) -> int:
    """Nakładka profilu: zasoby z pamięci podręcznej profilu, których nie ma już w VFS (mod usunięty) – pliki
    wynikowe i wpisy usuwane."""
    n = 0
    for e in cache.all(kind):
        if e["key"] not in vfs.files:
            n += _drop_overlay_output(cache, kind, e["key"], out) or 1
    return n


def _plan(cache: Cache, kind: str, keys, vfs: Vfs, converter: str, opts: Options) -> tuple[list, int, int]:
    """(do konwersji, bez zmian, z bazy) – zasoby obecne w bazie nie są kopiowane do nakładki profilu."""
    todo, skipped, from_base = [], 0, 0
    overlay = _Base.cache is not None and _Base.out is not None
    if overlay:
        OVERLAY_STALE[kind] = _purge_stale_overlay(cache, kind, vfs, opts.out)
    for k in sorted(keys):
        if k not in vfs.files:
            continue
        conv = converter_for(k, converter)
        if _in_base(_Base.cache, _Base.out, kind, k, vfs, conv):
            from_base += 1
            if overlay:
                OVERLAY_STALE[kind] = OVERLAY_STALE.get(kind, 0) + _drop_overlay_output(cache, kind, k, opts.out)
            continue
        if _needs(cache, kind, k, vfs, conv, opts.verify_hash, opts.out)[0]:
            todo.append(k)
        else:
            skipped += 1
    cache.db.commit()
    return todo, skipped, from_base


def _deps(cache: Cache, key: str) -> list:
    c = cache.get("model", key)
    if (c is None or not c.get("deps")) and _Base.cache is not None:
        c = _Base.cache.get("model", key)
    return (c or {}).get("deps") or []


def _base_world_key() -> str:
    if _Base.out is None:
        return ""
    try:
        st = json.loads((_Base.out / ".mwconv" / "export_state.json").read_text())
        return hashlib.sha256(json.dumps(st.get("key"), sort_keys=True, default=str).encode()).hexdigest()
    except (OSError, ValueError):
        return ""


def _flora_settings(opts):
    from . import flora
    return flora.Settings(**{k: v for k, v in (opts.flora or {}).items() if k in flora.Settings.__dataclass_fields__})


ACTOR_SKELETONS = {"male": "meshes/base_anim.nif", "female": "meshes/base_anim_female.nif",
                   "beast": "meshes/base_animkna.nif"}
ACTOR_ANIMS = {"base": "meshes/xbase_anim.kf", "female": "meshes/xbase_anim_female.kf",
               "beast": "meshes/xbase_animkna.kf"}
# NpcAnimation::VM_FirstPerson (getActorSkeleton(firstPerson)): [Models] xbaseanim1st / baseanimfemale1st /
# baseanimkna1st i animacje 1. osoby (xbase_anim.1st.kf, dla ras zwierzęcych także xbase_animkna.1st.kf)
FIRST_PERSON_MODELS = ("meshes/xbase_anim.1st.nif", "meshes/base_anim_female.1st.nif", "meshes/base_animkna.1st.nif",
                       "meshes/xbase_anim.1st.kf", "meshes/xbase_animkna.1st.kf",
                       "meshes/xargonian_swimkna.kf")      # [Models] xargonianswimkna (pływanie Argonian, 3. osoba)
# [Models] wolfskin / wolfskin1st (getActorSkeleton dla wilkołaka) z wariantem „x” (correctActorModelPath) – skóra
# wilkołaka z animacjami (.kf obok)
WEREWOLF_MODELS = ("meshes/wolf/skin.nif", "meshes/wolf/xskin.nif", "meshes/wolf/skin.1st.nif",
                   "meshes/wolf/xskin.1st.nif")


def _script_objects(world, dialogues=()) -> set:
    """Identyfikatory obiektów, do których skrypty i wyniki rozmów odwołują się po nazwie (obiekt->F, "obiekt".zmienna,
    argumenty tekstowe funkcji działających na obiektach) – wyszukiwane potem w całym świecie (jak World::searchPtr)."""
    out = set()

    def walk(n):
        if isinstance(n, list):
            if n and n[0] == "call" and len(n) == 4:
                if isinstance(n[1], str):
                    out.add(n[1].lower())
            if n and n[0] in ("member", "ref") and isinstance(n[1], str):
                out.add(n[1].lower())
            if n and n[0] == "str" and len(n) == 2 and isinstance(n[1], str) and len(n[1]) < 40:
                out.add(n[1].lower())
            for x in n:
                walk(x)
    for sc in world.records.get("SCPT", {}).values():
        walk(sc.get("body", []))
    for d in dialogues:                       # np. "chest_small_02_anararen"->AddItem – skrzynia bez skryptu
        for i in d["infos"]:
            walk(i.get("result_body") or [])
    return out


def _ref_index(world, wdir, write_json, dialogues=()) -> dict:
    """world/refindex.json: id obiektu → {"sid", "cell"} pierwszej referencji w świecie (OpenMW: World::searchPtr –
    najpierw aktywne komórki, potem pozostałe), dla NPC, stworzeń, obiektów ze skryptami i obiektów nazwanych
    w skryptach. Pozwala skryptom (Enable/Disable, AddItem, zmienne obiektów) działać na niewczytanych komórkach."""
    wanted = _script_objects(world, dialogues)
    for typ in ("NPC_", "CREA"):
        wanted |= set(world.records.get(typ, {}).keys())
    for bid, o in world.objects.items():
        if o.get("script"):
            wanted.add(bid)
    idx = {}
    for k in sorted(world.cells):
        for mr in world.cells[k].refs.values():
            b = mr.ref.base.lower()
            if b in wanted:
                if b not in idx:
                    idx[b] = {"sid": mr.sid, "cell": k, "n": 0}
                idx[b]["n"] += 1              # ESMStore::getRefCount (AddItem na rekordzie bazowym)
    write_json(wdir / "refindex.json", idx)
    # znaczniki (etap 8): więzienie (GoToJail), boska interwencja, interwencja Almsivi – wszystkie komórki
    markers: dict = {}
    entrance: dict = {}                       # wnętrze → pozycja drzwi do niego w świecie zewnętrznym
    for k in sorted(world.cells):
        if not k.startswith("ext:"):
            continue
        for mr in world.cells[k].refs.values():
            dc = (mr.ref.extra or {}).get("door_dest_cell")
            if dc and (mr.ref.extra or {}).get("door_dest"):
                entrance.setdefault(str(dc).lower(), [round(float(v), 2) for v in mr.ref.pos])
    for k in sorted(world.cells):
        for mr in world.cells[k].refs.values():
            b = mr.ref.base.lower()
            if b in ("prisonmarker", "divinemarker", "templemarker"):
                m = {"cell": k, "name": world.cells[k].cell.name, "pos": [round(float(v), 2) for v in mr.ref.pos],
                     "rot": [round(float(v), 5) for v in mr.ref.rot]}
                ent = entrance.get(world.cells[k].cell.name.lower()) if world.cells[k].cell.interior else None
                if ent:
                    m["exterior"] = ent
                markers.setdefault(b, []).append(m)
    write_json(wdir / "markers.json", markers)
    return {"objects": len(idx), "markers": {m: len(v) for m, v in markers.items()}}


# Etap 10: tekstury interfejsu jak w układach OpenMW (openmw_book.layout, openmw_scroll.layout) i ilustracje
# książek (BookArt/ – znaczniki <IMG SRC=…> w tekstach BOOK).
UI_TEXTURE_PREFIXES = ("textures/tx_menubook", "textures/scroll.",
                       # etap 10: niebo – chmury pogód (Weather_*_Cloud_Texture), tarcza słońca i blask
                       "textures/tx_sky_", "textures/tx_sun_",
                       # etap 10: prosta woda OpenMW (Water_SurfaceTexture: water00–31) i kręgi na wodzie
                       "textures/water/",
                       # etap 10: interfejs w stylu Morrowinda – ramki okien, przyciski, paski, tła ikon, kursor,
                       # kompas, ikony przedmiotów i efektów (icons/), znaki urodzenia
                       "textures/menu_", "textures/tx_cursor", "textures/compass", "textures/target",
                       "textures/door_icon", "textures/cursor_drop_ground", "textures/birthsigns/",
                       "textures/levelup/", "icons/",
                       # etap 10 (2.4): nakładka ekranu wilkołaka (WindowManager: textures\\werewolfoverlay.dds)
                       "textures/werewolfoverlay",
                       # nakładka po obrażeniach (WindowManager::activateHitOverlay)
                       "textures/bm_player_hit_01", "textures/player_hit_01",
                       # start gry: ekrany ładowania (Splash/ – LoadingScreen::findSplashScreens)
                       "splash/")


def ui_textures(vfs) -> set:
    exts = (".dds", ".tga", ".bmp")
    out = {k for k in vfs.list("bookart/") if k.endswith(exts)}
    for p in UI_TEXTURE_PREFIXES:
        out |= {k for k in vfs.list(p) if k.endswith(exts)}
    return out


def write_image_index(vfs, out: Path) -> int:
    """Etap 11B: spis obrazów VFS (textures/, bookart/, icons/ – nazwy z oryginalnym rozszerzeniem, bez treści)
    dla Misc::ResourceHelpers::correctResourcePath w Lua (vfs.exists: .dds albo oryginalne rozszerzenie)."""
    exts = (".dds", ".tga", ".bmp")
    names = sorted({k for p in ("textures/", "bookart/", "icons/") for k in vfs.list(p) if k.endswith(exts)})
    write_json(out / "world" / "vfs_images.json", names)
    return len(names)


def _copy_vfs(vfs, k: str, out: Path) -> str:
    """Kopia pliku z VFS do <out>/<k> (zapis atomowy); „unchanged”, gdy rozmiar i czas modyfikacji się zgadzają.
    Etap 11: w profilu z modami plik identyczny z kopią w konwersji bazowej (rozmiar i czas modyfikacji źródła)
    nie jest kopiowany („base” – gra czyta go z bazy); jego kopia z poprzedniego zestawu modów jest usuwana."""
    info = vfs.info(k)
    if info is None:
        return "missing"
    dst = out / k
    if _Base.out is not None and Path(_Base.out).resolve() != Path(out).resolve():
        b = Path(_Base.out) / k
        if b.is_file() and b.stat().st_size == info.size and abs(b.stat().st_mtime - info.mtime) < 1e-3:
            if dst.is_file():
                dst.unlink()
            return "base"
    if dst.is_file() and dst.stat().st_size == info.size and abs(dst.stat().st_mtime - info.mtime) < 1e-3:
        return "unchanged"
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_name(dst.name + ".tmp")
    tmp.write_bytes(vfs.read(k))
    os.utime(tmp, (info.mtime, info.mtime))
    tmp.replace(dst)
    return "copied"


def _sounds(world, vfs, out: Path, log) -> dict:
    """Etap 3: pliki dźwięków efektów (rekordy SOUN, katalog Sound/) → <out>/sound/… bez zmian formatu (WAV/MP3
    wczytuje gra). Etap 10: także głosy (Sound/Vo – kwestie dialogów i Say) oraz muzyka (Music/Explore, Battle,
    Special). Kopiowane tylko zmienione (rozmiar + czas modyfikacji) – pliki zostają lokalnie w katalogu wyników."""
    res = {"copied": 0, "unchanged": 0, "missing": 0, "base": 0}
    missing = []
    for s in world.records.get("SOUN", {}).values():
        f = s.get("file")
        if not f:
            continue
        r = _copy_vfs(vfs, norm("sound/" + f), out)
        res[r] += 1
        if r == "missing":
            missing.append(f)
    extra = {}
    for prefix, name in (("sound/vo/", "voices"), ("music/", "music")):
        c = {"copied": 0, "unchanged": 0, "base": 0}
        for k in vfs.list(prefix):
            if k.endswith((".mp3", ".wav")):
                c[_copy_vfs(vfs, k, out)] += 1
        extra[name] = c
    if res["copied"] or missing or extra["voices"]["copied"] or extra["music"]["copied"]:
        log(f"Dźwięki: skopiowano {res['copied']}, bez zmian {res['unchanged']}, z bazy {res['base']}, brak plików "
            f"{len(missing)}; głosy: {extra['voices']}, muzyka: {extra['music']}")
    return {**res, "missing_sample": sorted(missing)[:10], **extra}


def _expand_leveled(world, ids) -> set:
    """Id przedmiotów z rozwinięciem list poziomowanych (LEVI) – wszystkie możliwe wyniki losowania."""
    levi = world.records.get("LEVI", {})
    out, todo, seen = set(), list(ids), set()
    while todo:
        i = todo.pop()
        if i in seen:
            continue
        seen.add(i)
        if i in levi:
            todo += [(x.get("id") or "").lower() for x in levi[i].get("items", [])]
        else:
            out.add(i)
    return out


def _leveled_creatures(world, keys) -> set:
    """Stworzenia możliwe do wylosowania z punktów pojawiania się (LEVC) w wybranych komórkach (etap 8)."""
    levc = world.records.get("LEVC", {})
    out, todo, seen = set(), [], set()
    for k in keys:
        for mr in world.cells[k].refs.values():
            b = mr.ref.base.lower()
            if b in levc:
                todo.append(b)
    while todo:
        i = todo.pop()
        if i in seen:
            continue
        seen.add(i)
        if i in levc:
            todo += [(x.get("id") or "").lower() for x in levc[i].get("items", [])]
        elif i:
            out.add(i)
    return out


# Listy LEVC używane przez wbudowane skrypty Lua OpenMW (scripts/omw/cellhandlers.lua: ryby w komórkach
# zewnętrznych spoza danych – onNewExterior). Stworzenia z tych list tworzy world.createObject w trakcie gry.
LUA_BUILTIN_LEVELLED = ("h2o_all_lev-2",)


def _lua_builtin_levelled(world) -> set:
    levc = world.records.get("LEVC", {})
    out, todo, seen = set(), [i for i in LUA_BUILTIN_LEVELLED if i in levc], set()
    while todo:
        i = todo.pop()
        if i in seen:
            continue
        seen.add(i)
        if i in levc:
            todo += [(x.get("id") or "").lower() for x in levc[i].get("items", [])]
        elif i in world.objects:
            out.add(i)
    return out


PLACE_FUNCTIONS = ("placeatpc", "placeatme", "placeitem", "placeitemcell")


def _script_placed(world) -> set:
    """Obiekty stawiane w świecie przez skrypty (PlaceAtPC/PlaceAtMe/PlaceItem/PlaceItemCell – OpenMW tworzy
    referencję z dowolnego rekordu), z rozwinięciem list (LEVC/LEVI): model, animacje i obiekt w objects.json,
    także gdy obiekt nie występuje w żadnej przekonwertowanej komórce (np. dremora_lord ze skryptu zadania)."""
    lev = {**world.records.get("LEVC", {}), **world.records.get("LEVI", {})}
    out, todo, seen = set(), [], set()

    def walk(n):
        if isinstance(n, list):
            if len(n) == 4 and n[0] == "call" and str(n[2]).lower() in PLACE_FUNCTIONS:
                args = n[3] if isinstance(n[3], list) else []
                if args and isinstance(args[0], list) and len(args[0]) == 2 and args[0][0] == "str":
                    todo.append(str(args[0][1]).lower())
            for x in n:
                walk(x)
    for sc in world.records.get("SCPT", {}).values():
        walk(sc.get("body", []))
    while todo:
        i = todo.pop()
        if i in seen:
            continue
        seen.add(i)
        if i in lev:
            todo += [(x.get("id") or "").lower() for x in lev[i].get("items", [])]
        elif i in world.objects:
            out.add(i)
    return out


# Domyślne efekty i pociski magii (spellcasting.cpp, projectilemanager.cpp, character.cpp, spelleffects.cpp)
VFX_DEFAULTS = ("vfx_defaultcast", "vfx_defaultbolt", "vfx_defaulthit", "vfx_defaultarea", "vfx_hands",
                "vfx_summon_start", "vfx_summon_end", "vfx_soul_trap", "vfx_reflect", "vfx_absorb")


def _magic_vfx(world) -> set:
    """Modele efektów magii (STAT Casting/Hit/Area Visual i WEAP Bolt Visual z MGEF, VFX_Default*, VFX_Hands,
    VFX_Multiple<n>) – OpenMW wczytuje je z rekordów w chwili rzucenia, więc nie występują w komórkach."""
    out = set()
    for e in world.records.get("MGEF", {}).values():
        for k in ("cast_vfx", "bolt_vfx", "hit_vfx", "area_vfx"):
            v = str(e.get(k) or "").lower()
            if v and v in world.objects:
                out.add(v)
    for v in VFX_DEFAULTS:
        if v in world.objects:
            out.add(v)
    for v in world.objects:
        if v.startswith("vfx_multiple"):
            out.add(v)
    return out


def _gmst_str(world, name: str) -> str:
    g = world.records.get("GMST", {}).get(name.lower()) or world.records.get("GMST", {}).get(name)
    return str((g or {}).get("value") or "") if g else ""


def _blood_models(world, vfs, fb) -> set:
    """Modele krwi trafień (Blood_Model_0..2 z GMST albo [Blood] Morrowind.ini – ścieżka względem meshes/)."""
    out = set()
    for i in range(3):
        v = _gmst_str(world, "Blood_Model_%d" % i) or fb.get("Blood_Model_%d" % i, "")
        if v:
            mk = vfs.resolve_mesh(v)
            if mk:
                out.add(mk)
    return out


def _blood_textures(world, vfs, fb) -> set:
    """Tekstury krwi (Blood_Texture_0..7 z GMST albo [Blood] Morrowind.ini) – podmiana tekstury cząsteczek modelu krwi."""
    out = set()
    for i in range(8):
        v = _gmst_str(world, "Blood_Texture_%d" % i) or fb.get("Blood_Texture_%d" % i, "")
        if v:
            k = vfs.resolve_texture(v)
            if k:
                out.add(k)
    return out


def _magic_particle_textures(world, vfs) -> set:
    """Tekstury cząsteczek efektów (PTEX) – podmieniane w modelach efektów (overrideFirstRootTexture)."""
    out = set()
    for e in world.records.get("MGEF", {}).values():
        t = str(e.get("particle") or "")
        if t:
            k = vfs.resolve_texture(t)
            if k:
                out.add(k)
    return out


# Przywołania (OpenMW summoning.cpp getSummonMap): GMST z identyfikatorami stworzeń efektów przywołania
SUMMON_GMSTS = ("sMagicScampID", "sMagicClannfearID", "sMagicDaedrothID", "sMagicDremoraID", "sMagicAncestralGhostID",
                "sMagicSkeletalMinionID", "sMagicLeastBonewalkerID", "sMagicGreaterBonewalkerID", "sMagicBonelordID",
                "sMagicWingedTwilightID", "sMagicHungerID", "sMagicGoldenSaintID", "sMagicFlameAtronachID",
                "sMagicFrostAtronachID", "sMagicStormAtronachID", "sMagicCenturionSphereID", "sMagicFabricantID",
                "sMagicCreature01ID", "sMagicCreature02ID", "sMagicCreature03ID", "sMagicCreature04ID",
                "sMagicCreature05ID")


def _summon_creatures(world) -> set:
    """Stworzenia przywoływane czarami (efekty Summon*): wartości GMST z danych (także modów) – model, animacje
    i obiekt w objects.json, żeby przywołanie było pełnym aktorem w dowolnej komórce."""
    g = world.records.get("GMST", {})
    out = set()
    for gid in SUMMON_GMSTS:
        v = str((g.get(gid.lower()) or {}).get("value") or "").lower()
        if v and v in world.objects:
            out.add(v)
    return out


def _actor_models(world, keys, vfs) -> set:
    """Modele NPC w wybranych komórkach (etap 2): szkielety, głowy, włosy, części ciała ras (BODY, typ skóra) – ras
    NPC z komórek i wszystkich ras grywalnych (tworzenie postaci), własne modele NPC. Animacje .kf dochodzą jako pliki sąsiednie (xname.kf)."""
    npcs = world.records.get("NPC_", {})
    bodies = world.records.get("BODY", {})
    out, races = set(), set()

    def add(model):
        mk = vfs.resolve_mesh(model) if model else None
        if mk:
            out.add(mk)
    for k in keys:
        for mr in world.cells[k].refs.values():
            n = npcs.get(mr.ref.base.lower())
            if n is None:
                continue
            races.add((n.get("race") or "").lower())
            for part in (n.get("head"), n.get("hair")):
                bp = bodies.get((part or "").lower())
                if bp:
                    add(bp.get("model"))
            add(n.get("model"))
            # ekwipunek (etap 2c/3): części ciała ubrań i zbroi (obie płcie) + model przedmiotu (tarcza bez części,
            # pochodnia); listy poziomowane – wszystkie możliwe wyniki
            for iid in _expand_leveled(world, [(e.get("item") or "").lower() for e in n.get("inventory", [])]):
                for kind in ("ARMO", "CLOT", "LIGH"):
                    it = world.records.get(kind, {}).get(iid)
                    if it is None:
                        continue
                    add(it.get("model"))
                    for ref in it.get("parts", []):
                        for g in ("male", "female"):
                            bp = bodies.get((ref.get(g) or "").lower())
                            if bp:
                                add(bp.get("model"))
    if races:
        # tworzenie postaci (okno rasy, postać gracza po wyborze): części ciała wszystkich grywalnych ras
        for rid, r in world.records.get("RACE", {}).items():
            if r.get("playable"):
                races.add(rid.lower())
        for m in list(ACTOR_SKELETONS.values()) + list(FIRST_PERSON_MODELS):
            if vfs.exists(m):
                out.add(m)
    # wilkołak (BecomeWerewolf – gracz i NPC): skóry 3. i 1. osoby; głowa i włosy z części WerewolfHead/Hair
    for m in WEREWOLF_MODELS:
        if vfs.exists(m):
            out.add(m)
    for bid in ("werewolfhead", "werewolfhair"):
        bp = bodies.get(bid)
        if bp:
            add(bp.get("model"))
        for bp in bodies.values():
            if bp.get("mesh_type", 0) == 0 and (bp.get("race") or "").lower() in races:
                add(bp.get("model"))
    return out


def _flora_models(cfg, vfs, opts) -> set:
    """Modele roślinności do konwersji (statyki wtyczek groundcover, modele Remirosa z meshes/grass)."""
    from . import flora
    s = _flora_settings(opts).normalized()
    plugin, procedural, _d = s.modes()
    if not plugin and not procedural:
        return set()
    out = set()
    if procedural:
        out |= flora.remiros_models(vfs)
    if plugin and cfg.groundcover:
        gc = flora.GroundcoverIndex.load(cfg.groundcover)
        for m in gc.statics.values():
            k = vfs.resolve_mesh(m) if m else None
            if k:
                out.add(k)
    return out


def _flora(world, vfs, cfg, out, opts, keys, log) -> dict:
    from . import flora
    from .world import model_glb_rel
    emit("stage", stage="flora")
    try:
        r = flora.export(world, vfs, cfg, out, _flora_settings(opts), keys, model_glb_rel, log,
                         base_out=opts.base_out, tick=lambda: _check_cancel("flora"))
    except Cancelled:
        raise
    except Exception as e:  # noqa: BLE001 – błąd roślinności nie może przerwać konwersji
        log(f"Roślinność: błąd {type(e).__name__}: {e}")
        emit("warning", message=f"Roślinność: {type(e).__name__}: {e}")
        return {"error": str(e)}
    if r.get("cells") is not None:
        log(f"Roślinność ({r['mode']}): {r['instances']} roślin w {r['cells']} komórkach, {r['seconds']} s")
    return r


def _localization(cfg, vfs, out, log) -> dict:
    from . import localization
    emit("stage", stage="localization")
    try:
        return localization.export(vfs, [os.path.basename(c) for c in cfg.content], out, log,
                                   warn=lambda m: (log("Lokalizacja: " + m), emit("warning", message="Lokalizacja: " + m)))
    except ImportError as e:
        log(f"Lokalizacja pominięta: {e} (sudo apt install python3-yaml)")
        return {"error": str(e)}


def _assets_only(cfg, opts, vfs, cache, state, stats, run_id, T0, log) -> dict:
    """Świat bez zmian: tylko przyrostowe sprawdzenie modeli i tekstur (np. zmieniony luźny plik NIF)."""
    out = opts.out
    needed = set(state.get("needed_models", []))
    VFX_MODELS.clear()
    VFX_MODELS.update(state.get("vfx_models", []))
    todo, skipped, from_base = _plan(cache, "model", needed, vfs, MODEL_CONVERTER, opts)
    _run_jobs(convert_model_job, todo, cfg, opts, "models", log, cache, "model", MODEL_CONVERTER, vfs, stats,
              _Base.tex)
    stats.setdefault("models", {}).update(skipped_unchanged=skipped, from_base=from_base, needed=len(needed))
    tex = set(state.get("land_textures", []))
    for k in needed:
        tex.update(_deps(cache, k))
    if opts.all_textures:
        tex |= {k for k in vfs.list("textures/") if k.endswith((".dds", ".tga", ".bmp"))}
    tex |= ui_textures(vfs)
    stats["vfs_images"] = write_image_index(vfs, out)
    tex = dedupe_textures(tex)
    ttodo, tskip, tbase = _plan(cache, "texture", tex, vfs, TEXTURE_CONVERTER, opts)
    _run_jobs(convert_texture_job, ttodo, cfg, opts, "textures", log, cache, "texture", TEXTURE_CONVERTER, vfs, stats)
    stats.setdefault("textures", {}).update(skipped_unchanged=tskip, from_base=tbase)
    stats["localization"] = _localization(cfg, vfs, out, log)
    from . import video                     # filmy: także gdy świat bez zmian (np. ffmpeg doinstalowany później)
    stats["videos"] = video.convert_all(vfs, out, log, emit, base_out=opts.base_out if _Base.out else None)
    if opts.bake_godot:
        bake(opts, stats, log)
    stats["total_seconds"] = round(time.perf_counter() - T0, 3)
    stats["main_peak_rss_mb"] = round(_rss_mb(), 1)
    write_json(out / "reports" / "conversion_last_incremental.json", {"stats": stats})
    cache.run_finish(run_id, stats)
    cache.close()
    log(f"Gotowe w {stats['total_seconds']} s (świat bez zmian).")
    emit("done", seconds=stats["total_seconds"], errors=0, unchanged=True)
    return stats


# Wersja formatu/algorytmu wypiekania. Zmiana ⇒ jednorazowe ponowne wypieczenie wszystkich modeli.
# 2: wypiekanie zawsze ze świeżego GLB (wcześniej naprawione tekstury nie trafiały do starych scen).
# 3: kolizja modeli ze znacznikiem NC/NCC na osobnych warstwach (sceny sprzed tej obsługi zatrzymywały aktorów na trawie).
BAKE_VERSION = 3


def _glb_textures(glb: Path) -> list:
    """Pliki tekstur, do których odwołuje się GLB (images[].uri) – tylko nagłówek i blok JSON."""
    import struct
    from urllib.parse import unquote
    try:
        with open(glb, "rb") as fh:
            head = fh.read(20)
            ln, = struct.unpack_from("<I", head, 12)
            j = json.loads(fh.read(ln).decode("utf-8"))
    except Exception:  # noqa: BLE001
        return []
    return [(glb.parent / unquote(im["uri"])).resolve() for im in j.get("images", [])
            if im.get("uri") and not im["uri"].startswith("data:")]


def bake(opts: Options, stats: dict, log) -> None:
    """Wypiekanie GLB, dla których brak aktualnej sceny .scn (przyrostowo)."""
    import subprocess
    out = opts.out
    todo = []
    stamp = out / "baked" / ".bake_version"
    # wersja + katalog: sceny .scn odwołują się do tekstur pełną ścieżką – po przeniesieniu katalogu od nowa
    want = f"{BAKE_VERSION}|{os.path.abspath(out)}"
    stale_all = not stamp.exists() or stamp.read_text().strip() != want
    for glb in sorted((out / "meshes").rglob("*.glb")):
        rel = glb.relative_to(out).as_posix()
        scn = out / "baked" / (rel[:-4] + ".scn")
        if stale_all or not scn.exists():
            todo.append(rel)
            continue
        t_scn = scn.stat().st_mtime
        # scena nieaktualna, gdy nowszy jest model albo którakolwiek jego tekstura (np. po naprawie PNG)
        if t_scn < glb.stat().st_mtime or any(t.exists() and t_scn < t.stat().st_mtime for t in _glb_textures(glb)):
            todo.append(rel)
    stats["bake"] = {"todo": len(todo)}
    if not todo:
        log(f"Wypiekanie: {stats['bake']} (wszystko aktualne)")
        return
    emit("stage", stage="bake", total=len(todo))
    lst = out / ".mwconv" / "bake_list.txt"
    lst.write_text("\n".join(todo))
    project = opts.bake_project or str(Path(__file__).resolve().parents[2] / "godot")
    t = time.perf_counter()
    r = subprocess.run([opts.bake_godot, "--headless", "--path", project, "-s", "res://tools/bake_models.gd", "--",
                        f"--data={out}", f"--list={lst}", f"--compress={opts.bake_compress}"],
                       capture_output=True, text=True)
    line = next((x for x in r.stdout.splitlines() if x.startswith("BAKE ")), "")
    stats["bake"].update(json.loads(line[5:]) if line else {"error": r.stderr[-500:]})
    stats["bake"]["seconds"] = round(time.perf_counter() - t, 2)
    if r.returncode == 0:
        stamp.parent.mkdir(parents=True, exist_ok=True)
        stamp.write_text(want)
    log(f"Wypiekanie: {stats['bake']}")


class ConversionLocked(Exception):
    pass


def _pid_alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        pass
    # PID z blokady może należeć do innego procesu (nowa przestrzeń PID, restart): na Linuksie sprawdź, czy to
    # nadal konwerter – inaczej martwa blokada blokowałaby kolejne uruchomienia
    cmd = Path(f"/proc/{pid}/cmdline")
    if cmd.exists():
        try:
            return b"mwconv" in cmd.read_bytes()
        except OSError:
            return True
    return True


def _guard_gitignore(out: Path) -> None:
    """Wynik konwersji zawiera zasoby gry: plik .gitignore z „*” sprawia, że git nigdy go nie doda,
    nawet gdy katalog wyjściowy przez pomyłkę leży w repozytorium."""
    g = out / ".gitignore"
    if not g.exists():
        try:
            g.write_text("# Przekonwertowane zasoby gry – nie publikować, nie dodawać do repozytorium.\n*\n")
        except OSError:
            pass


def acquire_lock(out: Path) -> Path:
    """Blokada katalogu wyników: tylko jedna konwersja naraz; martwa blokada (proces nie żyje) jest przejmowana."""
    lock = out / ".mwconv" / "convert.lock"
    lock.parent.mkdir(parents=True, exist_ok=True)
    if lock.exists():
        try:
            info = json.loads(lock.read_text())
            if _pid_alive(int(info.get("pid", -1))) and int(info["pid"]) != os.getpid():
                raise ConversionLocked(f"konwersja już trwa (PID {info['pid']})")
        except (ValueError, KeyError, json.JSONDecodeError):
            pass
    tmp = lock.with_suffix(".tmp")
    tmp.write_text(json.dumps({"pid": os.getpid(), "started": time.time()}))
    os.replace(tmp, lock)
    return lock


def run(cfg: InstallConfig, opts: Options, log: Callable[[str], None] = print) -> dict:
    """Konwersja z blokadą katalogu, obsługą anulowania (SIGTERM/SIGINT) i opcjonalną bazą współdzieloną.
    Anulowanie: zakończone zasoby zostają w cache (zapisy atomowe), stan eksportu świata nie jest zapisywany,
    więc kolejne uruchomienie wznawia pracę od miejsca przerwania."""
    import signal
    global CANCEL
    CANCEL = False
    opts.out.mkdir(parents=True, exist_ok=True)
    _guard_gitignore(opts.out)
    lock = acquire_lock(opts.out)
    old = {s_: signal.signal(s_, _on_signal) for s_ in (signal.SIGTERM, signal.SIGINT)}
    _Base.cache, _Base.out, _Base.tex = None, None, frozenset()
    try:
        OVERLAY_STALE.clear()
        if opts.base_out and Path(opts.base_out).resolve() != Path(opts.out).resolve():
            bc = Path(opts.base_out) / ".mwconv" / "cache.sqlite"
            if bc.exists():
                _Base.cache, _Base.out = Cache(bc, readonly=True), Path(opts.base_out)
        return _run(cfg, opts, log)
    except Cancelled as e:
        log(f"Przerwano (etap {e}). Ukończone zasoby zachowane – uruchom ponownie, aby wznowić.")
        emit("cancelled", stage=str(e))
        return {"cancelled": True, "stage": str(e)}
    finally:
        from . import world as worldmod
        worldmod.OVERLAY = None
        for s_, h in old.items():
            signal.signal(s_, h)
        if _Base.cache is not None:
            _Base.cache.close()
        try:
            lock.unlink()
        except FileNotFoundError:
            pass


def _with_bundled_grass(cfg: InstallConfig, opts: Options, log) -> InstallConfig:
    """Trawa Remirosa dołączona do OpenMWGodot (licencja moda pozwala: GPL v2 / zasoby z podaniem autora) jako
    katalog danych o NAJNIŻSZYM priorytecie – zainstalowany mod Remirosa lub retekstury go nadpisują."""
    from . import flora
    if not _flora_settings(opts).normalized().modes()[1] or not flora.BUNDLED_GRASS.is_dir():
        return cfg
    b = str(flora.BUNDLED_GRASS)
    if b in cfg.data_dirs:
        return cfg
    log(f"Roślinność: modele i tekstury Remiros' Groundcover dołączone do programu ({b})")
    return dataclasses.replace(cfg, data_dirs=[b, *cfg.data_dirs])


def _run(cfg: InstallConfig, opts: Options, log: Callable[[str], None] = print) -> dict:
    probs = content_problems(cfg.content)      # przed czymkolwiek: zestaw, którego OpenMW nie wczyta
    if probs:
        raise ContentError("; ".join(probs))
    cfg = _with_bundled_grass(cfg, opts, log)
    out = opts.out
    out.mkdir(parents=True, exist_ok=True)
    cache = Cache(out / ".mwconv" / "cache.sqlite")
    if cache.recovered_from:
        log(f"Uszkodzona baza cache odłożona jako {cache.recovered_from} – zasoby zostaną zweryfikowane")
        emit("warning", message="cache odtworzony po uszkodzeniu")
        (out / ".mwconv" / "export_state.json").unlink(missing_ok=True)  # pełna weryfikacja i eksport
    run_id = cache.run_start({"cfg": cfg.to_dict(), "cells": opts.cells, "grids": opts.grids,
                              "all_cells": opts.all_cells, "all_models": opts.all_models})
    stats: dict = {"version": __version__, "started": time.strftime("%Y-%m-%d %H:%M:%S")}
    T0 = time.perf_counter()

    # 1. VFS
    emit("stage", stage="vfs")
    t = time.perf_counter()
    vfs = Vfs.from_install(cfg.data_dirs, cfg.archives)
    stats["vfs"] = {"files": len(vfs.files), "nif": len(vfs.list("meshes/", ".nif")),
                    "textures": len(vfs.list("textures/")), "archives": len(cfg.archives),
                    "seconds": round(time.perf_counter() - t, 3)}
    log(f"VFS: {stats['vfs']['files']} plików ({stats['vfs']['nif']} NIF) z {len(cfg.data_dirs)} katalogów i "
        f"{len(cfg.archives)} archiwów")
    if _Base.cache is not None:
        _Base.tex = frozenset(k for k in vfs.list("textures/")
                              if _in_base(_Base.cache, _Base.out, "texture", k, vfs, TEXTURE_CONVERTER))

    # 2. świat – pominięcie, gdy ESM/ESP (SHA-256), wybór komórek, VFS i wersja są te same co ostatnio
    t = time.perf_counter()
    # tłumaczenia (localization/) mają własny odcisk – ich zmiana nie wymusza ponownego eksportu świata
    vfs_sig = hashlib.sha256("\n".join(f"{k}|{f.source}|{f.size}|{f.mtime:.3f}" for k, f in sorted(vfs.files.items())
                                       if not k.startswith("localization/"))
                             .encode()).hexdigest()
    from .mwscript import COMPILER_VERSION
    from . import fallbacks as fallbacks_mod
    export_key = {"v": __version__, "world": WORLD_EXPORT_VERSION, "mwscript": COMPILER_VERSION, "base": str(opts.base_out or ""), "content": content_fingerprint(cfg.content),
                  "flora": opts.flora, "groundcover": content_fingerprint(cfg.groundcover), "cells": sorted(opts.cells),
                  "grids": sorted(map(list, opts.grids)), "all_cells": opts.all_cells, "all_models": opts.all_models,
                  "vfs": vfs_sig,
                  # zmiana Morrowind.ini / fallbacków openmw.cfg (np. [Movies]) wymusza eksport world/fallbacks.json
                  "fallbacks": hashlib.sha256(json.dumps(fallbacks_mod.find_values(cfg), sort_keys=True)
                                              .encode()).hexdigest(),
                  # etap 11: świat profilu jest nakładką na świat bazy – nowy eksport bazy wymusza nowy eksport profilu
                  "base_world": _base_world_key()}
    state_file = out / ".mwconv" / "export_state.json"
    state = json.loads(state_file.read_text()) if state_file.exists() else {}
    if state.get("key") == export_key and (out / "world" / "manifest.json").exists():
        stats["world_load"] = {"skipped": True, "reason": "bez zmian (ESM/ESP, wybór, VFS)",
                               "seconds": round(time.perf_counter() - t, 3)}
        stats["world_export"] = {"skipped": True}
        stats["lua_scripts"] = _write_lua_config(cfg, out / "world")      # nie zależy od danych świata
        log("Świat bez zmian – pomijam wczytanie ESM/ESP i eksport")
        return _assets_only(cfg, opts, vfs, cache, state, stats, run_id, T0, log)
    emit("stage", stage="world")
    world = load_world(cfg.content, log)
    if world.unknown_records:                  # ESMStore::load: „Unknown record” – OpenMW nie wczyta takiego pliku
        raise ContentError("; ".join(f"{f}: nieznane rekordy {', '.join(sorted(t))}"
                                     for f, t in world.unknown_records.items()))
    stats["world_load"] = {"content": [f.name for f in world.content],
                           "records": sum(world.record_counts.values()),
                           "cells": len(world.cells), "lands": len(world.lands), "objects": len(world.objects),
                           "seconds": round(time.perf_counter() - t, 3), "rss_mb": round(_rss_mb(), 1)}

    # 3. wybór komórek
    keys = select_cells(world, opts.cells, opts.grids, opts.all_cells)
    stats["cells_selected"] = keys
    needed_models: set[str] = set()
    missing_models: set[str] = set()
    for k in keys:
        for mr in world.cells[k].refs.values():
            o = world.objects.get(mr.ref.base.lower())
            if o and o.get("model"):
                mk = vfs.resolve_mesh(o["model"])
                if mk:
                    needed_models.add(mk)
                else:
                    missing_models.add(o["model"])
    magic_vfx = _magic_vfx(world)
    unplaced = set(world.objects) if opts.all_cells else set()   # obiekty poza komórkami (ekwipunki, skrypty, mody Lua)
    spawn_creatures = unplaced | _leveled_creatures(world, keys) | _summon_creatures(world) | _script_placed(world) | _lua_builtin_levelled(world) | magic_vfx
    VFX_MODELS.clear()
    for vid in magic_vfx:
        o = world.objects.get(vid)
        mk = vfs.resolve_mesh(o["model"]) if o and o.get("model") else None
        if mk:
            VFX_MODELS.add(mk)
    # krew trafień (combat/local.lua spawnBloodEffect: GMST Blood_Model_0..2, tekstura cząsteczek Blood_Texture_N)
    for mk in _blood_models(world, vfs, fallbacks_mod.find_values(cfg)):
        VFX_MODELS.add(mk)
        needed_models.add(mk)
    for cid in sorted(spawn_creatures):
        o = world.objects.get(cid)
        mk = vfs.resolve_mesh(o["model"]) if o and o.get("model") else None
        if mk:
            needed_models.add(mk)
    if opts.all_models:
        needed_models |= set(vfs.list("meshes/", ".nif")) | set(vfs.list("meshes/", ".kf"))
    flora_models = _flora_models(cfg, vfs, opts)
    needed_models |= flora_models
    needed_models |= _actor_models(world, keys, vfs)
    for mk in list(needed_models):
        if mk.endswith(".nif"):
            kf = sibling_kf(vfs, mk)
            if kf:
                needed_models.add(kf)
    # etap 11: dodatkowe źródła animacji (animations/<kf>/…) – konwertowane zawsze, gra używa ich wg ustawienia
    additional_anims = {}
    for kf in sorted(k for k in needed_models if k.endswith(".kf")):
        extra = additional_kfs(vfs, kf)
        if extra:
            needed_models.update(extra)
            additional_anims[kf_out_rel(kf)] = [kf_out_rel(e) for e in extra]
    stats["additional_anims"] = {"sources": len(additional_anims), "files": sum(map(len, additional_anims.values()))}

    # 4. modele
    todo, skipped, from_base = _plan(cache, "model", needed_models, vfs, MODEL_CONVERTER, opts)
    log(f"Modele: {len(needed_models)} potrzebnych, {len(todo)} do konwersji, {skipped} bez zmian, {from_base} z bazy")
    model_results = _run_jobs(convert_model_job, todo, cfg, opts, "models", log, cache, "model", MODEL_CONVERTER,
                              vfs, stats, _Base.tex)
    stats.setdefault("models", {}).update(skipped_unchanged=skipped, from_base=from_base, needed=len(needed_models))

    # 5. tekstury: zależności wszystkich potrzebnych modeli + teren
    tex_needed: set[str] = set()
    for k in needed_models:
        if k.endswith(".nif"):
            tex_needed.update(_deps(cache, k))
    land_tex_keys: dict[str, Optional[str]] = {}

    def land_tex(name: str) -> Optional[str]:
        if name not in land_tex_keys:
            land_tex_keys[name] = vfs.resolve_texture(name)
            if land_tex_keys[name]:
                tex_needed.add(land_tex_keys[name])
        k = land_tex_keys[name]
        return texture_out_rel(k) if k else None

    terrain_cells = []
    for k in keys:
        c = world.cells[k].cell
        if not c.interior and tuple(c.grid) in world.lands:
            terrain_cells.append(tuple(c.grid))
    terrain_json = {}
    for g in terrain_cells:
        ld, ltex, src = world.lands[g]
        terrain_json[g] = terrain_to_json(g, ld, ltex, src, land_tex)

    if opts.all_textures:
        tex_needed |= {k for k in vfs.list("textures/") if k.endswith((".dds", ".tga", ".bmp"))}
    tex_needed |= ui_textures(vfs)
    stats["vfs_images"] = write_image_index(vfs, opts.out)
    tex_needed |= _magic_particle_textures(world, vfs)
    tex_needed |= _blood_textures(world, vfs, fallbacks_mod.find_values(cfg))
    tex_needed = dedupe_textures(tex_needed)
    ttodo, tskip, tbase = _plan(cache, "texture", tex_needed, vfs, TEXTURE_CONVERTER, opts)
    log(f"Tekstury: {len(tex_needed)} potrzebnych, {len(ttodo)} do konwersji, {tskip} bez zmian, {tbase} z bazy")
    if OVERLAY_STALE:
        log(f"Nakładka profilu: usunięte wyniki zasłaniające bazę lub po usuniętych modach: {dict(OVERLAY_STALE)}")
        stats["overlay_stale_removed"] = dict(OVERLAY_STALE)
    _run_jobs(convert_texture_job, ttodo, cfg, opts, "textures", log, cache, "texture", TEXTURE_CONVERTER, vfs, stats)
    stats.setdefault("textures", {}).update(skipped_unchanged=tskip, from_base=tbase)

    # 6. świat → JSON
    t = time.perf_counter()
    wdir = out / "world"
    # od tej chwili świat na dysku nie odpowiada poprzedniemu stanowi: po przerwaniu powrót do dawnego zestawu modów
    # nie może uznać go za aktualny
    state_file.unlink(missing_ok=True)
    from . import world as worldmod
    base_world = (_Base.out / "world") if _Base.out is not None else None
    worldmod.OVERLAY = None
    if base_world is not None and (base_world / "index.json").is_file():
        # etap 11: świat profilu z modami tylko z plikami różnymi od świata bazy (gra czyta resztę z bazy)
        worldmod.OVERLAY = worldmod.WorldOverlay(wdir, base_world)
    index = []
    for k in keys:
        _check_cancel("world")
        mc = world.cells[k]
        j = cell_to_json(mc, world)
        rel = cell_file_rel(k)
        write_json(wdir / rel, j)
        index.append({"key": k, "name": mc.cell.name, "file": rel, "refs": len(j["refs"]),
                      "interior": mc.cell.interior, "grid": j["grid"], "sources": mc.sources})
    for g, tj in terrain_json.items():
        write_json(wdir / f"terrain/{g[0]}_{g[1]}.json", tj, compact=True)
    from . import distant
    stats["distant_land"] = distant.export(terrain_json, wdir, write_json)   # daleki teren (roadmapa 2.5)
    used_bases = {mr.ref.base.lower() for k in keys for mr in world.cells[k].refs.values()} | spawn_creatures
    objs = {}
    for bid in sorted(used_bases):
        o = world.objects.get(bid)
        if o is None:
            continue
        o = dict(o)
        if o.get("model"):
            mk = vfs.resolve_mesh(o["model"])
            c = cache.get("model", mk) if mk else None
            o["glb_ok"] = bool(c and c["status"] == "ok")
            kf = sibling_kf(vfs, mk) if mk else None
            if kf:
                o["anim"] = kf_out_rel(kf)
        objs[bid] = o
    write_json(wdir / "objects.json", objs)
    from . import records as recdec
    from .world import model_glb_rel
    for bp in world.records.get("BODY", {}).values():   # ścieżka modelu po konwersji (etap 2: składanie NPC)
        mk = vfs.resolve_mesh(bp["model"]) if bp.get("model") else None
        if mk:
            bp["glb"] = model_glb_rel(mk)
    actor = {"skeletons": {k: model_glb_rel(m) for k, m in ACTOR_SKELETONS.items() if vfs.exists(m)},
             "anims": {k: kf_out_rel(m) for k, m in ACTOR_ANIMS.items() if vfs.exists(m)}}
    extra_index = {"actor": actor}
    if additional_anims:
        extra_index["additional_anims"] = additional_anims
    stats["records"] = recdec.export(world.records, wdir, write_json, extra_index=extra_index)
    from . import dialogue as dialmod
    dres = world.dialogue.finish()
    stats["refindex"] = _ref_index(world, wdir, write_json, dres["dialogues"].values())
    stats["dialogue"] = dialmod.export(dres, wdir, write_json)
    stats["dialogue"].update(orphan_infos=world.dialogue.orphan_infos, result_compile_errors=world.dialogue.compile_errors)
    from . import worldmap, fallbacks
    stats["world_map"] = worldmap.export(world, wdir, write_json)
    stats["fallbacks"] = fallbacks.export(cfg, wdir, write_json)
    from . import animblend
    stats["anim_blend"] = animblend.export(cfg, wdir, write_json)   # etap 11B: animation-config.yaml z modów
    stats["lua_scripts"] = _write_lua_config(cfg, wdir)
    # wszystkie regiony (core.regions.records – Store<ESM::Region>), nie tylko używane przez eksportowane komórki
    write_json(wdir / "regions.json", {r: world.regions[r] for r in sorted(world.regions)})
    # wszystkie komórki zewnętrzne z danych (także niewyeksportowane) – WorldModel::getOrCreateExterior: komórka spoza
    # danych jest tworzona w grze (onNewExterior w cellhandlers.lua)
    exteriors = sorted([int(v) for v in k[4:].split(",")] for k in world.cells if k.startswith("ext:"))
    write_json(wdir / "index.json", {"format": "mwgodot-world", "version": 1, "cells": index, "exteriors": exteriors})
    manifest = {
        "format": "mwgodot-world", "version": 1, "converter": __version__,
        "content": [{"name": f.name, "sha256": f.sha256, "masters": [m for m, _ in f.header.masters],
                     "records": f.num_records, "author": f.header.author} for f in world.content],
        "data_dirs": cfg.data_dirs, "archives": [os.path.basename(a) for a in cfg.archives],
        "warnings": world.warnings,
        "validation": world.validation,             # etap 11: poprawki rekordów jak ESMStore::validate
        "units_per_meter": 69.99125109,
        "axis_mapping": "godot(x,y,z) = (mw_x, mw_z, -mw_y) / units_per_meter",
    }
    write_json(wdir / "manifest.json", manifest)
    stats["sounds"] = _sounds(world, vfs, out, log)
    from . import video
    stats["videos"] = video.convert_all(vfs, out, log, emit, base_out=opts.base_out if _Base.out else None)
    stats["localization"] = _localization(cfg, vfs, out, log)
    stats["flora"] = _flora(world, vfs, cfg, out, opts, keys, log)
    if worldmod.OVERLAY is not None:
        ov = worldmod.OVERLAY.finish()
        worldmod.OVERLAY = None
        if ov["units"].get("flora") == "base" or (not (wdir / "flora").exists() and (base_world / "flora").exists()):
            fs = out / ".mwconv" / "flora_state.json"
            try:
                st = json.loads(fs.read_text())
                st["same_as_base"] = True
                fs.write_text(json.dumps(st))
            except (OSError, ValueError):
                pass
        stats["world_overlay"] = ov
        log(f"Świat profilu jako nakładka: {ov['written']} plików różnych od bazy, {ov['same_as_base']} z bazy, "
            f"usunięte pozostałości: {ov['stale_removed']}, katalogi: {ov['units']}")
    stats["world_export"] = {"cells": len(keys), "terrain": len(terrain_json), "objects": len(objs),
                             "refs": sum(i["refs"] for i in index), "seconds": round(time.perf_counter() - t, 3),
                             "missing_models": sorted(missing_models)}

    state_file.parent.mkdir(parents=True, exist_ok=True)
    tmp_state = state_file.with_suffix(".tmp")
    tmp_state.write_text(json.dumps({"key": export_key, "needed_models": sorted(needed_models), "vfx_models": sorted(VFX_MODELS), "complete": True,
                                     "base_out": str(opts.base_out) if _Base.out else None,
                                     "land_textures": sorted(k for k in land_tex_keys.values() if k)}))
    os.replace(tmp_state, state_file)

    # 7. raport
    errors = [{"key": r["key"], "error": r["error"]} for r in model_results if r["status"] != "ok"]
    diag = {}
    for k in sorted(needed_models):
        c = cache.get("model", k)
        if c and c["report"]:
            rep = c["report"]
            if rep.get("lossy") or rep.get("unsupported") or rep.get("missing_textures"):
                diag[k] = {x: rep.get(x) for x in ("lossy", "unsupported", "missing_textures", "skipped_shapes")}
    if opts.bake_godot:
        bake(opts, stats, log)
    stats["total_seconds"] = round(time.perf_counter() - T0, 3)
    stats["main_peak_rss_mb"] = round(_rss_mb(), 1)
    stats["children_peak_rss_mb"] = round(resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss / 1024.0, 1)
    write_json(out / "reports" / "conversion.json", {"stats": stats, "model_errors": errors, "diagnostics": diag})
    cache.run_finish(run_id, stats)
    cache.close()
    log(f"Gotowe w {stats['total_seconds']} s. Raport: {out / 'reports' / 'conversion.json'}")
    emit("done", seconds=stats["total_seconds"], errors=len(errors), cells=len(keys))
    return stats
