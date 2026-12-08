"""Pozycje testowe w działającym silniku (etap 10): OpenMW 0.51 (skrypt Lua rlf_place) i OpenMWGodot
(godot/tools/place_compare.gd) dostają te same punkty; po teleporcie z onGround zapis pozycji i próba ruchu
w 4 kierunkach. Zaklinowanie = brak ruchu (< `min_move` j.) we wszystkich kierunkach albo wypchnięcie (> `max_push`
j. w XY od celu). Wynik porównujemy z przewidywaniem walidatora (placement.check_point).

Uruchomienie bez restartu serwera MCP: plik `Raporty/mcp/place/pending/request.json` + `openmw_record_compare_start`.
Żądanie: {"points": [{"id", "cell": "" | "<wnętrze>", "pos": [x, y, z], "yaw": 0}], "settle": 1.5, "move": 0.6}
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
from .aicmp import _lua

LUA_DIR = capture.LUA_DIR
MIN_MOVE = 10.0
MAX_PUSH = 24.0


def prepare_from_plan(plan: dict, req: dict) -> dict:
    base = Path(plan["run_dir"])
    data, cfg = base / "data", base / "cfg"
    (data / "scripts/rlf_place").mkdir(parents=True, exist_ok=True)
    shutil.copy2(LUA_DIR / "rlf_place.omwscripts", data / "rlf_place.omwscripts")
    for n in ("global.lua", "player.lua"):
        shutil.copy2(LUA_DIR / "scripts/rlf_place" / n, data / "scripts/rlf_place" / n)
    lreq = {k: v for k, v in req.items() if k not in ("start_cell", "expect")}
    (data / "scripts/rlf_place/request.lua").write_text("return " + _lua(lreq) + "\n", encoding="utf-8")
    (base / "place_request.json").write_text(json.dumps(req, ensure_ascii=False, indent=1), encoding="utf-8")
    (cfg / "openmw.cfg").write_text(f'data="{data}"\ncontent=rlf_place.omwscripts\n', encoding="utf-8")
    start = req.get("start_cell")
    if start:
        plan = dict(plan)
        plan["cmd"] = [f"--start={start}" if str(c).startswith("--start=") else c for c in plan["cmd"]]
    return plan


_CONT = re.compile(r"(?:\r?\n)?\[\d\d:\d\d:\d\d\.\d+ \*\] ")


def parse_text(text: str) -> dict:
    text = _CONT.sub("", text)
    out: dict = {}
    for m in re.finditer(r"RLF_PLACE (settled|moves) (\"[^\"]*\") (\{.*\})", text):
        pid = json.loads(m.group(2))
        try:
            out.setdefault(pid, {})[m.group(1)] = json.loads(m.group(3))
        except json.JSONDecodeError:
            pass
    return out


def run(plan: dict, timeout: float = 600.0, popen=subprocess.Popen) -> dict:
    log = Path(plan["log"])
    log.unlink(missing_ok=True)
    outf = open(Path(plan["run_dir"]) / "stdout.log", "w", encoding="utf-8")
    proc = popen(plan["cmd"], cwd=plan["cwd"], env=capture.engine_env(plan["env"]), stdout=outf, stderr=subprocess.STDOUT)
    status, end = "timeout", time.time() + timeout
    try:
        while time.time() < end:
            text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
            if "RLF_PLACE DONE" in text:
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
        outf.close()
    res = parse_text(log.read_text(encoding="utf-8", errors="replace")) if log.is_file() else {}
    return {"status": status, "points": res, "log": str(log)}


def classify(req_point: dict, res: dict, min_move: float = MIN_MOVE, max_push: float = MAX_PUSH) -> dict:
    """Ocena jednego punktu z wyniku silnika: wypchnięcie, możliwość ruchu, wysokość stóp."""
    st = res.get("settled")
    mv = (res.get("moves") or {}).get("moves") or []
    if st is None:
        return {"state": "brak wyniku"}
    p = st["pos"]
    push = math.hypot(p[0] - req_point["pos"][0], p[1] - req_point["pos"][1])
    dists = [m.get("dist", 0.0) for m in mv]
    free = [d >= min_move for d in dists]
    state = "wolna"
    if push > max_push:
        state = "wypchnięta"
    elif dists and not any(free):
        state = "zaklinowana"
    return {"state": state, "feet_z": round(p[2], 1), "push_xy": round(push, 1),
            "moves": [round(d, 1) for d in dists], "free_dirs": sum(free)}


def compare(req: dict, engine: dict, ours: dict, predicted: dict | None = None) -> dict:
    rows = []
    for p in req["points"]:
        a = classify(p, engine.get(p["id"], {}))
        b = classify(p, ours.get(p["id"], {}))
        row = {"id": p["id"], "openmw": a, "ours": b,
               "same_state": a.get("state") == b.get("state"),
               "dz": None if a.get("feet_z") is None or b.get("feet_z") is None else round(b["feet_z"] - a["feet_z"], 1)}
        if predicted and p["id"] in predicted:
            pr = predicted[p["id"]]
            row["predicted"] = {"ok": pr["ok"], "feet_z": pr["actor"].get("feet_z"),
                                "reasons": pr["actor"]["reasons"]}
            row["prediction_matches_openmw"] = pr["ok"] == (a.get("state") == "wolna")
        rows.append(row)
    return {"points": rows, "summary": {
        "points": len(rows),
        "openmw_free": sum(1 for r in rows if r["openmw"].get("state") == "wolna"),
        "ours_free": sum(1 for r in rows if r["ours"].get("state") == "wolna"),
        "same_state": sum(1 for r in rows if r["same_state"]),
        "prediction_matches_openmw": sum(1 for r in rows if r.get("prediction_matches_openmw")),
        "max_abs_dz": max((abs(r["dz"]) for r in rows if r["dz"] is not None), default=None)}}


def run_from_record_run(run_dir: Path, plan: dict, req: dict, timeout: float = 900.0) -> dict:
    (run_dir / "progress.json").write_text(json.dumps({"running": True, "kind": "place"}), encoding="utf-8")
    plan = prepare_from_plan(plan, req)
    res = run(plan, timeout)
    (run_dir / "place_engine.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    try:                                          # przewidywanie walidatora dla tych samych punktów
        from . import placement
        from .environment import load_env
        sc = placement.scene_for_profile(load_env(), plan["profile"])
        pred = {p["id"]: placement.check_point(sc, p["pos"], p.get("cell", "")) for p in req["points"]}
        (run_dir / "place_predicted.json").write_text(json.dumps(pred, ensure_ascii=False, indent=1), encoding="utf-8")
    except Exception as e:  # noqa: BLE001
        (run_dir / "place_predicted.json").write_text(json.dumps({"error": str(e)}), encoding="utf-8")
    (run_dir / "progress.json").write_text(json.dumps({"running": False, "status": res["status"]}), encoding="utf-8")
    return res


def pending_request(run_dir: Path):
    """Żądanie czekające w <projekt>/Raporty/mcp/place/pending/request.json (przebieg rekordów)."""
    try:
        root = Path(run_dir).resolve().parents[3]
    except IndexError:
        return None
    f = root / "Raporty/mcp/place/pending/request.json"
    if not f.is_file():
        return None
    req = json.loads(f.read_text(encoding="utf-8"))
    f.rename(Path(run_dir) / "place_pending_used.json")
    return req

if __name__ == "__main__":
    import sys
    if sys.argv[1] == "compare":
        rd = Path(sys.argv[2])
        req = json.loads((rd / "official-ref/place_request.json").read_text(encoding="utf-8"))
        eng = json.loads((rd / "place_engine.json").read_text(encoding="utf-8"))["points"]
        ours = json.loads(Path(sys.argv[3]).read_text(encoding="utf-8"))["points"]
        pred_f = rd / "place_predicted.json"
        pred = json.loads(pred_f.read_text(encoding="utf-8")) if pred_f.is_file() else None
        rep = compare(req, eng, ours, pred if pred and "error" not in pred else None)
        (rd / "place_compare.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
        print(json.dumps(rep["summary"], ensure_ascii=False))
