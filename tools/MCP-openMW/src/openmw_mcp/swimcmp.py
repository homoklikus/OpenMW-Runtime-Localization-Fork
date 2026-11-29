"""Porównanie pływania (roadmapa 1.1 portu): ten sam scenariusz w OpenMW (lua/scripts/rlf_swim) i w OpenMWGodot
(godot/tools/swim_compare.gd). Gracz w głębokiej wodzie, kamera trzeciej osoby, kolejne fazy sterowania (stanie,
płynięcie, szybkie płynięcie, obrót w miejscu, do tyłu, w bok, pochylenie i nurkowanie). Co `step` s próbka:
grupy animacji na częściach ciała (dolna, tułów, ręce), czas i tempo grupy, pozycja, poziom wody, isSwimming.
Porównanie per faza: najczęstsza grupa na częściach ciała, tempo animacji, prędkość pozioma i pionowa, wysokość
względem wody, zmiana obrotu i pochylenia.

Uruchomienie bez restartu serwera MCP: plik `Raporty/mcp/swim/pending/request.json` (może być `{}` – domyślny
scenariusz) + `openmw_record_compare_start` (recordcmp.run_all). Wynik silnika: <run_dir>/swim_engine.json.
Porównanie: python -m openmw_mcp.swimcmp compare <swim_engine.json> <swim_ours.json> <out.json>
"""
from __future__ import annotations

import json
import shutil
import subprocess
import time
from collections import Counter
from pathlib import Path

from . import capture

LUA_DIR = capture.LUA_DIR

# Morze na południe od Seyda Neen (dno ok. -770, woda 0) – głęboko, bez przeszkód na trasie.
DEFAULT = {
    "cell": "", "pos": [-8000.0, -78000.0, 0.0], "eye_pos": [-11000.0, -70500.0, 300.0], "yaw": 180.0, "step": 0.1, "calm_radius": 6000.0,
    "phases": [
        {"name": "idle", "duration": 3.0},
        {"name": "walk_forward", "duration": 4.0, "movement": 1},
        {"name": "run_forward", "duration": 4.0, "movement": 1, "run": True},
        {"name": "idle2", "duration": 2.0},
        {"name": "turn", "duration": 2.0, "yaw": 90.0},
        {"name": "walk_back", "duration": 3.0, "movement": -1},
        {"name": "walk_left", "duration": 3.0, "side": -1},
        {"name": "run_right", "duration": 3.0, "side": 1, "run": True},
        {"name": "look_down", "duration": 1.5, "pitch": 20.0},
        {"name": "dive", "duration": 3.0, "movement": 1},
        {"name": "look_up", "duration": 3.0, "pitch": -20.0},
        {"name": "rise", "duration": 6.0, "movement": 1},
        {"name": "end", "duration": 1.0},
    ],
}


def request(req: dict | None) -> dict:
    out = json.loads(json.dumps(DEFAULT))
    out.update({k: v for k, v in (req or {}).items() if k in DEFAULT})
    return out


def _lua(v) -> str:
    if isinstance(v, dict):
        return "{ " + ", ".join(f"{k} = {_lua(x)}" for k, x in v.items()) + " }"
    if isinstance(v, (list, tuple)):
        return "{ " + ", ".join(_lua(x) for x in v) + " }"
    return capture._lua_value(v)


def request_lua(req: dict) -> str:
    return "-- Wygenerowano przez MCP-openMW (swimcmp.py).\nreturn " + _lua(req) + "\n"


def prepare_from_plan(plan: dict, req: dict) -> dict:
    base = Path(plan["run_dir"])
    data, cfg = base / "data", base / "cfg"
    (data / "scripts/rlf_swim").mkdir(parents=True, exist_ok=True)
    shutil.copy2(LUA_DIR / "rlf_swim.omwscripts", data / "rlf_swim.omwscripts")
    for n in ("global.lua", "player.lua"):
        shutil.copy2(LUA_DIR / "scripts/rlf_swim" / n, data / "scripts/rlf_swim" / n)
    (data / "scripts/rlf_swim/request.lua").write_text(request_lua(req), encoding="utf-8")
    (base / "swim_request.json").write_text(json.dumps(req, ensure_ascii=False, indent=1), encoding="utf-8")
    (cfg / "openmw.cfg").write_text(f'data="{data}"\ncontent=rlf_swim.omwscripts\n', encoding="utf-8")
    return plan


def run(plan: dict, timeout: float = 300.0, popen=subprocess.Popen) -> dict:
    log = Path(plan["log"])
    log.unlink(missing_ok=True)
    out = open(Path(plan["run_dir"]) / "stdout.log", "w", encoding="utf-8")
    proc = popen(plan["cmd"], cwd=plan["cwd"], env=capture.engine_env(plan["env"]), stdout=out, stderr=subprocess.STDOUT)
    status, end = "timeout", time.time() + timeout
    try:
        while time.time() < end:
            text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
            if "RLF_SWIM DONE" in text:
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
    return {"status": status, "samples": parse_log(log) if log.is_file() else [], "actor": parse_actor(log),
            "eye": _parse_tagged(log, "RLF_SWIM eye "),
            "log": str(log)}


def parse_log_actor(text: str) -> dict:
    for line in text.splitlines():
        if "RLF_SWIM actor " in line:
            try:
                return json.loads(line.split("RLF_SWIM actor ", 1)[1].strip())
            except ValueError:
                return {}
    return {}


def _parse_tagged(log: Path, tag: str) -> dict:
    if not log.is_file():
        return {}
    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        if tag in line:
            try:
                return json.loads(line.split(tag, 1)[1].strip())
            except ValueError:
                return {}
    return {}


def parse_actor(log: Path) -> dict:
    return parse_log_actor(log.read_text(encoding="utf-8", errors="replace")) if log.is_file() else {}


def parse_log(log: Path) -> list:
    res = []
    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        if "RLF_SWIM sample " not in line:
            continue
        try:
            res.append(json.loads(line.split("RLF_SWIM sample ", 1)[1].strip()))
        except ValueError:
            continue
    return res


def _mean(xs):
    xs = [x for x in xs if isinstance(x, (int, float))]
    return round(sum(xs) / len(xs), 3) if xs else None


def summarize(samples: list) -> dict:
    """Faza → {groups: część ciała → [najczęstsza grupa, udział], anim_speed, hspeed, vspeed, z_water, yaw, pitch}."""
    by = {}
    for s in samples:
        by.setdefault(s.get("phase", "?"), []).append(s)
    out = {}
    for ph, ss in by.items():
        ss = ss[1:] if len(ss) > 3 else ss          # pierwsza próbka fazy – jeszcze sterowanie poprzedniej
        g = {}
        for part in ("lower", "torso", "larm", "rarm"):
            c = Counter(((s.get("groups") or {}).get(part) or {}).get("group", "-") for s in ss)
            name, n = c.most_common(1)[0]
            sp = [((s.get("groups") or {}).get(part) or {}).get("speed") for s in ss
                  if ((s.get("groups") or {}).get(part) or {}).get("group") == name]
            g[part] = {"group": name, "share": round(n / len(ss), 2), "speed": _mean(sp)}
        vz = []
        for a, b in zip(ss, ss[1:]):
            dt = b["t"] - a["t"]
            if dt > 0:
                vz.append((b["pos"][2] - a["pos"][2]) / dt)
        wl = [s["pos"][2] - s["water"] for s in ss if s.get("water") is not None]
        out[ph] = {"groups": g, "hspeed": _mean([s.get("hspeed") for s in ss]), "vspeed": _mean(vz),
                   "z_water": _mean(wl), "swimming": _mean([1.0 if s.get("swimming") else 0.0 for s in ss]),
                   "yaw_change": round(ss[-1]["yaw"] - ss[0]["yaw"], 1) if len(ss) > 1 else 0.0,
                   "pitch": _mean([s.get("pitch") for s in ss]), "samples": len(ss)}
    return out


def compare(engine: list, ours: list) -> dict:
    a, b = summarize(engine), summarize(ours)
    rows = []
    for ph in a:
        if ph not in b:
            rows.append({"phase": ph, "missing": "ours"})
            continue
        ea, eb = a[ph], b[ph]
        diff = {}
        for part in ("lower", "torso", "larm", "rarm"):
            ga, gb = ea["groups"][part], eb["groups"][part]
            if ga["group"].lower() != gb["group"].lower():
                diff[part] = [ga["group"], gb["group"]]
            elif ga["speed"] and gb["speed"] and abs(ga["speed"] - gb["speed"]) > 0.1 * max(abs(ga["speed"]), 0.1):
                diff[part + "_speed"] = [ga["speed"], gb["speed"]]
        for k, tol in (("hspeed", 0.1), ("vspeed", 0.15), ("z_water", 0.1), ("swimming", 0.0)):
            x, y = ea.get(k), eb.get(k)
            if x is None or y is None:
                continue
            if abs(x - y) > max(tol * max(abs(x), abs(y)), 5.0 if k != "swimming" else 0.05):
                diff[k] = [x, y]
        rows.append({"phase": ph, "engine": ea, "ours": eb, "diff": diff})
    return {"summary": {"phases": len(rows), "phases_with_diff": sum(1 for r in rows if r.get("diff") or r.get("missing"))},
            "rows": rows}


def run_from_record_run(run_dir: Path, plan: dict, req: dict, timeout: float = 300.0) -> dict:
    req = request(req)
    plan = prepare_from_plan(plan, req)
    (run_dir / "progress.json").write_text(json.dumps({"running": True, "mode": "swim"}), encoding="utf-8")
    res = run(plan, timeout)
    res["summary"] = summarize(res["samples"])
    (run_dir / "swim_engine.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    rep = {"mode": "swim", "status": res["status"], "engine_samples": len(res["samples"]),
           "finished": time.strftime("%Y-%m-%dT%H:%M:%S"), "engine_file": str(run_dir / "swim_engine.json")}
    (run_dir / "report.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
    (run_dir / "progress.json").write_text(json.dumps({"running": False, "mode": "swim"}), encoding="utf-8")
    return rep


def pending_request(run_dir: Path):
    """Żądanie czekające w <projekt>/Raporty/mcp/swim/pending/request.json (przebieg rekordów)."""
    try:
        root = Path(run_dir).resolve().parents[3]
    except IndexError:
        return None
    f = root / "Raporty/mcp/swim/pending/request.json"
    if not f.is_file():
        return None
    req = json.loads(f.read_text(encoding="utf-8") or "{}")
    f.rename(Path(run_dir) / "swim_pending_used.json")
    return req


if __name__ == "__main__":
    import sys
    if sys.argv[1] == "compare":
        eng = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
        ours = json.loads(Path(sys.argv[3]).read_text(encoding="utf-8"))
        rep = compare(eng["samples"] if isinstance(eng, dict) else eng, ours["samples"] if isinstance(ours, dict) else ours)
        Path(sys.argv[4]).write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
        print(json.dumps(rep["summary"]))
