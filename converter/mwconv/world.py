"""Scalanie ESM/ESP wg kolejności ładowania i eksport do nowoczesnego modelu danych świata.

Model danych (katalog `world/`, format „mwgodot-world” v1, tekstowy JSON – łatwy do diffowania i edycji):

  world/manifest.json              – pliki źródłowe (nazwa, SHA-256, mastery), wersja konwertera, statystyki
  world/objects.json               – rekordy bazowe z modelem: id → {type, model, glb, name, light, source}
  world/cells/ext/<x>_<y>.json     – komórka zewnętrzna: nagłówek + referencje
  world/cells/int/<slug>.json      – komórka wewnętrzna
  world/terrain/<x>_<y>.json       – teren (wysokości/normalne/kolory base64, mapa tekstur 16×16)
  world/index.json                 – lista komórek (klucz, nazwa, plik, liczba referencji, źródła)

Stabilny identyfikator referencji: "<plik-źródłowy>#<refnum>" (małe litery), gdzie plik źródłowy to
plik, który referencję utworzył (FRMR z indeksem mastera rozwiązanym wg nagłówka pluginu). Dzięki temu
nadpisania pluginów i zmiany z Construction Set 2.0 trafiają w te same referencje po ponownym imporcie.
"""

from __future__ import annotations

import base64
import json
import re
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Iterable, Optional

import numpy as np

from . import coords
from . import records as recdec
from .esm.reader import (MODEL_TYPES, Cell, CellRef, EsmFile, Land, parse_cell, parse_land, parse_object, parse_region,
                         open_esm_stream, read_esm)
from .vfs import norm

# typy rekordów TES3 znane OpenMW 0.51 (ESMStore: sklepy + INFO, MGEF, SKIL, FILT, DBGP, LUAL)
KNOWN_RECORDS = {"TES3", "GMST", "GLOB", "CLAS", "FACT", "RACE", "SOUN", "SKIL", "MGEF", "SCPT", "REGN", "BSGN", "LTEX",
                 "STAT", "DOOR", "MISC", "WEAP", "CONT", "SPEL", "CREA", "BODY", "LIGH", "ENCH", "NPC_", "ARMO", "CLOT",
                 "REPA", "ACTI", "APPA", "LOCK", "PROB", "INGR", "BOOK", "ALCH", "LEVI", "LEVC", "CELL", "LAND", "PGRD",
                 "SNDG", "DIAL", "INFO", "SSCR", "FILT", "DBGP", "LUAL"}

FORMAT = "mwgodot-world"
FORMAT_VERSION = 1


def slug(s: str) -> str:
    s = s.lower()
    s = re.sub(r"[^a-z0-9]+", "_", s).strip("_")
    return s or "cell"


def model_glb_rel(model: str) -> str:
    n = norm(model)
    if not n.startswith("meshes/"):
        n = "meshes/" + n
    return n.rsplit(".", 1)[0] + ".glb"


@dataclass(slots=True)
class MergedRef:
    sid: str
    ref: CellRef
    source: str            # plik, który dostarczył obowiązującą wersję
    origin: str            # plik, który referencję utworzył
    history: list = field(default_factory=list)


@dataclass
class MergedCell:
    key: str
    cell: Cell
    refs: dict = field(default_factory=dict)   # sid → MergedRef
    sources: list = field(default_factory=list)


@dataclass
class World:
    content: list[EsmFile]
    objects: dict = field(default_factory=dict)       # id_lower → dict
    cells: dict = field(default_factory=dict)         # key → MergedCell
    lands: dict = field(default_factory=dict)         # (x, y) → (Land, ltex_map, source)
    record_counts: dict = field(default_factory=dict)
    warnings: list = field(default_factory=list)
    regions: dict = field(default_factory=dict)       # id_lower → dict
    ltex_by_file: dict = field(default_factory=dict)  # nazwa pliku → {INTV: tekstura}
    masters_by_file: dict = field(default_factory=dict)
    pathgrids: dict = field(default_factory=dict)     # (x, y) → (punkty [(x, y, z) świat], krawędzie [(i, j)])
    pathgrid_cells: dict = field(default_factory=dict)  # klucz komórki (także wnętrza) → (punkty świat, krawędzie) – etap 8
    records: dict = field(default_factory=dict)       # typ → {id_lower: rekord} (etap 1: postacie, przedmioty, GMST…)
    missing_masters: list = field(default_factory=list)  # etap 11: [{"plugin", "master", "problem": brak|później}]
    unknown_records: dict = field(default_factory=dict)  # etap 11: plik → {typ: liczba} (OpenMW: wyjątek)
    validation: list = field(default_factory=list)       # etap 11: poprawki ESMStore::validate
    dialogue: object = None                           # etap 6: DialogueStore (DIAL + INFO w kolejności ładowania)

    def ltex_resolver(self, fname: str) -> dict:
        """Mapa INTV → tekstura widziana przez plik: własne LTEX, potem LTEX masterów (późniejszy wygrywa).

        Edytor gry zwykle zapisuje używane LTEX w pluginie; jeśli nie, korzystamy z masterów."""
        merged: dict = {}
        for m in self.masters_by_file.get(fname, []):
            merged.update(self.ltex_by_file.get(m.lower(), {}))
        merged.update(self.ltex_by_file.get(fname.lower(), {}))
        return merged


def content_fingerprint(paths: Iterable) -> list:
    import hashlib
    fp = []
    for p in paths:
        p = Path(p)
        h = hashlib.sha256()
        with open(p, "rb") as fh:
            for chunk in iter(lambda: fh.read(1 << 20), b""):
                h.update(chunk)
        fp.append([p.name, p.stat().st_size, h.hexdigest()])
    return fp


class ContentError(Exception):
    """Zestaw plików zawartości, którego OpenMW 0.51 nie wczyta (EsmLoader / ESMStore::load rzucają wyjątek)."""


def content_problems(paths: Iterable) -> list[str]:
    """Sprawdzenie nagłówków przed wczytaniem: każdy master musi być wczytany wcześniej (EsmLoader::load –
    „asks for parent file … not available or has been loaded in the wrong order”)."""
    from .esm.header import read_header
    paths = [Path(p) for p in paths]
    names = [p.name.lower() for p in paths]
    out = []
    for i, p in enumerate(paths):
        try:
            h = read_header(p)
        except Exception as e:  # noqa: BLE001
            out.append(f"{p.name}: nieprawidłowy nagłówek ({e})")
            continue
        for m, _size in h.masters:
            if m.lower() in names[:i]:
                continue
            if m.lower() in names[i + 1:]:
                out.append(f"{p.name}: master {m} jest wczytywany później – zmień kolejność ładowania")
            else:
                out.append(f"{p.name}: brak mastera {m}")
    return out


def load_world(paths: Iterable, log: Callable[[str], None] = lambda s: None) -> World:
    paths = list(paths)
    world = World([])
    from .dialogue import DialogueStore
    world.dialogue = DialogueStore()
    from .refids import RefIdPool
    pool = RefIdPool()
    world.dialogue.refids = pool
    names_lower = [Path(p).name.lower() for p in paths]
    for fi, path in enumerate(paths):
        f, records = open_esm_stream(path)  # rekordy strumieniowo – bez listy wszystkich rekordów
        world.content.append(f)
        # LTEX są lokalne dla pliku: VTEX odwołuje się do LTEX tego samego pliku (INTV + 1)
        ltex_local: dict[int, str] = {}
        world.ltex_by_file[f.name.lower()] = ltex_local
        world.masters_by_file[f.name] = [m for m, _ in f.header.masters]
        for m, _ in f.header.masters:
            if m.lower() not in names_lower[:fi]:
                # EsmLoader::load: „File X asks for parent file Y, but it is not available or has been loaded in the
                # wrong order” – OpenMW nie uruchamia gry; konwersja też się nie wykonuje
                where = ("później" if m.lower() in names_lower[fi + 1:] else "brak")
                world.missing_masters.append({"plugin": f.name, "master": m, "problem": where})
                world.warnings.append(f"{f.name}: master {m} nie jest załadowany wcześniej ({where})")
        t0 = time.perf_counter()
        # bieżący dialog NIE jest zerowany między plikami: INFO na początku pliku bez DIAL dopisuje się do dialogu
        # z poprzedniego pliku (EsmLoader::mDialogue – wspólny dla wszystkich plików)
        for rec in records:
            if rec.ignored:                    # ESMStore::load: FLAG_Ignored – rekord pomijany
                world.record_counts["ignored"] = world.record_counts.get("ignored", 0) + 1
                continue
            world.record_counts[rec.type] = world.record_counts.get(rec.type, 0) + 1
            pool.see(rec)
            if rec.type not in KNOWN_RECORDS:
                world.unknown_records.setdefault(f.name, {}).setdefault(rec.type, 0)
                world.unknown_records[f.name][rec.type] += 1
            world.dialogue.feed(rec, f.name)
            if rec.type in recdec.DECODERS:
                recdec.merge(world.records, rec, f.name)
            if rec.type in MODEL_TYPES:
                o = parse_object(rec)
                if o is None:
                    continue
                k = o["id"].lower()
                if rec.deleted:
                    world.objects.pop(k, None)
                    continue
                o["source"] = f.name
                if "model" in o:
                    o["glb"] = model_glb_rel(o["model"])
                prev = world.objects.get(k)
                if prev is not None:
                    o["overridden"] = prev.get("overridden", []) + [prev["source"]]
                world.objects[k] = o
            elif rec.type == "LTEX":
                import struct
                iv = rec.get("INTV")
                tex = rec.zstr("DATA")
                if iv is not None and tex:
                    ltex_local[struct.unpack_from("<I", iv, 0)[0]] = tex
            elif rec.type == "CELL":
                _merge_cell(world, parse_cell(rec), f, names_lower)
            elif rec.type == "REGN":
                rg = parse_region(rec)
                if rg:
                    if rec.deleted:
                        world.regions.pop(rg["id"].lower(), None)
                    else:
                        rg["source"] = f.name
                        world.regions[rg["id"].lower()] = rg
            elif rec.type == "PGRD":
                pg = parse_pathgrid(rec)
                if pg is not None:
                    grid, pts, edges = pg
                    if rec.deleted:
                        world.pathgrids.pop(grid, None)
                    else:
                        world.pathgrids[grid] = (pts, edges)
                pk = parse_pathgrid(rec, interiors=True)
                if pk is not None:
                    if rec.deleted:
                        world.pathgrid_cells.pop(pk[0], None)
                    else:
                        world.pathgrid_cells[pk[0]] = (pk[1], pk[2], pk[3])
            elif rec.type == "LAND":
                ld = parse_land(rec)
                if ld.deleted:
                    world.lands.pop(ld.grid, None)
                else:
                    world.lands[ld.grid] = (ld, None, f.name)  # mapa LTEX rozwiązywana po wczytaniu wszystkiego
        log(f"{f.name}: {f.num_records} rekordów w {time.perf_counter() - t0:.2f} s")
    for g, (ld, _none, src) in list(world.lands.items()):
        world.lands[g] = (ld, world.ltex_resolver(src), src)
    resolve_pathgrid_keys(world)
    validate(world)
    pool.apply(world.records)
    return world


def validate(world: World) -> None:
    """ESMStore::validate + countAllCellRefsAndMarkKeys (OpenMW 0.51) po wczytaniu wszystkich plików:
    NPC z nieistniejącą frakcją (frakcja i ranga wyzerowane), klasą lub rasą (pierwsza wczytana klasa/rasa) albo
    skryptem (bez skryptu); stworzenia z nieistniejącym skryptem; czary i zaklęcia – efekty bez rekordu MGEF
    usuwane, argument atrybutu/umiejętności tylko dla efektów, które go przyjmują; przedmioty MISC wskazane jako
    klucz w referencji (KNAM) dostają flagę klucza. Zmiany zapisywane w world.validation."""
    r = world.records
    log = world.validation
    classes, races = r.get("CLAS", {}), r.get("RACE", {})
    factions, scripts = r.get("FACT", {}), r.get("SCPT", {})
    default_cls = next(iter(classes.values()))["id"] if classes else ""    # getDefaultClass: pierwsza wczytana
    default_race = next(iter(races.values()))["id"] if races else ""
    for k, n in r.get("NPC_", {}).items():
        fac = n.get("faction", "")
        if fac and fac.lower() not in factions:
            n.pop("faction", None)
            n["rank"] = 0
            log.append({"record": "NPC_", "id": n["id"], "fix": "faction", "value": fac})
        if n.get("class", "").lower() not in classes and default_cls:
            log.append({"record": "NPC_", "id": n["id"], "fix": "class", "value": n.get("class", ""), "now": default_cls})
            n["class"] = default_cls
        if n.get("race", "").lower() not in races and default_race:
            log.append({"record": "NPC_", "id": n["id"], "fix": "race", "value": n.get("race", ""), "now": default_race})
            n["race"] = default_race
        sc = n.get("script", "")
        if sc and sc.lower() not in scripts:
            n.pop("script", None)
            log.append({"record": "NPC_", "id": n["id"], "fix": "script", "value": sc})
    for k, c in r.get("CREA", {}).items():               # removeMissingScripts(Creature)
        sc = c.get("script", "")
        if sc and sc.lower() not in scripts:
            c.pop("script", None)
            log.append({"record": "CREA", "id": c["id"], "fix": "script", "value": sc})
    mgef = r.get("MGEF", {})
    # bez żadnego rekordu MGEF (tylko syntetyczne dane testowe; gra zawsze ma MGEF z Morrowind.esm) – bez walidacji
    # efektów, inaczej każdy czar straciłby efekty
    for typ in (("SPEL", "ENCH") if mgef else ()):        # getSpellsToReplace
        for k, sp in r.get(typ, {}).items():
            effs = sp.get("effects")
            if not effs:
                continue
            kept = []
            for e in effs:
                m = mgef.get(str(e.get("effect")))
                if m is None:
                    log.append({"record": typ, "id": sp["id"], "fix": "effect", "value": e.get("effect")})
                    continue
                if not m.get("target_attribute") and int(e.get("attribute", -1)) >= 0:
                    e["attribute"] = -1
                    log.append({"record": typ, "id": sp["id"], "fix": "attribute", "value": e.get("effect")})
                if not m.get("target_skill") and int(e.get("skill", -1)) >= 0:
                    e["skill"] = -1
                    log.append({"record": typ, "id": sp["id"], "fix": "skill", "value": e.get("effect")})
                kept.append(e)
            sp["effects"] = kept
    keys = set()                                         # countAllCellRefsAndMarkKeys: Miscellaneous::Key
    for mc in world.cells.values():
        for mr in mc.refs.values():
            kk = (mr.ref.extra or {}).get("key")
            if kk:
                keys.add(str(kk).lower())
    for kk in keys:
        it = r.get("MISC", {}).get(kk)
        if it is not None and not it.get("key"):
            it["key"] = True
            it["key_ref"] = True                         # znacznik z referencji – skrypty LOAD widzą flagę z pliku
            log.append({"record": "MISC", "id": it["id"], "fix": "key"})


def resolve_pathgrid_keys(world) -> None:
    """Jak Store<ESM::Pathgrid>: siatka (0,0) należy do wnętrza, gdy istnieje wnętrze o tej nazwie; inaczej do
    komórki zewnętrznej o współrzędnych z DATA."""
    out = {}
    for (gx, gy, name), v in world.pathgrid_cells.items():
        ik = f"int:{name}"
        key = ik if gx == 0 and gy == 0 and ik in world.cells else f"ext:{gx},{gy}"
        out[key] = v
    world.pathgrid_cells = out


def parse_pathgrid(rec, interiors: bool = False):
    """PGRD komórki zewnętrznej → ((x, y), punkty w układzie świata MW, krawędzie). Wnętrza pomijamy
    (używane do wykluczeń roślinności); z interiors=True wnętrze → (nazwa komórki, punkty, krawędzie) – etap 8 (AI). Format: DATA x,y,granularity,count; PGRP 16 B/punkt
    (x, y, z int32 względem początku komórki, auto u8, liczba połączeń u8); PGRC – indeksy u32 kolejno."""
    import struct
    data = rec.get("DATA")
    if data is None or len(data) < 12:
        return None
    gx, gy, _gran, _count = struct.unpack_from("<iiHH", data, 0)
    name = rec.zstr("NAME") or ""
    interior = gx == 0 and gy == 0 and bool(name)   # może być wnętrzem (komórka nazwana, siatka 0,0)
    if interior and not interiors:
        return None
    pts_raw = rec.get("PGRP") or b""
    n = len(pts_raw) // 16
    pts, conns, autos = [], [], []
    ox, oy = gx * 8192, gy * 8192
    for i in range(n):
        x, y, z, auto, c = struct.unpack_from("<iiiBB", pts_raw, i * 16)
        pts.append((ox + x, oy + y, z))
        conns.append(c)
        autos.append(auto)
    pgrc = rec.get("PGRC") or b""
    idx = list(struct.unpack_from(f"<{len(pgrc) // 4}I", pgrc, 0)) if pgrc else []
    edges, k = [], 0
    for i, c in enumerate(conns):
        for j in idx[k:k + c]:
            if j < n:
                edges.append((i, j))
        k += c
    if interiors:                              # klucz rozstrzygany po wczytaniu (resolve_pathgrid_keys)
        return (gx, gy, name.lower()), pts, edges, autos
    return (gx, gy), pts, edges


def _merge_cell(world: World, c: Cell, f: EsmFile, names_lower: list[str]):
    key = c.key
    mc = world.cells.get(key)
    if c.deleted:
        world.cells.pop(key, None)
        return
    if mc is None:
        mc = MergedCell(key, c)
        world.cells[key] = mc
    else:
        # nagłówek komórki: późniejszy plik wygrywa (nazwa, region, oświetlenie, woda)
        if c.name:
            mc.cell.name = c.name
        if c.region:
            mc.cell.region = c.region
        if c.ambient:
            mc.cell.ambient = c.ambient
        if c.water is not None:
            mc.cell.water = c.water
        mc.cell.flags = c.flags
    if f.name not in mc.sources:
        mc.sources.append(f.name)
    masters = [m for m, _ in f.header.masters]
    for r in c.refs:
        if r.mast_index == 0:
            origin = f.name
        elif r.mast_index - 1 < len(masters):
            origin = masters[r.mast_index - 1]
        else:
            world.warnings.append(f"{f.name}: referencja z nieznanym indeksem mastera {r.mast_index}")
            origin = f"?{r.mast_index}"
        sid = f"{origin.lower()}#{r.refnum}"
        target = mc
        if r.moved_to is not None and r.moved_to[0] == "ext":
            tkey = f"ext:{r.moved_to[1]},{r.moved_to[2]}"
            # usuń z bieżącej komórki i przenieś do docelowej
            mc.refs.pop(sid, None)
            target = world.cells.get(tkey)
            if target is None:
                target = MergedCell(tkey, Cell("", 0, (r.moved_to[1], r.moved_to[2]), False))
                world.cells[tkey] = target
            if f.name not in target.sources:
                target.sources.append(f.name)
        if r.deleted:
            for cc in (target, mc):
                cc.refs.pop(sid, None)
            continue
        prev = target.refs.get(sid)
        mr = MergedRef(sid, r, f.name, origin)
        if prev is not None:
            mr.history = prev.history + [prev.source]
        target.refs[sid] = mr


# ------------------------------------------------------------------------------------------------
# eksport
# ------------------------------------------------------------------------------------------------

def cell_file_rel(key: str) -> str:
    kind, rest = key.split(":", 1)
    if kind == "ext":
        x, y = rest.split(",")
        return f"cells/ext/{int(x)}_{int(y)}.json"
    return f"cells/int/{slug(rest)}.json"


def select_cells(world: World, names: list[str] = (), grids: list[tuple] = (), all_cells: bool = False) -> list[str]:
    if all_cells:
        return sorted(world.cells)
    out = []
    lname = [n.lower() for n in names]
    for k, mc in world.cells.items():
        nm = (mc.cell.name or "").lower()
        if lname and any(nm == n or nm.startswith(n + ",") for n in lname):
            out.append(k)
        elif not mc.cell.interior and tuple(mc.cell.grid) in set(map(tuple, grids)):
            out.append(k)
    return sorted(set(out))


def ref_to_json(mr: MergedRef, world: World) -> dict:
    r = mr.ref
    base = world.objects.get(r.base.lower())
    t = coords.ref_transform_to_godot(r.pos, r.rot, r.scale)
    j = {
        "sid": mr.sid,
        "base": r.base,
        "mw": {"pos": [round(float(v), 4) for v in r.pos], "rot": [round(float(v), 6) for v in r.rot],
               "scale": round(float(r.scale), 6)},
        "godot": {"origin": [round(v, 6) for v in t["origin"]], "quat": [round(v, 8) for v in t["quat"]],
                  "scale": round(float(r.scale), 6)},
        "source": mr.source,
    }
    if mr.origin.lower() != mr.source.lower():
        j["origin"] = mr.origin
    if mr.history:
        j["overridden"] = mr.history
    if r.extra:
        ex = dict(r.extra)
        if "door_dest" in ex:
            d = ex["door_dest"]
            tt = coords.ref_transform_to_godot(d["pos"], d["rot"], 1.0)
            ex["door_dest"] = {**d, "godot": {"origin": tt["origin"], "quat": tt["quat"]}}
        j["extra"] = ex
    if base is None:
        j["missing_base"] = True
    return j


def cell_to_json(mc: MergedCell, world: World) -> dict:
    c = mc.cell
    j = {
        "format": FORMAT, "version": FORMAT_VERSION,
        "key": mc.key, "name": c.name, "interior": c.interior,
        "grid": list(c.grid) if not c.interior else None,
        "region": c.region, "flags": c.flags, "sources": mc.sources,
        "refs": [ref_to_json(mr, world) for mr in sorted(mc.refs.values(), key=lambda m: m.sid)],
    }
    pg = world.pathgrid_cells.get(mc.key)
    if pg and len(pg[0]) > 0:                  # siatka ścieżek (PGRD) w układzie świata MW – AI (etap 8)
        j["pathgrid"] = {"points": [list(p) for p in pg[0]], "edges": [list(e) for e in pg[1]]}
        if len(pg) > 2:                        # ESM::Pathgrid::Point::mAutogenerated (core.PathGridPoint)
            j["pathgrid"]["auto"] = list(pg[2])
    if c.ambient:
        a = c.ambient
        rgb = lambda v: [v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF]  # noqa: E731 – kolory TES3: 0x00BBGGRR
        j["ambient"] = {**a, "ambient_rgb": rgb(a["ambient"]), "sunlight_rgb": rgb(a["sunlight"]),
                        "fog_rgb": rgb(a["fog"])}
    if c.interior:
        j["has_water"] = bool(c.flags & 0x02)
        j["behave_like_exterior"] = bool(c.flags & 0x80)
        if c.water is not None:
            j["water_height_m"] = c.water * coords.SCALE
    else:
        j["has_water"] = True
        j["water_height_m"] = -1.0 * coords.SCALE  # poziom morza: −1 j. (MWWorld::Cell – mWaterHeight = −1 na zewnątrz)
    if not c.interior:
        j["origin_godot"] = coords.pos_to_godot((c.grid[0] * coords.CELL_SIZE, c.grid[1] * coords.CELL_SIZE, 0)).tolist()
        j["terrain"] = f"terrain/{c.grid[0]}_{c.grid[1]}.json" if tuple(c.grid) in world.lands else None
    return j


def _b64(a: np.ndarray) -> str:
    return base64.b64encode(np.ascontiguousarray(a).tobytes()).decode("ascii")


def terrain_to_json(grid: tuple, land: Land, ltex: dict, source: str,
                    texture_resolver: Callable[[str], Optional[str]]) -> dict:
    """Teren komórki: 65×65 wierzchołków co 128 jedn., wiersze od południa (y rośnie na północ)."""
    j = {"format": FORMAT, "version": FORMAT_VERSION, "grid": list(grid), "source": source,
         "size": 65, "spacing_m": 128 * coords.SCALE, "cell_size_m": coords.CELL_SIZE * coords.SCALE,
         "layout": "row-major [y][x], y = północ MW = -Z Godota, x = +X",
         "origin_godot": coords.pos_to_godot((grid[0] * coords.CELL_SIZE, grid[1] * coords.CELL_SIZE, 0)).tolist()}
    if land.heights is not None:
        h = (land.heights * coords.SCALE).astype("<f4")
        j["heights_f32_b64"] = _b64(h)
        j["height_min_m"] = float(h.min())
        j["height_max_m"] = float(h.max())
    else:
        j["heights_f32_b64"] = None
    if land.normals is not None:
        n = land.normals.astype(np.float32) / 127.0
        ng = np.stack([n[..., 0], n[..., 2], -n[..., 1]], axis=-1)  # → Godot
        ng = (np.clip(ng, -1, 1) * 127).astype(np.int8)
        j["normals_i8_b64"] = _b64(ng)
    if land.colors is not None:
        j["colors_u8_b64"] = _b64(land.colors.astype(np.uint8))
    if land.textures is not None:
        palette: list[str] = []
        pidx = {}
        grid_idx = np.zeros((16, 16), np.uint8)
        missing = []
        for y in range(16):
            for x in range(16):
                v = int(land.textures[y, x])
                tex = "_land_default.dds" if v == 0 else ltex.get(v - 1)
                if tex is None:
                    missing.append(v)
                    tex = "_land_default.dds"
                png = texture_resolver(tex) or ""
                if png not in pidx:
                    pidx[png] = len(palette)
                    palette.append(png)
                grid_idx[y, x] = pidx[png]
        j["texture_palette"] = palette
        j["texture_grid_u8_b64"] = _b64(grid_idx)
        # core.land.getTextureAt (landbindings.cpp): surowe indeksy VTEX [y][x] i nazwy tekstur LTEX tego pluginu
        j["vtex"] = [int(land.textures[y, x]) for y in range(16) for x in range(16)]
        j["ltex_names"] = {str(v): ltex.get(v - 1) for v in sorted({int(t) for t in j["vtex"]}) if v > 0 and ltex.get(v - 1)}
        if missing:
            j["missing_ltex"] = sorted(set(missing))
    return j


class WorldOverlay:
    """Etap 11: świat profilu z modami jako nakładka na świat konwersji bazowej. Plik identyczny z plikiem bazy
    (ta sama ścieżka względna, te same bajty) nie jest zapisywany w nakładce – gra czyta go z bazy
    (MWWorldDB.world_path: najpierw katalog profilu, potem katalogi bazowe). Katalogi „jednostkowe” (pliki
    zależne od siebie: indeks + dane binarne) zostają w nakładce w całości albo wcale (finish)."""

    UNIT_DIRS = ("flora", "distant", "map")
    ALWAYS = ("index.json", "manifest.json", "objects.json")   # tożsamość świata profilu (status konwersji w launcherze)

    def __init__(self, out_world: Path, base_world: Path):
        self.out = Path(out_world)
        self.base = Path(base_world)
        self.written: set = set()
        self.same = 0

    def _unit(self, rel: str) -> bool:
        return rel.split("/", 1)[0] in self.UNIT_DIRS

    def commit(self, tmp: Path, path: Path) -> None:
        try:
            rel = Path(path).relative_to(self.out).as_posix()
        except ValueError:
            tmp.replace(path)
            return
        if not self._unit(rel) and rel not in self.ALWAYS:
            b = self.base / rel
            if b.is_file() and b.stat().st_size == tmp.stat().st_size and b.read_bytes() == tmp.read_bytes():
                tmp.unlink()
                Path(path).unlink(missing_ok=True)
                self.same += 1
                return
        tmp.replace(path)
        self.written.add(rel)

    @staticmethod
    def _tree(d: Path) -> dict:
        import hashlib
        return {p.relative_to(d).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                for p in sorted(d.rglob("*")) if p.is_file() and not p.name.endswith(".tmp")}

    def unit_same_as_base(self, name: str) -> bool:
        o, b = self.out / name, self.base / name
        return o.is_dir() and b.is_dir() and self._tree(o) == self._tree(b)

    def finish(self, unit_dirs=UNIT_DIRS) -> dict:
        """Usuwa z nakładki pliki niezapisane w tym przebiegu (pozostałości poprzednich zestawów modów) i katalogi
        jednostkowe identyczne z bazą. Zwraca statystykę."""
        import shutil
        removed = 0
        for p in sorted(self.out.rglob("*")):
            if not p.is_file():
                continue
            rel = p.relative_to(self.out).as_posix()
            if self._unit(rel) or rel in self.written:
                continue
            p.unlink()
            removed += 1
        units = {}
        for u in unit_dirs:
            if self.unit_same_as_base(u):
                shutil.rmtree(self.out / u)
                units[u] = "base"
            elif (self.out / u).is_dir():
                units[u] = "overlay"
        return {"written": len(self.written), "same_as_base": self.same, "stale_removed": removed, "units": units}


OVERLAY: Optional[WorldOverlay] = None


def commit_file(tmp: Path, path: Path) -> None:
    """Zapis atomowy pliku świata (tmp → path) z uwzględnieniem nakładki profilu."""
    if OVERLAY is not None:
        OVERLAY.commit(Path(tmp), Path(path))
    else:
        Path(tmp).replace(path)


def write_json(path: Path, obj, compact: bool = False):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    with open(tmp, "w", encoding="utf-8") as fh:
        if compact:
            json.dump(obj, fh, ensure_ascii=False, separators=(",", ":"))
        else:
            json.dump(obj, fh, ensure_ascii=False, indent=1)
    commit_file(tmp, path)
