"""NPC przechodzący przez drzwi w pakiecie AiTravel (etap 10): OpenMW 0.51 (skrypt Lua rlf_travel) i OpenMWGodot
(godot/tools/travel_compare.gd) – ten sam aktor, start i cel, kilka prób. Porównanie: czy cel osiągnięty, czas,
kiedy otwarto drzwi na drodze, najbliższa odległość od celu, pakiet AI.

Uruchomienie bez restartu serwera MCP: `Raporty/mcp/travel/pending/request.json` + `openmw_record_compare_start`.
Żądanie: {"cell": "Ald-ruhn, Guild of Mages", "start_cell": "Ald-ruhn, Guild of Mages", "pos": [x, y, z] (gracz),
          "actor": "erranil", "actor_pos": [x, y, z], "dest": [x, y, z], "duration": 40, "trials": 3,
          "door_radius": 400, "reach": 64, "godot_profile": "openmwgodot"}
"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import time
from pathlib import Path

from . import capture
from .aicmp import _lua

LUA_DIR = capture.LUA_DIR
_CONT = re.compile(r"(?:\r?\n)?\[\d\d:\d\d:\d\d\.\d+ \*\] ")


def prepare_from_plan(plan: dict, req: dict) -> dict:
    base = Path(plan["run_dir"])
    data, cfg = base / "data", base / "cfg"
    (data / "scripts/rlf_travel").mkdir(parents=True, exist_ok=True)
    shutil.copy2(LUA_DIR / "rlf_travel.omwscripts", data / "rlf_travel.omwscripts")
    for n in ("global.lua", "actor.lua"):
        shutil.copy2(LUA_DIR / "scripts/rlf_travel" / n, data / "scripts/rlf_travel" / n)
    lreq = {k: v for k, v in req.items() if k not in ("start_cell", "godot_profile")}
    (data / "scripts/rlf_travel/request.lua").write_text("return " + _lua(lreq) + "\n", encoding="utf-8")
    (base / "travel_request.json").write_text(json.dumps(req, ensure_ascii=False, indent=1), encoding="utf-8")
    (cfg / "openmw.cfg").write_text(f'data="{data}"\ncontent=rlf_travel.omwscripts\n', encoding="utf-8")
    start = req.get("start_cell")
    if start:
        plan = dict(plan)
        plan["cmd"] = [f"--start={start}" if str(c).startswith("--start=") else c for c in plan["cmd"]]
    return plan


def parse_text(text: str, prefix: str) -> list:
    text = _CONT.sub("", text)
    rows = []
    for m in re.finditer(prefix + r" (S|END|DOORS|ERROR) (\{[^\n]*\}|\S+)", text):
        try:
            row = json.loads(m.group(2))
        except json.JSONDecodeError:
            row = {"raw": m.group(2)}
        if not isinstance(row, dict):
            row = {"value": row}
        row["kind"] = m.group(1)
        rows.append(row)
    return rows


def run_openmw(plan: dict, timeout: float = 600.0, popen=subprocess.Popen) -> dict:
    log = Path(plan["log"])
    log.unlink(missing_ok=True)
    outf = open(Path(plan["run_dir"]) / "stdout.log", "w", encoding="utf-8")
    proc = popen(plan["cmd"], cwd=plan["cwd"], env=capture.engine_env(plan["env"]), stdout=outf, stderr=subprocess.STDOUT)
    status, end = "timeout", time.time() + timeout
    try:
        while time.time() < end:
            text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
            if "RLF_TRAVEL DONE" in text or "RLF_TRAVEL ERROR" in text:
                status = "done"
                break
            if proc.poll() is not None:
                status = f"process exited ({proc.returncode})"
                break
            time.sleep(0.5)
    finally:
        if proc.poll() is None:
            try:
                proc.wait(timeout=15)
            except subprocess.TimeoutExpired:
                proc.terminate()
        outf.close()
    text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
    return {"status": status, "rows": parse_text(text, "RLF_TRAVEL"),
            "errors": [l for l in text.splitlines() if "RLF_TRAVEL WARN" in l or "Lua error" in l][:20]}


def run_godot(env, req: dict, run_dir: Path, timeout: float = 600.0) -> dict:
    profile = req.get("godot_profile", "openmwgodot")
    out = run_dir / profile
    out.mkdir(parents=True, exist_ok=True)
    rf = out / "travel_request.json"
    rf.write_text(json.dumps(req, ensure_ascii=False, indent=1), encoding="utf-8")
    prof = env.cfg["profiles"][profile]
    paths = {k: str(env.p(v)) for k, v in prof.get("paths", {}).items()}
    sf = out / "settings.json"
    # ustawienia jak profil OpenMW przebiegu (etap 10 § 20: wcześniej stałe narzędzia, np. bez płynnych przejść)
    from . import profiles
    sets = profiles.port_render_settings(env, req.get("ref_profile") or "official-ref")
    sets.update({"window_mode": "windowed", "sound": False, "load_radius": 1})
    sf.write_text(json.dumps(sets), encoding="utf-8")
    cmd = [paths["godot"], "--headless", "--path", paths["project"], "-s", "res://tools/travel_compare.gd", "--",
           f"--data={paths['data']}", f"--settings={sf}", f"--request={rf}", f"--out={out / 'travel_godot.json'}",
           "--scripts=1"]
    with open(out / "stdout.log", "w", encoding="utf-8") as log:
        log.write("$ " + " ".join(cmd) + "\n")
        log.flush()
        try:
            code = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT, timeout=timeout).returncode
            status = "done" if code == 0 else f"process exited ({code})"
        except subprocess.TimeoutExpired:
            status = "timeout"
    text = (out / "stdout.log").read_text(encoding="utf-8", errors="replace")
    return {"status": status, "rows": parse_text(text, "MWGODOT_TRAVEL"),
            "errors": [l for l in text.splitlines() if "SCRIPT ERROR" in l][:20]}


def summarize(rows: list) -> list:
    """Na próbę: osiągnięty cel, czas, najbliżej celu, pierwsze otwarcie drzwi (s), pakiety."""
    trials: dict = {}
    for r in rows:
        if r["kind"] == "S":
            t = trials.setdefault(r["trial"], {"trial": r["trial"], "closest": 1e9, "door_open_t": None, "pkgs": set()})
            t["closest"] = min(t["closest"], r["dist"])
            t["pkgs"].add(str(r.get("pkg")))
            for d in r.get("doors", []):
                opened = d.get("open") if "open" in d else str(d.get("state")) not in ("0", "Idle", "?")
                if opened and t["door_open_t"] is None:
                    t["door_open_t"] = r["t"]
        elif r["kind"] == "END":
            t = trials.setdefault(r["trial"], {"trial": r["trial"], "closest": 1e9, "door_open_t": None, "pkgs": set()})
            t["reached"] = r.get("reached")
            t["t"] = r.get("t")
    out = []
    for k in sorted(trials):
        t = trials[k]
        t["pkgs"] = sorted(t["pkgs"])
        t["closest"] = round(t["closest"], 1)
        out.append(t)
    return out


def run_from_record_run(run_dir: Path, plan: dict, req: dict, timeout: float = 900.0) -> dict:
    from .environment import load_env
    (run_dir / "progress.json").write_text(json.dumps({"running": True, "kind": "travel"}), encoding="utf-8")
    plan = prepare_from_plan(plan, req)
    eng = run_openmw(plan, timeout)
    ours = run_godot(load_env(), {**req, "ref_profile": req.get("ref_profile") or plan.get("profile")}, run_dir, timeout)
    rep = {"openmw": {"status": eng["status"], "trials": summarize(eng["rows"]), "errors": eng["errors"]},
           "ours": {"status": ours["status"], "trials": summarize(ours["rows"]), "errors": ours["errors"]}}
    (run_dir / "travel_engine.json").write_text(json.dumps(eng, ensure_ascii=False, indent=1), encoding="utf-8")
    (run_dir / "travel_godot.json").write_text(json.dumps(ours, ensure_ascii=False, indent=1), encoding="utf-8")
    (run_dir / "report.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
    (run_dir / "progress.json").write_text(json.dumps({"running": False}), encoding="utf-8")
    return rep


def pending_request(run_dir: Path):
    try:
        root = Path(run_dir).resolve().parents[3]
    except IndexError:
        return None
    f = root / "Raporty/mcp/travel/pending/request.json"
    if not f.is_file():
        return None
    req = json.loads(f.read_text(encoding="utf-8"))
    f.rename(Path(run_dir) / "travel_pending_used.json")
    return req
