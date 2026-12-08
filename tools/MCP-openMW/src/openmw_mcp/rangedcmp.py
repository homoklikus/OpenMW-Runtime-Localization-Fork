"""Porównanie walki dystansowej (etap 10 portu): ten sam scenariusz w OpenMW (lua/scripts/rlf_ranged) i w OpenMWGodot
(godot/tools/ranged_compare.gd). Gracz z ustawionymi atrybutami i umiejętnościami strzela do stojącej ofiary (AI
zdjęte, zdrowie odnawiane, powrót na miejsce przed każdym strzałem): łuk, kusza, broń rzucana, pocisk czaru,
strzał w nieświadomą ofiarę (skradanie z umiejętnością 1000). Dla każdego strzału: kontakt pocisku z ofiarą
(wywołanie onHit), wynik rzutu (successful), obrażenia przed pancerzem, siła ataku, wysokość trafienia, utrata
zdrowia, stan broni, amunicja gracza i ofiary, pociski leżące w komórce.

Porównanie oddziela: kolizję (odsetek kontaktów wg wysokości celowania), szansę trafienia (odsetek udanych wobec
wzoru getHitChance – oba silniki mają własny generator, więc porównujemy statystykę z przedziałem ufności, nie
sekwencję), obrażenia (średnia na trafienie wobec wzoru), zużycie broni i amunicji, pociski w ekwipunku ofiary
(fProjectileThrownStoreChance) i zachowanie pocisku po trafieniu/chybieniu.

Uruchomienie bez restartu serwera MCP: `Raporty/mcp/ranged/pending/request.json` (może być `{}`) +
`openmw_record_compare_start` (recordcmp.run_all). Wynik silnika: <run_dir>/ranged_engine.json.
Porównanie: python -m openmw_mcp.rangedcmp compare <ranged_engine.json> <ranged_ours.json> <out.json>
"""
from __future__ import annotations

import json
import math
import re
import shutil
import subprocess
import time
from pathlib import Path

from . import capture
from .swimcmp import _lua

LUA_DIR = capture.LUA_DIR

_BOW = {"kind": "weapon", "weapon": "long bow", "ammo": "iron arrow"}
_GEOM_DZ = [10, 40, 70, 100, 130, 160, 190, 220]

# Arena w Vivek (płaska podłoga, bez pogody, światło stałe): gracz i ofiara (guar – duży, powolny) 450 j. od siebie.
# Na zewnątrz (Seyda Neen) ofiara po teleporcie zsuwała się po stoku między trzema miejscami – wynik zależał od tła.
DEFAULT = {
    "cell": "Vivec, Arena Pit", "start_cell": "Vivec, Arena Pit", "pos": [0.0, -250.0, -470.0], "victim_pos": [0.0, 200.0, -470.0],
    "victim": "guar", "settle": 4, "calm_radius": 3000,
    "player": {"attributes": {"strength": 50, "agility": 50, "luck": 40, "willpower": 50, "intelligence": 50,
                              "endurance": 50, "speed": 50, "personality": 50},
               "skills": {"marksman": 100, "sneak": 5, "destruction": 100}, "health": 10000, "magicka": 1000},
    "series": (
        [dict(_BOW, name=f"geom_{dz}", count=2, aim_dz=dz, skills={"marksman": 100}, hold=1.5, wait=1.5) for dz in _GEOM_DZ]
        + [
            dict(_BOW, name="chance_m40", count=40, aim_dz=70, skills={"marksman": 40}, hold=1.5, wait=1.5),
            dict(_BOW, name="aware_m100", count=10, aim_dz=70, skills={"marksman": 100}, hold=1.5, wait=1.5),
            dict(_BOW, name="unaware_m100", count=10, aim_dz=70, skills={"marksman": 100, "sneak": 1000}, sneak=True,
                 hold=1.5, wait=1.5),
            {"name": "crossbow", "kind": "weapon", "weapon": "steel crossbow", "ammo": "iron bolt", "count": 8,
             "aim_dz": 70, "skills": {"marksman": 100, "sneak": 5}, "hold": 1.5, "wait": 1.5},
            {"name": "thrown", "kind": "weapon", "weapon": "iron throwing knife", "count": 8, "aim_dz": 70,
             "skills": {"marksman": 100}, "hold": 1.5, "wait": 1.5},
            {"name": "spell_fireball", "kind": "spell", "spell": "fireball", "count": 8, "aim_dz": 70,
             "skills": {"destruction": 100}, "hold": 0.3, "wait": 2.5},
        ]),
}


def request(req: dict | None) -> dict:
    out = json.loads(json.dumps(DEFAULT))
    out.update({k: v for k, v in (req or {}).items() if k in DEFAULT})
    return out


def request_lua(req: dict) -> str:
    return "-- Wygenerowano przez MCP-openMW (rangedcmp.py).\nreturn " + _lua(req) + "\n"


def prepare_from_plan(plan: dict, req: dict) -> dict:
    base = Path(plan["run_dir"])
    data, cfg = base / "data", base / "cfg"
    (data / "scripts/rlf_ranged").mkdir(parents=True, exist_ok=True)
    shutil.copy2(LUA_DIR / "rlf_ranged.omwscripts", data / "rlf_ranged.omwscripts")
    for n in ("global.lua", "player.lua", "actor.lua", "common.lua"):
        shutil.copy2(LUA_DIR / "scripts/rlf_ranged" / n, data / "scripts/rlf_ranged" / n)
    lreq = {k: v for k, v in req.items() if k != "start_cell"}
    (data / "scripts/rlf_ranged/request.lua").write_text(request_lua(lreq), encoding="utf-8")
    (base / "ranged_request.json").write_text(json.dumps(req, ensure_ascii=False, indent=1), encoding="utf-8")
    (cfg / "openmw.cfg").write_text(f'data="{data}"\ncontent=rlf_ranged.omwscripts\n', encoding="utf-8")
    start = req.get("start_cell")
    if start:
        plan = dict(plan)
        plan["cmd"] = [f"--start={start}" if str(c).startswith("--start=") else c for c in plan["cmd"]]
    return plan


_CONT = re.compile(r"(?:\r?\n)?\[\d\d:\d\d:\d\d\.\d+ \*\] ")    # dziennik OpenMW dzieli długie wiersze


def parse_text(text: str) -> dict:
    text = _CONT.sub("", text)
    out = {"meta": {}, "shots": [], "errors": []}
    for line in text.splitlines():
        if "RLF_RANGED ERROR" in line:
            out["errors"].append(line.split("RLF_RANGED ERROR", 1)[1].strip())
            continue
        if "RLF_RANGED " not in line or "RLF_RANGED DONE" in line:
            continue
        rest = line.split("RLF_RANGED ", 1)[1]
        kind, _, body = rest.partition(" ")
        try:
            v = json.loads(body.strip())
        except ValueError:
            continue
        if kind == "meta":
            out["meta"] = v
        elif kind == "shot":
            out["shots"].append(v)
    return out


def run(plan: dict, timeout: float = 900.0, popen=subprocess.Popen) -> dict:
    log = Path(plan["log"])
    log.unlink(missing_ok=True)
    out = open(Path(plan["run_dir"]) / "stdout.log", "w", encoding="utf-8")
    proc = popen(plan["cmd"], cwd=plan["cwd"], env=capture.engine_env(plan["env"]), stdout=out, stderr=subprocess.STDOUT)
    status, end = "timeout", time.time() + timeout
    try:
        while time.time() < end:
            text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
            if "RLF_RANGED DONE" in text:
                status = "done"
                break
            if proc.poll() is not None:
                status = f"process exited ({proc.returncode})"
                break
            time.sleep(0.5)
    finally:
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=15)
            except subprocess.TimeoutExpired:
                proc.kill()
        out.close()
    res = parse_text(log.read_text(encoding="utf-8", errors="replace")) if log.is_file() else {"meta": {}, "shots": [], "errors": []}
    res.update(status=status, log=str(log))
    return res


# --- podsumowanie i porównanie --------------------------------------------------------------------------------

def _mean(xs):
    xs = [float(x) for x in xs if isinstance(x, (int, float))]
    return round(sum(xs) / len(xs), 3) if xs else None


def _first_hit(s: dict) -> dict:
    h = s.get("hits") or []
    return h[0] if h else {}


def _store_deltas(shots: list) -> list:
    """Przyrost amunicji w ekwipunku ofiary na strzał (liczniki skumulowane, osobno dla każdego id pocisku)."""
    prev: dict = {}
    out = []
    for s in shots:
        aid = s.get("ammo") or ""
        cur = (s.get("victim") or {}).get("ammo_in_inventory")
        if not isinstance(cur, (int, float)):
            out.append(0)
            continue
        out.append(cur - prev.get(aid, 0))
        prev[aid] = cur
    return out


def summarize(res: dict) -> dict:
    """Seria → liczby: strzały, kontakty, udane, średnie obrażenia przed pancerzem i utrata zdrowia, siła, wysokość
    trafienia, zużycie broni na strzał, zużycie amunicji, pociski w ekwipunku ofiary, pociski w komórce."""
    by: dict[str, list] = {}
    shots = res.get("shots", [])
    for s, d in zip(shots, _store_deltas(shots)):
        s = dict(s, stored_delta=d)
        by.setdefault(s.get("series", "?"), []).append(s)
    out = {}
    for name, ss in by.items():
        contact = [s for s in ss if s.get("hits")]
        succ = [s for s in contact if _first_hit(s).get("successful")]
        lost = [((s.get("victim") or {}).get("health_lost")) for s in ss]
        succ_ids = {id(s) for s in succ}
        dmg = [_first_hit(s).get("damage") for s in succ]
        cond = [s["cond_before"] - s["cond_after"] for s in ss
                if isinstance(s.get("cond_before"), (int, float)) and isinstance(s.get("cond_after"), (int, float))]
        ammo = [s["ammo_before"] - s["ammo_after"] for s in ss
                if isinstance(s.get("ammo_before"), (int, float)) and isinstance(s.get("ammo_after"), (int, float))]
        stored = sum(max(0, int(s.get("stored_delta", 0))) for s in ss)
        world = [s.get("world_ammo_after", 0) - s.get("world_ammo_before", 0) for s in ss]
        out[name] = {
            "shots": len(ss), "contacts": len(contact), "successful": len(succ),
            "contact_rate": round(len(contact) / len(ss), 3) if ss else None,
            "success_rate": round(len(succ) / len(contact), 3) if contact else None,
            "damage_mean": _mean(dmg), "health_lost_mean": _mean([x for x, s in zip(lost, ss) if id(s) in succ_ids]),
            "health_lost_any": _mean(lost), "strength_mean": _mean([_first_hit(s).get("strength") for s in succ]),
            "hit_dz_mean": _mean([_first_hit(s).get("hit_dz") for s in contact]),
            "cond_loss_per_shot": _mean(cond), "cond_known": bool(cond), "ammo_per_shot": _mean(ammo),
            "victim_ammo_stored": stored,
            "world_ammo_delta": sum(world), "magicka_used": _mean([s.get("magicka_used") for s in ss]),
        }
    return out


def _binom_ok(k1: int, n1: int, k2: int, n2: int, z: float = 2.58) -> bool:
    """Różnica odsetków w przedziale ufności (~99 %) dla dwóch prób binarnych."""
    if not n1 or not n2:
        return True
    p1, p2 = k1 / n1, k2 / n2
    p = (k1 + k2) / (n1 + n2)
    se = math.sqrt(max(p * (1 - p) * (1 / n1 + 1 / n2), 1e-9))
    return abs(p1 - p2) <= z * se + 1e-9


def compare(engine: dict, ours: dict) -> dict:
    a, b = summarize(engine), summarize(ours)
    rows = []
    for name in a:
        if name not in b:
            rows.append({"series": name, "missing": "ours"})
            continue
        x, y = a[name], b[name]
        chk = {}
        chk["contact"] = _binom_ok(x["contacts"], x["shots"], y["contacts"], y["shots"])
        if x["contacts"] and y["contacts"]:
            chk["success"] = _binom_ok(x["successful"], x["contacts"], y["successful"], y["contacts"])
        if name.startswith("spell"):
            # pocisk czaru: onHit nie jest wywoływany – porównujemy utratę zdrowia ofiary na rzut
            chk.pop("contact", None)
            chk.pop("success", None)
            a_l, b_l = x.get("health_lost_any"), y.get("health_lost_any")
            chk["spell_health_lost"] = (a_l is not None and b_l is not None
                                        and abs(a_l - b_l) <= max(0.2 * max(abs(a_l), abs(b_l)), 0.5))
        for k, tol in (("damage_mean", 0.2), ("health_lost_mean", 0.2), ("cond_loss_per_shot", 0.25),
                       ("ammo_per_shot", 0.0), ("magicka_used", 0.1)):
            xv, yv = x.get(k), y.get(k)
            if k == "cond_loss_per_shot":
                # brak stanu (broń rzucana, czar – itemData bez condition) = brak zużycia
                xv = 0.0 if xv is None else xv
                yv = 0.0 if yv is None else yv
            if xv is None or yv is None:
                continue
            x, y = dict(x, **{k: xv}), dict(y, **{k: yv})
            chk[k] = abs(x[k] - y[k]) <= max(tol * max(abs(x[k]), abs(y[k])), 0.51 if k == "cond_loss_per_shot" else 0.01)
        chk["world_ammo"] = (x["world_ammo_delta"] == 0) == (y["world_ammo_delta"] == 0)
        rows.append({"series": name, "openmw": x, "ours": y, "checks": chk,
                     "ok": all(chk.values())})
    # trafienie krytyczne: stosunek obrażeń nieświadomy / świadomy (projectileHit × fCombatKODamageMult)
    crit = {}
    for side, s in (("openmw", a), ("ours", b)):
        u, w = s.get("unaware_m100", {}), s.get("aware_m100", {})
        if u.get("damage_mean") and w.get("damage_mean"):
            crit[side] = round(u["damage_mean"] / w["damage_mean"], 3)
    # pociski w ekwipunku ofiary – wszystkie serie broni razem
    store = {}
    for side, s in (("openmw", a), ("ours", b)):
        succ = sum(v["successful"] for k, v in s.items() if not k.startswith("spell"))
        stored = sum(v["victim_ammo_stored"] for k, v in s.items() if not k.startswith("spell"))
        store[side] = {"successful": succ, "stored": stored}
    store_ok = _binom_ok(store.get("openmw", {}).get("stored", 0), store.get("openmw", {}).get("successful", 0),
                         store.get("ours", {}).get("stored", 0), store.get("ours", {}).get("successful", 0))
    crit_ok = (len(crit) == 2 and abs(crit["openmw"] - crit["ours"]) <= 0.25 * crit["openmw"]) if crit else None
    return {"summary": {"series": len(rows), "series_ok": sum(1 for r in rows if r.get("ok")),
                        "crit_ratio": crit, "crit_ok": crit_ok, "store": store, "store_ok": store_ok,
                        "meta_openmw": engine.get("meta"), "meta_ours": ours.get("meta")},
            "rows": rows}


def run_from_record_run(run_dir: Path, plan: dict, req: dict, timeout: float = 900.0) -> dict:
    req = request(req)
    plan = prepare_from_plan(plan, req)
    (run_dir / "progress.json").write_text(json.dumps({"running": True, "mode": "ranged"}), encoding="utf-8")
    res = run(plan, timeout)
    res["summary"] = summarize(res)
    (run_dir / "ranged_engine.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    rep = {"mode": "ranged", "status": res["status"], "shots": len(res["shots"]), "errors": res["errors"][:5],
           "summary": res["summary"], "finished": time.strftime("%Y-%m-%dT%H:%M:%S"),
           "engine_file": str(run_dir / "ranged_engine.json")}
    (run_dir / "report.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
    (run_dir / "progress.json").write_text(json.dumps({"running": False, "mode": "ranged"}), encoding="utf-8")
    return rep


def pending_request(run_dir: Path):
    """Żądanie czekające w <projekt>/Raporty/mcp/ranged/pending/request.json (przebieg rekordów)."""
    try:
        root = Path(run_dir).resolve().parents[3]
    except IndexError:
        return None
    f = root / "Raporty/mcp/ranged/pending/request.json"
    if not f.is_file():
        return None
    req = json.loads(f.read_text(encoding="utf-8") or "{}")
    f.rename(Path(run_dir) / "ranged_pending_used.json")
    return req


if __name__ == "__main__":
    import sys
    if sys.argv[1] == "compare":               # python -m openmw_mcp.rangedcmp compare <engine.json> <ours.json> <out>
        eng = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
        ours = json.loads(Path(sys.argv[3]).read_text(encoding="utf-8"))
        rep = compare(eng, ours)
        Path(sys.argv[4]).write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
        print(json.dumps(rep["summary"], ensure_ascii=False))
    elif sys.argv[1] == "request":             # python -m openmw_mcp.rangedcmp request <out.json> – domyślne żądanie
        Path(sys.argv[2]).write_text(json.dumps(request({}), ensure_ascii=False, indent=1), encoding="utf-8")
