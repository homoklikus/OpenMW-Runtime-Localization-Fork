"""Broń i czary w pierwszej osobie (etap 10): OpenMW 0.51 (skrypt Lua rlf_fp) i OpenMWGodot
(godot/tools/fp_compare.gd) wykonują te same scenariusze z tej samej, sprawdzonej pozycji (placement.gate):
dobycie broni, zamach do „<typ> max attack”, puszczenie („<typ> hit” / „shoot release”), schowanie; czar –
gotowość, rzut („<zasięg> release”), lot pocisku. Zrzuty w klatkach kluczy tekstowych (czas symulacji zatrzymany
w obu silnikach), dziennik kluczy (grupa, klucz, czas animacji) i stanu co 0,1 s.

Bez przejmowania wejścia: OpenMW – okno bez aktywowania (F12 wprost do okna, `grab cursor = false`), sterowanie
gracza z Lua (self.controls); Godot – `--no-focus=1`, sterowanie z kodu narzędzia.

Uruchomienie bez restartu serwera MCP: `Raporty/mcp/fp/pending/request.json` + `openmw_record_compare_start`.
Żądanie: {"cell": "", "pos": [x, y, z], "yaw": rad, "pitch": rad (> 0 w dół), "hour": 12, "weather": "Clear",
          "resolution": [3440, 1440], "fov": 60, "godot_profile": "openmwgodot",
          "scenarios": [{"id": "1h", "kind": "weapon", "weapon": "iron dagger", "ammo": null,
                         "shots": [{"id": "drawn", "key": "equip stop"}, {"id": "windup", "key": "chop max attack"},
                                   {"id": "hit", "key": "chop hit"}, {"id": "holstered", "key": "unequip stop"}]},
                        {"id": "fireball", "kind": "spell", "spell": "fireball",
                         "shots": [{"id": "release", "key": "target release"},
                                   {"id": "bolt", "key": "target release", "delay": 0.25}]}]}
"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import time
from pathlib import Path

from . import capture, profiles
from .aicmp import _lua

LUA_DIR = capture.LUA_DIR
READY = "RLF_FP READY "
DONE = "RLF_FP DONE"
_CONT = re.compile(r"(?:\r?\n)?\[\d\d:\d\d:\d\d\.\d+ \*\] ")


def prepare_from_plan(plan: dict, req: dict) -> dict:
    base = Path(plan["run_dir"])
    data, cfg = base / "data", base / "cfg"
    (data / "scripts/rlf_fp").mkdir(parents=True, exist_ok=True)
    shutil.copy2(LUA_DIR / "rlf_fp.omwscripts", data / "rlf_fp.omwscripts")
    for n in ("global.lua", "player.lua"):
        shutil.copy2(LUA_DIR / "scripts/rlf_fp" / n, data / "scripts/rlf_fp" / n)
    lreq = {k: v for k, v in req.items() if k not in ("start_cell", "resolution", "godot_profile", "expect",
                                                    "port_settings", "ref_profile")}
    (data / "scripts/rlf_fp/request.lua").write_text("return " + _lua(lreq) + "\n", encoding="utf-8")
    (base / "fp_request.json").write_text(json.dumps(req, ensure_ascii=False, indent=1), encoding="utf-8")
    (cfg / "openmw.cfg").write_text(f'data="{data}"\ncontent=rlf_fp.omwscripts\n', encoding="utf-8")
    opts = {"resolution": req.get("resolution") or [1920, 1080]}
    sets = capture._options_settings(opts)
    sets.setdefault("Camera", {})["field of view"] = str(req.get("fov", 60))
    capture._write_settings(cfg / "settings.cfg", sets)
    plan = dict(plan)
    shots = base / "userdata/screenshots"
    shots.mkdir(parents=True, exist_ok=True)
    plan["screenshots"] = str(shots)
    start = req.get("start_cell")
    if start:
        plan["cmd"] = [f"--start={start}" if str(c).startswith("--start=") else c for c in plan["cmd"]]
    return plan


def parse_text(text: str, prefix: str = "RLF_FP") -> dict:
    """Wiersze KEY/STATE (JSON) z dziennika silnika lub portu."""
    text = _CONT.sub("", text)
    keys, states = [], []
    for m in re.finditer(prefix + r" (KEY|STATE) (\{[^\n]*\})", text):
        try:
            row = json.loads(m.group(2))
        except json.JSONDecodeError:
            continue
        (keys if m.group(1) == "KEY" else states).append(row)
    return {"keys": keys, "states": states}


def run_openmw(plan: dict, timeout: float = 600.0, popen=subprocess.Popen, grabber=capture.grab,
               window_finder=capture.find_window) -> dict:
    log = Path(plan["log"])
    log.unlink(missing_ok=True)
    base = Path(plan["run_dir"])
    outf = open(base / "stdout.log", "w", encoding="utf-8")
    capture.write_x11_diag(base)
    proc = popen(plan["cmd"], cwd=plan["cwd"], env=capture.engine_env(plan["env"]), stdout=outf,
                 stderr=subprocess.STDOUT)
    shots, seen, window, status = [], 0, None, "timeout"
    end = time.time() + timeout
    try:
        while time.time() < end:
            if log.is_file():
                lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
                for line in lines[seen:]:
                    if READY in line:
                        sid = line.split(READY, 1)[1].strip()
                        window = window or window_finder()
                        dest = base / f"shot-{sid}.png"
                        method = grabber(window, Path(plan["screenshots"]), dest, no_focus=True)
                        shots.append({"id": sid, "file": str(dest) if dest.is_file() else None, "method": method})
                    elif DONE in line:
                        status = "done"
                seen = len(lines)
            if status == "done" or proc.poll() is not None:
                if status != "done":
                    status = f"process exited ({proc.returncode})"
                break
            time.sleep(0.1)
    finally:
        if proc.poll() is None:
            try:
                proc.wait(timeout=15)
            except subprocess.TimeoutExpired:
                proc.terminate()
        outf.close()
    text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
    res = parse_text(text)
    errors = [l for l in text.splitlines() if "RLF_FP WARN" in l or "Lua error" in l or " E] " in l][:30]
    return {"status": status, "shots": shots, "errors": errors, **res}


def godot_command(env, profile: str, req_file: Path, out: Path, settings: Path) -> list:
    prof = env.cfg["profiles"][profile]
    paths = {k: str(env.p(v)) for k, v in prof.get("paths", {}).items()}
    return [paths["godot"], "--path", paths["project"], "-s", "res://tools/fp_compare.gd", "--",
            f"--data={paths['data']}", f"--settings={settings}", f"--request={req_file}", f"--out={out}",
            "--no-focus=1"]


def run_godot(env, req: dict, run_dir: Path, timeout: float = 600.0) -> dict:
    profile = req.get("godot_profile", "openmwgodot")
    out = run_dir / profile
    out.mkdir(parents=True, exist_ok=True)
    rf = out / "fp_request.json"
    rf.write_text(json.dumps(req, ensure_ascii=False, indent=1), encoding="utf-8")
    res = req.get("resolution") or [1920, 1080]
    sets = {"window_mode": "windowed", "resolution": f"{int(res[0])}x{int(res[1])}", "vsync": False,
            "scale_3d": 1.0, "shadows": "medium", "load_radius": 1, "view_distance": 468.2, "distant_terrain": True,
            "water": True, "grass": True, "sound": False}
    sets.update(profiles.port_render_settings(env, req.get("ref_profile", "official-ref")))   # jak profil OpenMW
    sets.update(req.get("port_settings") or {})
    sf = out / "settings.json"
    sf.write_text(json.dumps(sets), encoding="utf-8")
    cmd = godot_command(env, profile, rf, out, sf)
    with open(out / "stdout.log", "w", encoding="utf-8") as log:
        log.write("$ " + " ".join(cmd) + "\n")
        log.flush()
        try:
            # środowisko X11 jak przy zrzutach (capture.engine_env): bez niego Godot przechodził na Waylanda – okno
            # mogło przejąć fokus, a zasłonięte przestawało rysować (zawieszenie na frame_post_draw, 2026-12-15)
            code = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT, timeout=timeout,
                                  env=capture.engine_env({})).returncode
            status = "done" if code == 0 else f"process exited ({code})"
        except subprocess.TimeoutExpired:
            status = "timeout"
    text = (out / "stdout.log").read_text(encoding="utf-8", errors="replace")
    shots = [{"id": m.group(1), "file": str(out / f"shot-{m.group(1)}.png")}
             for m in re.finditer(r"MWGODOT_FP READY (\S+)", text)]
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l or "warn:" in l][:30]
    return {"status": status, "shots": shots, "errors": errors, **parse_text(text, "MWGODOT_FP")}


def _events(rows: list, sc: str) -> dict:
    """Pierwsze wystąpienie każdego klucza scenariusza: czas od początku scenariusza i czas animacji.
    Zdarzenia obce (foreign – linia klucza wieloliniowego wywołana przez inną grupę, rlf_fp) pomijane."""
    out = {}
    for r in rows:
        if r.get("foreign"):
            continue
        kt = r.get("ktime", -1)
        if kt is not None and kt >= 0 and not (kt - 0.02 <= r.get("time", -1) <= kt + 0.25):
            continue                    # klucz odpalony przez inną grupę (czas grupy daleko od pozycji klucza)
        if r.get("sc") == sc and r["key"] not in out:
            out[r["key"]] = {"t": r["t"], "group": r["group"], "time": r["time"]}
    return out


def compare(req: dict, eng: dict, ours: dict) -> dict:
    """Klucze tekstowe: obecność, grupa, czas animacji (klatka zdarzenia) i czas od startu scenariusza;
    zrzuty: obie strony mają plik. Ocena obrazu – arkusze obok siebie (sheets())."""
    rows = []
    for sc in req["scenarios"]:
        a, b = _events(eng.get("keys", []), sc["id"]), _events(ours.get("keys", []), sc["id"])
        keys = []
        for k in sorted(set(a) | set(b), key=lambda k: (a.get(k) or b.get(k))["t"]):
            ka, kb = a.get(k), b.get(k)
            keys.append({"key": k, "openmw": ka, "ours": kb,
                         "anim_dt": None if not (ka and kb) else round(kb["time"] - ka["time"], 3),
                         "same_group": bool(ka and kb and ka["group"].lower() == kb["group"].lower())})
        sa = {s["id"] for s in eng.get("shots", []) if s.get("file")}
        sb = {s["id"] for s in ours.get("shots", []) if s.get("file")}
        shots = [{"id": f"{sc['id']}-{s['id']}", "openmw": f"{sc['id']}-{s['id']}" in sa,
                  "ours": f"{sc['id']}-{s['id']}" in sb} for s in sc.get("shots", [])]
        both = [k for k in keys if k["openmw"] and k["ours"]]
        rows.append({"id": sc["id"], "keys": keys, "shots": shots,
                     "summary": {"keys_openmw": len(a), "keys_ours": len(b), "keys_both": len(both),
                                 "only_openmw": [k["key"] for k in keys if k["openmw"] and not k["ours"]],
                                 "only_ours": [k["key"] for k in keys if k["ours"] and not k["openmw"]],
                                 "max_abs_anim_dt": max((abs(k["anim_dt"]) for k in both), default=None),
                                 "shots_both": sum(1 for s in shots if s["openmw"] and s["ours"])}})
    return {"scenarios": rows}


def sheets(run_dir: Path, req: dict, eng_dir: Path, ours_dir: Path, out: Path, width: int = 1100) -> list:
    """Arkusze porównawcze (OpenMW nad portem) – zostają lokalnie, obok wyników przebiegu."""
    try:
        from PIL import Image
    except ImportError:
        return []
    made = []
    bad_geometry = []
    for sc in req["scenarios"]:
        for s in sc.get("shots", []):
            sid = f"{sc['id']}-{s['id']}"
            fa, fb = eng_dir / f"shot-{sid}.png", ours_dir / f"shot-{sid}.png"
            if not (fa.is_file() and fb.is_file()):
                continue
            a, b = Image.open(fa).convert("RGB"), Image.open(fb).convert("RGB")
            from .capture import geometry_check
            geom = geometry_check({"openmw": a.size, "ours": b.size}, req.get("resolution") or [1920, 1080])
            if not geom["ok"]:
                bad_geometry.append({"shot": sid, "problems": geom["problems"]})
            h = int(width * a.size[1] / a.size[0])
            c = Image.new("RGB", (width, 2 * h + 4), (255, 0, 0))
            c.paste(a.resize((width, h)), (0, 0))
            c.paste(b.resize((width, h)), (0, h + 4))
            dest = out / f"compare-{sid}.jpg"
            c.save(dest, quality=88)
            made.append(str(dest))
    if bad_geometry:                      # ujęcia nieporównywalne (inny rozmiar okna) – w raporcie, nie po cichu
        (out / "geometry_problems.json").write_text(json.dumps(bad_geometry, ensure_ascii=False, indent=1),
                                                    encoding="utf-8")
    return made


def run_from_record_run(run_dir: Path, plan: dict, req: dict, timeout: float = 900.0) -> dict:
    from .environment import load_env
    (run_dir / "progress.json").write_text(json.dumps({"running": True, "kind": "fp"}), encoding="utf-8")
    plan = prepare_from_plan(plan, req)
    eng = run_openmw(plan, timeout)
    (run_dir / "fp_engine.json").write_text(json.dumps(eng, ensure_ascii=False, indent=1), encoding="utf-8")
    (run_dir / "progress.json").write_text(json.dumps({"running": True, "kind": "fp", "engine": "godot"}),
                                           encoding="utf-8")
    # ustawienia portu z profilu OpenMW, który faktycznie uruchomiono (wcześniej zawsze official-ref)
    req = {**req, "ref_profile": req.get("ref_profile") or plan.get("profile") or "official-ref"}
    ours = run_godot(load_env(), req, run_dir, timeout)
    (run_dir / "fp_godot.json").write_text(json.dumps(ours, ensure_ascii=False, indent=1), encoding="utf-8")
    rep = compare(req, eng, ours)
    rep.update(status={"openmw": eng["status"], "ours": ours["status"]},
               errors={"openmw": eng["errors"], "ours": ours["errors"]},
               sheets=sheets(run_dir, req, Path(plan["run_dir"]), run_dir / req.get("godot_profile", "openmwgodot"),
                             run_dir))
    gp = run_dir / "geometry_problems.json"
    if gp.is_file():
        rep["geometry_problems"] = json.loads(gp.read_text(encoding="utf-8"))
    (run_dir / "report.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
    (run_dir / "progress.json").write_text(json.dumps({"running": False, "status": rep["status"]}), encoding="utf-8")
    return rep


def pending_request(run_dir: Path):
    """Żądanie czekające w <projekt>/Raporty/mcp/fp/pending/request.json (przebieg rekordów)."""
    try:
        root = Path(run_dir).resolve().parents[3]
    except IndexError:
        return None
    f = root / "Raporty/mcp/fp/pending/request.json"
    if not f.is_file():
        return None
    req = json.loads(f.read_text(encoding="utf-8"))
    f.rename(Path(run_dir) / "fp_pending_used.json")
    return req
