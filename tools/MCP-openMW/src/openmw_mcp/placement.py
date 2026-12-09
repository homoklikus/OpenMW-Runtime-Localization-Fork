"""Walidacja pozycji testowych (etap 10): czy postać i kamera diagnostyczna nie zaczynają testu w geometrii.

Model kolizji jak OpenMW 0.51:
* obiekty świata z kolizją aktora: STAT, ACTI, DOOR, CONT i LIGH bez flagi Carry (mwclass/*::insertObjectPhysics);
  trójkąty z `nif.collision_geometry` (BulletNifLoader: RootCollisionNode albo cała geometria, AvoidNode pominięty,
  NC/NCC – bez kolizji aktora);
* aktor: prostopadłościan wyrównany do osi (domyślny `actor collision shape type`) z węzła „Bounding Box” modelu
  szkieletu (NPC i gracz: meshes/base_anim.nif) – środek `mMeshTranslation`, półwymiary `mHalfExtents`;
* ustawienie na ziemi (`teleport(..., {onGround = true})`, World::adjustPosition): z = max(z, teren) + 20, potem
  opuszczenie bryły aktora w dół do pierwszego kontaktu (PhysicsSystem::traceDown, zasięg 8192 j.);
* kamera: mały sześcian wokół punktu nie może przecinać trójkątów kolizji ani terenu, a punkt nie może leżeć wewnątrz
  zamkniętej bryły (parzystość przecięć promieni w 6 kierunkach).

Wynik to lista powodów odrzucenia – pozycja niepoprawna NIE jest poprawiana automatycznie (`suggest` tylko proponuje
najbliższe wolne miejsce dla testów, których przedmiotem nie jest dokładna pozycja aktora).
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from typing import Optional

import numpy as np

from . import nif, objects
from .util import vfs_key

COLLIDE_TYPES = {"STAT", "ACTI", "DOOR", "CONT", "LIGH"}
LIGHT_CARRY = 0x2
ADJUST_LIFT = 20.0                               # World::adjustPosition: „place slightly above terrain”
TRACE_HEIGHT = 8192.0                            # ESM::getCellSize – zasięg traceDown
WATER_LEVEL_EXTERIOR = 0.0
EPS = 0.5                                        # tolerancja styku (bryła stojąca na podłodze dotyka jej)
# Gdy model szkieletu jest niedostępny (np. testy bez danych) – półwymiary z base_anim.nif Morrowinda
DEFAULT_ACTOR_BOX = ((0.0, 0.0, 64.0), (29.0, 29.0, 64.0))


HIDDEN_MARKERS = {"prisonmarker", "divinemarker", "templemarker", "northmarker"}   # isHiddenMarker: bez modelu


@dataclass
class Collider:
    label: str
    triangles: np.ndarray                        # (T, 3, 3) w świecie
    lo: np.ndarray
    hi: np.ndarray
    script: str = ""                             # obiekt ze skryptem – może być wyłączony (Disable) w trakcie gry


@dataclass
class World:
    """Kolizja okolicy punktu: obiekty + teren (zewnątrz) + poziom wody."""
    colliders: list
    height_at: Optional[object] = None           # f(x, y) -> wysokość terenu albo None (wnętrze)
    water: Optional[float] = WATER_LEVEL_EXTERIOR
    interior: str = ""
    errors: list = field(default_factory=list)


_GEOM_CACHE: dict = {}


def model_collision(vfs, model_key: str) -> Optional[nif.CollisionGeometry]:
    if model_key not in _GEOM_CACHE:
        try:
            _GEOM_CACHE[model_key] = nif.collision_geometry(nif.parse(vfs.read(model_key), model_key))
        except (FileNotFoundError, nif.NifError):
            _GEOM_CACHE[model_key] = None
    return _GEOM_CACHE[model_key]


def actor_box(vfs, model: str = "meshes/base_anim.nif", scale: float = 1.0) -> tuple:
    """(środek, półwymiary) bryły aktora: „Bounding Box” modelu × skala referencji (Actor::updateScale)."""
    g = model_collision(vfs, vfs_key(model)) if vfs is not None else None
    if g is None or g.box_extents is None:
        c, e = DEFAULT_ACTOR_BOX
    else:
        c, e = g.box_center, g.box_extents
    return tuple(float(v) * scale for v in c), tuple(float(v) * scale for v in e)


def colliders_for(scene, refs: list) -> tuple[list, list]:
    out, errors = [], []
    w = scene.world
    for ref in refs:
        base = w.base(ref.id)
        if base is None:
            continue
        t, modl, _ = base
        if t not in COLLIDE_TYPES or not modl or ref.id.lower() in HIDDEN_MARKERS:
            continue
        if t == "LIGH" and w.light_flags.get(ref.id.lower(), 0) & LIGHT_CARRY:
            continue
        key = objects.model_key(modl)
        g = model_collision(scene.vfs, key)
        if g is None:
            errors.append(f"{ref.id}: brak/uszkodzony model {key}")
            continue
        if not len(g.triangles):
            continue
        m = objects.world_matrix(ref)
        tri = g.triangles @ m[:3, :3].T + m[:3, 3]
        pts = tri.reshape(-1, 3)
        out.append(Collider(f"{ref.id} [{t}] {key}", tri, pts.min(axis=0), pts.max(axis=0),
                            w.scripts.get(ref.id.lower(), "")))
    return out, errors


def world_at(scene, x: float, y: float, interior: str = "", radius: int = 1) -> World:
    if interior:
        refs = scene.world.interior_refs(interior)
        if not refs and interior.lower() not in scene.world.interiors:
            return World([], None, None, interior, [f"nieznana komórka wewnętrzna: {interior}"])
        cols, errs = colliders_for(scene, refs)
        return World(cols, None, None, interior, errs)
    cx, cy = objects.cell_of(x, y)
    refs = [r for c in objects.cells_around(cx, cy, radius) for r in scene.world.refs(*c)]
    cols, errs = colliders_for(scene, refs)
    return World(cols, scene.land.height_at, WATER_LEVEL_EXTERIOR, "", errs)


# --- geometria ----------------------------------------------------------------------------------------------

def tri_box_overlap(tris: np.ndarray, center: np.ndarray, half: np.ndarray) -> np.ndarray:
    """Test SAT (Akenine-Möller) trójkąt–prostopadłościan wyrównany do osi, wektorowo. tris (T, 3, 3)."""
    if len(tris) == 0:
        return np.zeros(0, dtype=bool)
    v = tris - center
    e = np.stack([v[:, 1] - v[:, 0], v[:, 2] - v[:, 1], v[:, 0] - v[:, 2]], axis=1)       # (T, 3, 3)
    ok = np.ones(len(tris), dtype=bool)
    # osie prostopadłościanu
    for a in range(3):
        mn, mx = v[:, :, a].min(axis=1), v[:, :, a].max(axis=1)
        ok &= ~((mn > half[a]) | (mx < -half[a]))
    # normalna trójkąta
    n = np.cross(e[:, 0], e[:, 1])
    d = -(n * v[:, 0]).sum(axis=1)
    r = (np.abs(n) * half).sum(axis=1)
    ok &= np.abs(d) <= r
    # 9 osi z iloczynów krawędzi
    axes = np.eye(3)
    for i in range(3):
        for j in range(3):
            ax = np.cross(axes[j][None, :], e[:, i])                                     # (T, 3)
            p = np.einsum("tk,tvk->tv", ax, v)
            rad = (np.abs(ax) * half).sum(axis=1)
            sep = (p.min(axis=1) > rad) | (p.max(axis=1) < -rad)
            sep &= (np.abs(ax).sum(axis=1) > 1e-9)
            ok &= ~sep
    return ok


def _near(colliders: list, lo: np.ndarray, hi: np.ndarray) -> list:
    return [c for c in colliders if (c.lo <= hi).all() and (c.hi >= lo).all()]


def box_hits(world: World, lo: np.ndarray, hi: np.ndarray) -> list[str]:
    """Obiekty, których trójkąty przecinają prostopadłościan (lo, hi)."""
    center, half = (lo + hi) / 2, (hi - lo) / 2
    out = []
    for c in _near(world.colliders, lo, hi):
        sel = c.triangles
        tlo, thi = sel.min(axis=1), sel.max(axis=1)
        mask = (tlo <= hi).all(axis=1) & (thi >= lo).all(axis=1)
        if mask.any() and tri_box_overlap(sel[mask], center, half).any():
            out.append(c.label)
    return out


def terrain_max(world: World, lo: np.ndarray, hi: np.ndarray, step: float = 16.0) -> Optional[float]:
    """Najwyższy punkt terenu w rzucie prostopadłościanu (siatka co `step` + rogi; teren MW: 128 j. między węzłami)."""
    if world.height_at is None:
        return None
    xs = np.unique(np.concatenate([np.arange(lo[0], hi[0], step), [hi[0]]]))
    ys = np.unique(np.concatenate([np.arange(lo[1], hi[1], step), [hi[1]]]))
    best = None
    for x in xs:
        for y in ys:
            h = world.height_at(float(x), float(y))
            if h is not None and (best is None or h > best):
                best = h
    return best


def _clip_rect(poly: np.ndarray, x0, x1, y0, y1) -> np.ndarray:
    """Sutherland–Hodgman: wielokąt (N, 3) przycięty do prostokąta w XY."""
    def clip(pts, axis, val, keep_greater):
        out = []
        n = len(pts)
        for i in range(n):
            a, b = pts[i], pts[(i + 1) % n]
            ina = a[axis] >= val if keep_greater else a[axis] <= val
            inb = b[axis] >= val if keep_greater else b[axis] <= val
            if ina:
                out.append(a)
            if ina != inb:
                t = (val - a[axis]) / (b[axis] - a[axis])
                out.append(a + t * (b - a))
        return out
    pts = list(poly)
    for axis, val, g in ((0, x0, True), (0, x1, False), (1, y0, True), (1, y1, False)):
        if not pts:
            break
        pts = clip(pts, axis, val, g)
    return np.array(pts) if pts else np.zeros((0, 3))


def trace_down(world: World, x: float, y: float, z0: float, box: tuple) -> tuple[float, str]:
    """PhysicsSystem::traceDown: prostopadłościan aktora opuszczany z z0 do pierwszego kontaktu. Zwraca z stóp
    i to, na czym stanął ("teren", etykieta obiektu albo "brak podłoża")."""
    (cx, cy, cz), (hx, hy, hz) = box
    x0, x1, y0, y1 = x + cx - hx, x + cx + hx, y + cy - hy, y + cy + hy
    bottom0 = z0 + cz - hz
    best, what = bottom0 - TRACE_HEIGHT, "brak podłoża"
    tm = terrain_max(world, np.array([x0, y0, 0.0]), np.array([x1, y1, 0.0]))
    if tm is not None and tm <= bottom0 + EPS and tm > best:
        best, what = tm, "teren"
    lo = np.array([x0, y0, bottom0 - TRACE_HEIGHT])
    hi = np.array([x1, y1, bottom0 + EPS])
    for c in _near(world.colliders, lo, hi):
        t = c.triangles
        tlo, thi = t.min(axis=1), t.max(axis=1)
        mask = (tlo[:, 0] <= x1) & (thi[:, 0] >= x0) & (tlo[:, 1] <= y1) & (thi[:, 1] >= y0) & \
               (tlo[:, 2] <= bottom0 + EPS) & (thi[:, 2] > best)
        for tri in t[mask]:
            cl = _clip_rect(tri, x0, x1, y0, y1)
            if not len(cl):
                continue
            top, low = float(cl[:, 2].max()), float(cl[:, 2].min())
            if top > bottom0 + EPS:
                # powierzchnia przecina spód bryły już w punkcie startowym (schody, rampa) – kontakt od razu
                if low <= bottom0 + EPS and bottom0 > best:
                    best, what = bottom0, c.label
                continue
            if top > best:
                best, what = top, c.label
    if what == "brak podłoża":
        return z0 - TRACE_HEIGHT, what
    return best - (cz - hz), what


def actor_bounds(x, y, z, box, shrink: float = EPS) -> tuple[np.ndarray, np.ndarray]:
    (cx, cy, cz), (hx, hy, hz) = box
    c = np.array([x + cx, y + cy, z + cz])
    h = np.array([hx, hy, hz]) - shrink
    return c - h, c + h


def check_actor(world: World, pos: list, box: tuple, on_ground: bool = True) -> dict:
    """Ocena pozycji aktora. on_ground=True – jak teleport z onGround (World::adjustPosition), False – dokładnie
    w podanym punkcie (np. pozycja aktora z danych)."""
    x, y, z = (float(v) for v in pos)
    reasons, info = [], {}
    if world.errors:
        info["model_errors"] = world.errors[:5]
    if world.interior and not world.colliders and world.errors:
        return {"ok": False, "reasons": world.errors, "pos": [x, y, z]}
    terrain = world.height_at(x, y) if world.height_at else None
    info["terrain"] = None if terrain is None else round(float(terrain), 1)
    start = z
    if on_ground:
        start = max(z, terrain if terrain is not None else -math.inf) + ADJUST_LIFT
        lo, hi = actor_bounds(x, y, start, box)
        hits0 = box_hits(world, lo, hi)
        if hits0:
            # tylko informacja: traceDown (zamiatanie bryły w dół) startuje mimo przecięcia, liczy się wynik
            info["start_overlap"] = hits0[:4]
        feet, ground = trace_down(world, x, y, start, box)
        feet = min(start, feet)
    else:
        feet, ground = z, "—"
    info["start_z"] = round(start, 1)
    info["feet_z"] = round(feet, 1)
    info["ground"] = ground
    if on_ground and ground == "brak podłoża":
        reasons.append("brak podłoża pod postacią w zasięgu 8192 j.")
    lo, hi = actor_bounds(x, y, feet, box)
    hits = box_hits(world, lo, hi)
    scripted = {c.label: c.script for c in world.colliders if c.script}
    hard = [h for h in hits if h not in scripted]
    soft = [h for h in hits if h in scripted]
    if hard:
        reasons.append(f"bryła postaci po ustawieniu (stopy z={feet:.1f}) w geometrii: {', '.join(hard[:4])}")
    if soft:
        # obiekt ze skryptem (np. etapy budowy Raven Rock) – przy starcie gry może być wyłączony; bez stanu z silnika
        # pozycja jest niepewna, więc odrzucana (nie trafia do katalogu)
        reasons.append("niepewne – bryła postaci przecina obiekt sterowany skryptem (stan włączenia zależy od gry): "
                       + ", ".join(f"{h} ({scripted[h]})" for h in soft[:4]))
    if terrain is not None:
        tm = terrain_max(world, lo, hi)
        if tm is not None and tm > lo[2] + 2 * EPS:
            reasons.append(f"bryła postaci pod terenem (teren do {tm:.1f}, spód bryły {lo[2]:.1f})")
    if world.water is not None and feet < world.water:
        info["water_depth"] = round(world.water - feet, 1)
    (cx, cy, cz), (hx, hy, hz) = box
    head = feet + cz + hz
    # prześwit: wolna przestrzeń nad głową do 32 j. (zwykłe chodzenie i skok)
    clo, chi = np.array([x + cx - hx + EPS, y + cy - hy + EPS, head]), np.array([x + cx + hx - EPS, y + cy + hy - EPS, head + 32.0])
    above = box_hits(world, clo, chi)
    info["clearance_ok"] = not above
    if above:
        info["clearance_blocked_by"] = above[:3]
    return {"ok": not reasons, "reasons": reasons, "pos": [x, y, z],
            "final": [round(x, 1), round(y, 1), round(feet, 1)], **info}


def _ray_tris(origin: np.ndarray, d: np.ndarray, tris: np.ndarray, max_t: float) -> np.ndarray:
    v0, v1, v2 = tris[:, 0], tris[:, 1], tris[:, 2]
    e1, e2 = v1 - v0, v2 - v0
    p = np.cross(d, e2)
    det = (e1 * p).sum(axis=1)
    ok = np.abs(det) > 1e-9
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    s = origin - v0
    u = (s * p).sum(axis=1) * inv
    q = np.cross(s, e1)
    vv = (q * d).sum(axis=1) * inv
    t = (q * e2).sum(axis=1) * inv
    return ok & (u >= 0) & (vv >= 0) & (u + vv <= 1) & (t > 1e-6) & (t < max_t)


def check_camera(world: World, pos: list, radius: float = 8.0) -> dict:
    """Kamera diagnostyczna: sześcian ±radius nie przecina kolizji ani terenu; punkt nie wewnątrz zamkniętej bryły."""
    p = np.array([float(v) for v in pos])
    reasons = []
    lo, hi = p - radius, p + radius
    hits = box_hits(world, lo, hi)
    if hits:
        reasons.append(f"kamera w geometrii: {', '.join(hits[:4])}")
    if world.height_at is not None:
        h = world.height_at(float(p[0]), float(p[1]))
        if h is not None and p[2] - radius < h:
            reasons.append(f"kamera pod terenem lub w nim (teren {h:.1f}, kamera {p[2]:.1f})")
    inside = []
    for c in _near(world.colliders, p - 4096, p + 4096):
        if not ((c.lo <= p).all() and (c.hi >= p).all()):
            continue
        odd = 0
        # kierunki lekko odchylone od osi – promień przez krawędź dwóch trójkątów liczyłby przecięcie podwójnie
        for d in np.vstack([np.eye(3), -np.eye(3)]) + np.array([0.0123, 0.0071, 0.0037]):
            odd += int(_ray_tris(p, d, c.triangles, 1e6).sum() % 2 == 1)
        if odd >= 5:                              # zamknięta bryła: nieparzysta liczba przecięć prawie we wszystkich
            inside.append(c.label)
    if inside:
        reasons.append(f"kamera wewnątrz bryły: {', '.join(inside[:3])}")
    return {"ok": not reasons, "reasons": reasons, "pos": [round(float(v), 1) for v in p]}


def suggest(world: World, pos: list, box: tuple, max_radius: float = 400.0, step: float = 32.0,
            max_drop: float = 64.0) -> Optional[dict]:
    """Najbliższy (w XY) poprawny punkt na pierścieniach co `step` – dla testów, których przedmiotem nie jest
    dokładna pozycja aktora. Wymaga, by stopy nie wylądowały dalej niż max_drop od pierwotnego wyniku ustawienia."""
    x, y, z = (float(v) for v in pos)
    base = check_actor(world, pos, box)
    if base["ok"]:
        return base
    ref_feet = base.get("feet_z", z)
    r = step
    while r <= max_radius:
        n = max(8, int(2 * math.pi * r / step))
        cands = []
        for k in range(n):
            a = 2 * math.pi * k / n
            res = check_actor(world, [x + r * math.sin(a), y + r * math.cos(a), z], box)
            if res["ok"] and abs(res["feet_z"] - ref_feet) <= max_drop and res.get("clearance_ok", True):
                cands.append(res)
        if cands:
            best = min(cands, key=lambda c: abs(c["feet_z"] - ref_feet))
            best["moved_by"] = round(r, 1)
            return best
        r += step
    return None


# --- uruchomienie bez serwera MCP (te same dane co profil) -----------------------------------------------------

def scene_from_data(data_dir: str, content: list[str], archives: Optional[list[str]] = None):
    """Scena z katalogu Data Files: pliki zawartości w kolejności ładowania, archiwa BSA (domyślnie te o nazwach
    zawartości .esm, jak fallback-archive Morrowinda) – potem katalog (luźne pliki wygrywają)."""
    from pathlib import Path
    from . import bsa, land, profiles, scene as scene_mod
    root = Path(data_dir)
    files = [root / c for c in content]
    archives = archives if archives is not None else [Path(c).stem + ".bsa" for c in content
                                                      if (root / (Path(c).stem + ".bsa")).is_file()]
    eff = {"fallback_archives": [{"file": str(root / a)} for a in archives],
           "data_dirs": [{"exists": True, "host_path": str(root)}]}
    return scene_mod.Scene(land.LandIndex.load(files), objects.WorldObjects.load(files),
                           bsa.VfsReader(profiles.vfs_index(eff)))


def check_point(scene, pos: list, interior: str = "", camera: Optional[list] = None, on_ground: bool = True,
                model: str = "meshes/base_anim.nif", scale: float = 1.0, propose: bool = False) -> dict:
    world = world_at(scene, float(pos[0]), float(pos[1]), interior)
    box = actor_box(scene.vfs, model, scale)
    res = {"interior": interior, "actor_box": {"center": box[0], "half_extents": box[1]},
           "colliders": len(world.colliders), "actor": check_actor(world, pos, box, on_ground)}
    if camera is not None:
        cw = world if interior else world_at(scene, float(camera[0]), float(camera[1]))
        res["camera"] = check_camera(cw, camera)
    if propose and not res["actor"]["ok"]:
        res["suggestion"] = suggest(world, pos, box)
    res["ok"] = res["actor"]["ok"] and res.get("camera", {"ok": True})["ok"]
    return res



# --- bramka przed uruchomieniem porównań ------------------------------------------------------------------------

def scene_for_profile(env, profile: str):
    """Scena profilu (te same pliki zawartości i VFS co silnik) – jak server._scene, bez pamięci podręcznej."""
    from pathlib import Path
    from . import bsa, land, profiles, scene as scene_mod
    eff = profiles.effective(env, profile)
    files = [Path(c["file"]) for c in eff["content"] if c["file"]]
    return scene_mod.Scene(land.LandIndex.load(files), objects.WorldObjects.load(files),
                           bsa.VfsReader(profiles.vfs_index(eff)))


def _model_of(scene, record_id: str) -> tuple[str, float]:
    base = scene.world.base(record_id) if record_id else None
    if base is None or base[0] == "NPC_" or not base[1]:
        return "meshes/base_anim.nif", 1.0
    return objects.model_key(base[1]), 1.0


def request_points(kind: str, req: dict, scene=None) -> tuple[list, list]:
    """Punkty żądania porównania do sprawdzenia: [{id, pos, interior, on_ground, model}] oraz lista błędów
    konstrukcji (np. pozycje wyliczane dopiero w silniku)."""
    interior = req.get("cell") or ""
    pts, errors = [], []

    def add(pid, pos, model="meshes/base_anim.nif", on_ground=True, kind_="actor"):
        if pos is not None:
            pts.append({"id": pid, "pos": [float(v) for v in pos], "interior": interior, "on_ground": on_ground,
                        "model": model, "kind": kind_})

    if kind in ("ai", "knock", "ranged", "swim", "fp"):
        add("gracz", req.get("pos"))
    if kind == "travel":
        add("gracz", req.get("pos"))
        add(f"aktor ({req.get('actor', '')})", req.get("actor_pos"))
        add("cel AiTravel", req.get("dest"))
    if kind == "swim":
        add("gracz – punkt obserwacji", req.get("eye_pos"))
        if pts:
            pts[0]["water_expected"] = True
    if kind == "ranged":
        m = _model_of(scene, req.get("victim", ""))[0] if scene is not None else "meshes/base_anim.nif"
        add(f"ofiara ({req.get('victim', '')})", req.get("victim_pos"), m)
    if kind == "ai" and req.get("crime"):
        c = req["crime"]
        missing = [k for k in ("player_pos", "victim_pos", "guard_pos") if c.get(k) is None]
        if missing:
            errors.append("napaść: pozycje gracza/ofiary/strażnika wyliczane w czasie działania silnika (różne w "
                          "OpenMW i porcie, niesprawdzone) – podaj crime.player_pos, crime.victim_pos, crime.guard_pos")
        else:
            add("napaść: gracz", c["player_pos"])
            add(f"napaść: ofiara ({c.get('victim', '')})", c["victim_pos"])
            add(f"napaść: strażnik ({c.get('guard', '')})", c["guard_pos"])
    return pts, errors


def gate(scene, kind: str, req: dict) -> dict:
    """Ocena wszystkich punktów żądania; ok=False ⇒ test nie może się zacząć (powody w `rejected`)."""
    pts, errors = request_points(kind, req, scene)
    results, rejected = [], list(errors)
    for p in pts:
        r = check_point(scene, p["pos"], p["interior"], None, p["on_ground"], p["model"])
        r["id"] = p["id"]
        results.append(r)
        if not r["ok"]:
            rejected += [f"{p['id']} {p['pos']}: {x}" for x in r["actor"]["reasons"]]
    return {"ok": not rejected, "kind": kind, "points": results, "rejected": rejected}


def gate_shots(scene, shots: list) -> dict:
    """Ujęcia porównawcze: kamera i postać testowa (stoi poza kadrem) – obie poza geometrią."""
    results, rejected = [], []
    for s in shots:
        d = s if isinstance(s, dict) else s.__dict__
        interior = d.get("interior") or ""
        r = check_point(scene, d["player"], interior, d.get("camera"))
        r["id"] = d["id"]
        results.append(r)
        if not r["ok"]:
            rejected += [f"ujęcie {d['id']}: postać {d['player']}: {x}" for x in r["actor"]["reasons"]]
            rejected += [f"ujęcie {d['id']}: kamera {d.get('camera')}: {x}" for x in r.get("camera", {}).get("reasons", [])]
    return {"ok": not rejected, "points": results, "rejected": rejected}


# --- katalog zweryfikowanych pozycji (cele drzwi – miejsca, w które gra sama stawia postać) ---------------------

def door_targets(scene, interior: str = "", cells: Optional[list] = None) -> list[dict]:
    """Cele drzwi prowadzących do komórki wewnętrznej `interior` albo do komórek zewnętrznych `cells` [(x, y)]."""
    w = scene.world
    want = interior.lower()
    cellset = {tuple(c) for c in (cells or [])}
    out = []
    groups = [(("ext", k), v) for k, v in w.cells.items()] + [(("int", k), v) for k, v in w.interiors.items()]
    for src, refs in groups:
        for ref in refs.values():
            if not ref.dest or (w.base(ref.id) or ("",))[0] != "DOOR":
                continue
            pos, rot, dcell = ref.dest
            if want:
                if dcell.lower() != want:
                    continue
            else:
                if dcell or objects.cell_of(pos[0], pos[1]) not in cellset:
                    continue
            src_name = w.interior_names.get(src[1], src[1]) if src[0] == "int" else f"{src[1][0]},{src[1][1]}"
            out.append({"pos": [round(float(v), 2) for v in pos], "rotz": round(float(rot[2]), 4),
                        "door": ref.id, "from": src_name})
    return out


def build_catalog(scene, locations: list[dict]) -> list[dict]:
    """Dla każdej lokalizacji (`{"name", "interior"}` albo `{"name", "cells": [[x, y], ...]}`) wszystkie cele drzwi
    z wynikiem walidacji bryły postaci (stawianie na ziemi jak teleport z onGround)."""
    out = []
    for loc in locations:
        interior = loc.get("interior", "")
        targets = door_targets(scene, interior, loc.get("cells"))
        for t in targets:
            r = check_point(scene, t["pos"], interior)
            out.append({"location": loc["name"], "interior": interior, **t, "ok": r["ok"],
                        "feet_z": r["actor"].get("feet_z"), "ground": r["actor"].get("ground"),
                        "clearance_ok": r["actor"].get("clearance_ok"), "reasons": r["actor"]["reasons"]})
        if not targets:
            out.append({"location": loc["name"], "interior": interior, "ok": False,
                        "reasons": ["brak drzwi prowadzących do tej lokalizacji"]})
    return out

if __name__ == "__main__":
    import argparse
    import json
    ap = argparse.ArgumentParser(description="Walidacja pozycji testowych (OpenMW 0.51 – kolizja aktora)")
    ap.add_argument("--data", required=True, help="katalog Data Files")
    ap.add_argument("--content", default="Morrowind.esm,Tribunal.esm,Bloodmoon.esm")
    ap.add_argument("--points", default="", help="plik JSON: [{id, pos, interior?, camera?, on_ground?}]")
    ap.add_argument("--catalog", default="", help="plik JSON lokalizacji [{name, interior | cells}] → katalog")
    ap.add_argument("--out", default="")
    ap.add_argument("--propose", action="store_true")
    a = ap.parse_args()
    sc = scene_from_data(a.data, a.content.split(","))
    if a.catalog:
        cat = build_catalog(sc, json.load(open(a.catalog, encoding="utf-8")))
        for c in cat:
            print(("OK   " if c["ok"] else "FAIL ") + f"{c['location']}: {c.get('pos')} z {c.get('from', '')} "
                  f"({c.get('door', '')}) stopy {c.get('feet_z')} {'; '.join(c['reasons'])}")
        if a.out:
            json.dump(cat, open(a.out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        raise SystemExit(0)
    pts = json.load(open(a.points, encoding="utf-8"))
    out = []
    for p in pts:
        r = check_point(sc, p["pos"], p.get("interior", ""), p.get("camera"), p.get("on_ground", True),
                        propose=a.propose or p.get("propose", False))
        out.append({"id": p.get("id", ""), **r})
        print(("OK   " if r["ok"] else "FAIL ") + p.get("id", "") + "  " +
              "; ".join(r["actor"]["reasons"] + r.get("camera", {}).get("reasons", [])) +
              f"  stopy {r['actor'].get('feet_z')} na: {r['actor'].get('ground')}")
    if a.out:
        json.dump(out, open(a.out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
