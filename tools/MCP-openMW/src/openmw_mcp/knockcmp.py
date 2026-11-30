"""Porównanie nokautu (roadmapa portu 1.2: powalenie i nokaut z animacjami knockdown/knockout): ten sam aktor
w OpenMW (skrypt Lua globalny + skrypt aktorów) i w OpenMWGodot (godot/tools/knock_compare.gd). Kondycja ofiary
ustawiana na wartość ujemną (CharacterController: nokaut przy kondycji < 0); co `step` s próbka: aktywna grupa
dolnej części ciała, kondycja. Porównujemy: czy zaczął się nokaut, czas do pierwszej próbki z grupą knockout,
czas trwania nokautu (do zmiany grupy), tempo odnowy kondycji i jej wartość przy wstaniu.

Uruchomienie bez restartu serwera MCP: plik `Raporty/mcp/knock/pending/request.json` + `openmw_record_compare_start`
(recordcmp.run_all). Żądanie: {"cell": "", "start_cell": "Seyda Neen", "pos": [x, y, z], "settle": 3,
"victim": "<recordId>", "fatigue": -20, "step": 0.1, "duration": 20}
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


def request_lua(req: dict) -> str:
    return "-- Wygenerowano przez MCP-openMW (knockcmp.py).\nreturn " + _lua(req) + "\n"


def prepare_from_plan(plan: dict, req: dict) -> dict:
    base = Path(plan["run_dir"])
    data, cfg = base / "data", base / "cfg"
    (data / "scripts/rlf_knock").mkdir(parents=True, exist_ok=True)
    shutil.copy2(LUA_DIR / "rlf_knock.omwscripts", data / "rlf_knock.omwscripts")
    for n in ("global.lua", "actor.lua"):
        shutil.copy2(LUA_DIR / "scripts/rlf_knock" / n, data / "scripts/rlf_knock" / n)
    lreq = {k: v for k, v in req.items() if k != "start_cell"}
    (data / "scripts/rlf_knock/request.lua").write_text(request_lua(lreq), encoding="utf-8")
    (base / "knock_request.json").write_text(json.dumps(req, ensure_ascii=False, indent=1), encoding="utf-8")
    (cfg / "openmw.cfg").write_text(f'data="{data}"\ncontent=rlf_knock.omwscripts\n', encoding="utf-8")
    start = req.get("start_cell")
    if start:
        plan = dict(plan)
        plan["cmd"] = [f"--start={start}" if str(c).startswith("--start=") else c for c in plan["cmd"]]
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
            if "RLF_KNOCK DONE" in text:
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
    return {"status": status, "results": parse_log(log) if log.is_file() else [], "log": str(log)}


_CONT = re.compile(r"(?:\r?\n)?\[\d\d:\d\d:\d\d\.\d+ \*\] ")    # dziennik OpenMW dzieli długie wiersze


def parse_log(log: Path) -> list:
    res = []
    text = _CONT.sub("", log.read_text(encoding="utf-8", errors="replace"))
    for line in text.splitlines():
        if "RLF_KNOCK " not in line or "RLF_KNOCK DONE" in line:
            continue
        rest = line.split("RLF_KNOCK ", 1)[1]
        kind, _, rest = rest.partition(" ")
        try:
            dec = json.JSONDecoder()
            rid, idx = dec.raw_decode(rest)
            body = json.loads(rest[idx:].strip())
        except ValueError:
            continue
        res.append({"kind": kind, "id": rid, "data": body})
    return res


def summarize(results: list) -> dict:
    """Próbki [t, dolna grupa, tułów, kondycja, knockout, knockdown, czas] → liczby."""
    rows = [r for x in results if x["kind"] == "samples" for r in x["data"].get("samples", [])]
    if not rows:
        return {"error": "brak próbek"}
    s = sorted(rows, key=lambda r: float(r[0]))
    ko = [r for r in s if str(r[1]).lower() == "knockout"]
    out = {"samples": len(s), "knockout": bool(ko)}
    if not ko:
        return out
    t_start = float(ko[0][0])
    after = [r for r in s if float(r[0]) > t_start and str(r[1]).lower() != "knockout"]
    t_end = float(after[0][0]) if after else None
    out["t_start"] = round(t_start, 2)
    out["t_end"] = round(t_end, 2) if t_end is not None else None
    out["duration"] = round(t_end - t_start, 2) if t_end is not None else None
    out["group_after"] = str(after[0][1]) if after else ""
    # odnowa kondycji w czasie nokautu (j./s) i kondycja przy pierwszej próbce kondycji ≥ 0
    f0 = next((r for r in s if float(r[0]) >= t_start), None)
    fpos = next((r for r in s if float(r[3]) >= 0.0), None)
    if f0 is not None and fpos is not None and float(fpos[0]) > float(f0[0]):
        out["regen_per_s"] = round((float(fpos[3]) - float(f0[3])) / (float(fpos[0]) - float(f0[0])), 3)
        out["t_fatigue_nonneg"] = round(float(fpos[0]), 2)
    return out


def compare(engine: list, ours: list) -> dict:
    a, b = summarize(engine), summarize(ours)
    rep = {"openmw": a, "ours": b, "checks": {}}
    chk = rep["checks"]
    chk["knockout"] = a.get("knockout") == b.get("knockout")
    if a.get("duration") is not None and b.get("duration") is not None:
        chk["duration_diff_s"] = round(b["duration"] - a["duration"], 2)
        chk["duration_ok"] = abs(chk["duration_diff_s"]) <= max(0.5, 0.15 * a["duration"])
    if a.get("regen_per_s") and b.get("regen_per_s"):
        chk["regen_ratio"] = round(b["regen_per_s"] / a["regen_per_s"], 3)
        chk["regen_ok"] = abs(chk["regen_ratio"] - 1.0) <= 0.1
    rep["summary"] = {"ok": all(v for k, v in chk.items() if k.endswith("_ok") or k == "knockout")}
    return rep


def run_from_record_run(run_dir: Path, plan: dict, req: dict, timeout: float = 300.0) -> dict:
    plan = prepare_from_plan(plan, req)
    (run_dir / "progress.json").write_text(json.dumps({"running": True, "mode": "knock"}), encoding="utf-8")
    res = run(plan, timeout)
    (run_dir / "knock_engine.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    rep = {"mode": "knock", "status": res["status"], "engine_results": len(res["results"]),
           "summary": summarize(res["results"]),
           "finished": time.strftime("%Y-%m-%dT%H:%M:%S"), "engine_file": str(run_dir / "knock_engine.json")}
    (run_dir / "report.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
    (run_dir / "progress.json").write_text(json.dumps({"running": False, "mode": "knock"}), encoding="utf-8")
    return rep


def pending_request(run_dir: Path):
    """Żądanie czekające w <projekt>/Raporty/mcp/knock/pending/request.json (przebieg rekordów)."""
    try:
        root = Path(run_dir).resolve().parents[3]
    except IndexError:
        return None
    f = root / "Raporty/mcp/knock/pending/request.json"
    if not f.is_file():
        return None
    req = json.loads(f.read_text(encoding="utf-8"))
    f.rename(Path(run_dir) / "knock_pending_used.json")
    return req


if __name__ == "__main__":
    import sys
    if sys.argv[1] == "compare":               # python -m openmw_mcp.knockcmp compare <engine.json> <ours.json> <out>
        eng = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
        ours = json.loads(Path(sys.argv[3]).read_text(encoding="utf-8"))
        rep = compare(eng["results"] if isinstance(eng, dict) else eng, ours["results"] if isinstance(ours, dict) else ours)
        Path(sys.argv[4]).write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
        print(json.dumps(rep["summary"]))
