#!/usr/bin/env python3
"""Etap 11B: porównanie zachowania API Lua w oryginalnym OpenMW 0.51 i w OpenMWGodot na tych samych danych.

Dane: samodzielna wtyczka syntetyczna mwg_luacmp.esm (converter/mwconv/synthetic_lua.py: write_luacmp – rasa,
klasa, gracz, frakcja, przedmioty, NPC, wnętrze „Lua Test Hall”; GMST z wartościami domyślnymi OpenMW-CS) – bez
zasobów gry, więc przebieg działa w chmurze i na komputerze użytkownika. Mody: katalogi z .omwscripts (bez zmian).
Sonda: skrypt GLOBAL (tools/lua_compare/probes/*.lua) – wiersze „RLF_LUA <rodzaj> <json>”, na końcu
„RLF_LUA DONE” i core.quit(). Ta sama sonda działa w obu silnikach.

  prepare --work DIR --openmw-src SRC         dane syntetyczne + konwersja dla portu (DIR/data, DIR/port)
  omw     --work DIR --case C --omw OMWDIR    OpenMW (oficjalne wydanie Linux) na Xvfb – bez fokusu i wejścia
  godot   --work DIR --case C --godot BIN     OpenMWGodot (main.tscn, Xvfb)
  diff    --work DIR --case C                 porównanie wyników i dziennika (log_contains / log_absent)
  all     … wszystkie kroki

Wynik: DIR/<przypadek>.omw.json, .godot.json, .diff.json; kod wyjścia diff/all: 0 – zgodne, 1 – różnice.
Uruchomienie przez MCP: tools/MCP-openMW (openmw_mcp.luacmp – oczekujące żądanie przebiegu rekordów).
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HERE = ROOT / "tools" / "lua_compare"
CELL = "Lua Test Hall"
CONTENT = "mwg_luacmp.esm"


def _case(path: str) -> dict:
    p = Path(path)
    if not p.is_file():
        p = HERE / "cases" / (path if path.endswith(".json") else path + ".json")
    c = json.loads(p.read_text(encoding="utf-8"))
    mods_root = os.environ.get("MODS", str(Path.home() / "e11mods"))
    for m in c.get("mods", []):
        m["dir"] = m["dir"].replace("$MODS", mods_root)
    if c.get("gmst_plugin"):
        c["gmst_plugin"]["src"] = c["gmst_plugin"]["src"].replace("$MODS", mods_root)
    return c


def prepare_case(work: Path, case: dict, openmw_src: Path) -> Path:
    """GMST z wtyczki moda (master Morrowind.esm) przepisane na wtyczkę świata porównania (master mwg_luacmp.esm),
    osobna konwersja portu DIR/port_<przypadek>. Bez wtyczki – wspólne DIR/port."""
    g = case.get("gmst_plugin")
    if not g:
        return work / "port"
    sys.path.insert(0, str(ROOT / "converter"))
    from mwconv.synthetic_lua import write_plugin_gmsts
    write_plugin_gmsts(Path(g["src"]), work / "data" / g["name"], master=CONTENT,
                       default_gmsts=openmw_src / "apps/opencs/model/world/defaultgmsts.cpp")
    out = work / f"port_{case['name']}"
    r = subprocess.run([sys.executable, "-m", "mwconv", "convert", "--data", str(work / "data"), "--content", CONTENT,
                        "--content", g["name"], "--cell", CELL, "--out", str(out)], cwd=ROOT / "converter",
                       capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("konwersja: " + r.stderr[-2000:])
    return out


def _probe_dir(work: Path, case: dict) -> Path:
    d = work / f"probe_{case['name']}"
    (d / "scripts" / "rlfprobe").mkdir(parents=True, exist_ok=True)
    shutil.copy2(HERE / "probes" / case["probe"], d / "scripts" / "rlfprobe" / "global.lua")
    lines = "GLOBAL: scripts/rlfprobe/global.lua\n"
    if case.get("probe_player"):           # sonda gracza (statystyki self, input, ui …)
        shutil.copy2(HERE / "probes" / case["probe_player"], d / "scripts" / "rlfprobe" / "player.lua")
        lines += "PLAYER: scripts/rlfprobe/player.lua\n"
    (d / "rlfprobe.omwscripts").write_text(lines, encoding="utf-8")
    return d


def prepare(work: Path, openmw_src: Path) -> None:
    sys.path.insert(0, str(ROOT / "converter"))
    from mwconv.synthetic_lua import write_luacmp
    data = work / "data"
    data.mkdir(parents=True, exist_ok=True)
    write_luacmp(data, openmw_src / "apps/opencs/model/world/defaultgmsts.cpp")
    out = work / "port"
    r = subprocess.run([sys.executable, "-m", "mwconv", "convert", "--data", str(data), "--content", CONTENT,
                        "--cell", CELL, "--out", str(out)], cwd=ROOT / "converter", capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("konwersja: " + r.stderr[-2000:])
    print("prepare: gotowe", data, out)


def _xvfb(display: int):
    Path(f"/tmp/.X{display}-lock").unlink(missing_ok=True)
    p = subprocess.Popen(["Xvfb", f":{display}", "-screen", "0", "1024x768x24", "+extension", "GLX", "-nolisten", "tcp"],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(2)
    return p


def _shots(log: Path, display: int, prefix: Path, taken: set) -> None:
    """Wiersz sondy „RLF_SHOT <nazwa>” → zrzut ekranu Xvfb (ImageMagick import) DIR/<przypadek>.<silnik>.<nazwa>.png
    – porównanie wyglądu okien modów (oceniane wzrokowo; dane bez zasobów gry, więc bez tekstur Bethesdy)."""
    if not log.is_file():
        return
    for m in re.finditer(r"RLF_SHOT (\w+)", log.read_text(errors="replace")):
        name = m.group(1)
        if name in taken:
            continue
        taken.add(name)
        time.sleep(0.3)
        subprocess.run(["import", "-display", f":{display}", "-window", "root", f"{prefix}.{name}.png"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30, check=False)


def _wait(proc, log: Path, timeout: float, done_marker: str, display: int = 0, shot_prefix: Path | None = None) -> str:
    end = time.time() + timeout
    taken: set = set()
    while time.time() < end:
        if shot_prefix is not None:
            _shots(log, display, shot_prefix, taken)
        if proc.poll() is not None:
            if log.is_file() and done_marker in log.read_text(errors="replace"):
                return "done"            # core.quit() po wierszu DONE
            return f"exited ({proc.returncode})"
        if log.is_file() and done_marker in log.read_text(errors="replace"):
            time.sleep(1.0)
            return "done"
        time.sleep(0.5)
    return "timeout"


def parse(text: str) -> dict:
    res = {"actors": {}, "records": []}
    for line in text.splitlines():
        if "RLF_LUA " not in line or "RLF_LUA DONE" in line:
            continue
        kind, _, body = line.split("RLF_LUA ", 1)[1].partition(" ")
        try:
            d = json.loads(body)
        except ValueError:
            continue
        if kind == "actor":
            res["actors"][d.get("recordId", "?")] = d
        else:
            res["records"].append({"kind": kind, "data": d})
    return res


def run_omw(work: Path, case: dict, omw: Path, display: int, timeout: float) -> dict:
    probe = _probe_dir(work, case)
    cfg = work / f"omw_{case['name']}"
    shutil.rmtree(cfg, ignore_errors=True)
    (cfg / "openmw").mkdir(parents=True)
    lines = [f'data="{work / "data"}"']
    for m in case.get("mods", []):
        lines.append(f'data="{m["dir"]}"')
    lines.append(f'data="{probe}"')
    lines.append(f"content={CONTENT}")
    if case.get("gmst_plugin"):
        lines.append(f"content={case['gmst_plugin']['name']}")
    for m in case.get("mods", []):
        lines.append(f"content={m['omwscripts']}")
    lines.append("content=rlfprobe.omwscripts")
    (cfg / "openmw" / "openmw.cfg").write_text("\n".join(lines) + "\n", encoding="utf-8")
    (cfg / "openmw" / "settings.cfg").write_text("[Video]\nresolution x = 800\nresolution y = 600\nwindow mode = 2\n",
                                                 encoding="utf-8")
    env = dict(os.environ, DISPLAY=f":{display}", XDG_CONFIG_HOME=str(cfg), XDG_DATA_HOME=str(cfg / "data"),
               XDG_RUNTIME_DIR=str(cfg / "run"))
    (cfg / "run").mkdir(mode=0o700, exist_ok=True)
    rel = omw / "openmw-0.51.0-Linux-64Bit"
    if (rel / "ld-omw").is_file():          # tools/openmw-xvfb/setup.sh: nowsze glibc/libstdc++ (Ubuntu 22.04)
        gl = omw / "glibc/usr/lib/x86_64-linux-gnu"
        cmd = [str(rel / "ld-omw"), "--library-path",
               f"{gl}:{omw}/stdcxx/usr/lib/x86_64-linux-gnu:{rel}/lib:/usr/lib/x86_64-linux-gnu:/lib/x86_64-linux-gnu",
               str(rel / "openmw.x86_64")]
    else:
        env["LD_LIBRARY_PATH"] = str(rel / "lib")
        cmd = [str(rel / "openmw.x86_64")]
    cmd += ["--skip-menu", "--start", CELL, "--no-sound"]
    log = work / f"{case['name']}.omw.log"
    x = _xvfb(display)
    try:
        with open(log, "w") as out:
            p = subprocess.Popen(cmd, cwd=rel, env=env, stdout=out, stderr=subprocess.STDOUT)
            status = _wait(p, log, timeout, "RLF_LUA DONE", display, work / f"{case['name']}.omw")
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(10)
                except subprocess.TimeoutExpired:
                    p.kill()
    finally:
        x.kill()
    text = log.read_text(errors="replace")
    res = {"engine": "openmw-0.51.0", "status": status, **parse(text)}
    (work / f"{case['name']}.omw.json").write_text(json.dumps(res, indent=1, ensure_ascii=False), encoding="utf-8")
    return res


def run_godot(work: Path, case: dict, godot: str, display: int, timeout: float, port: Path | None = None) -> dict:
    probe = _probe_dir(work, case)
    port = port or work / "port"
    dirs = [m["dir"] for m in case.get("mods", [])] + [str(probe)]
    files = [str(Path(m["dir"]) / m["omwscripts"]) for m in case.get("mods", [])] + [str(probe / "rlfprobe.omwscripts")]
    proj = work / f"godot_proj_{case['name']}"
    shutil.rmtree(proj, ignore_errors=True)
    cmd = [godot, "--path", str(ROOT / "godot"), "--resolution", "800x600", "--position", "0,0", "--", f"--data={port}", f"--project={proj}",
           f"--cell={CELL}", f"--lua-data={';'.join(dirs)}", f"--lua-scripts={';'.join(files)}", "--seed=1"]
    if case.get("builtin"):                # wbudowane skrypty OpenMW (lista dozwolonych portu) – OpenMW ma je zawsze
        cmd.append("--lua-builtin=1")
    log = work / f"{case['name']}.godot.log"
    x = _xvfb(display)
    try:
        with open(log, "w") as out:
            p = subprocess.Popen(cmd, env=dict(os.environ, DISPLAY=f":{display}"), stdout=out, stderr=subprocess.STDOUT)
            status = _wait(p, log, timeout, "RLF_LUA DONE", display, work / f"{case['name']}.godot")
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(10)
                except subprocess.TimeoutExpired:
                    p.kill()
    finally:
        x.kill()
    text = log.read_text(errors="replace")
    res = {"engine": "openmwgodot", "status": status, **parse(text)}
    (work / f"{case['name']}.godot.json").write_text(json.dumps(res, indent=1, ensure_ascii=False), encoding="utf-8")
    return res


def diff(work: Path, case: dict) -> dict:
    a = json.loads((work / f"{case['name']}.omw.json").read_text(encoding="utf-8"))
    b = json.loads((work / f"{case['name']}.godot.json").read_text(encoding="utf-8"))
    diffs = []
    for rid in sorted(set(a["actors"]) | set(b["actors"])):
        x, y = a["actors"].get(rid), b["actors"].get(rid)
        if x is None or y is None:
            diffs.append({"actor": rid, "missing_in": "openmw" if x is None else "openmwgodot"})
            continue
        for k in sorted(set(x) | set(y)):
            if x.get(k) != y.get(k):
                diffs.append({"actor": rid, "field": k, "openmw": x.get(k), "openmwgodot": y.get(k)})
    # rekordy sond: porównanie po rodzaju (kolejność wierszy sond GLOBAL/PLAYER może się przeplatać inaczej)
    ra = {r["kind"]: r["data"] for r in a.get("records", [])}
    rb = {r["kind"]: r["data"] for r in b.get("records", [])}
    for k in sorted(set(ra) | set(rb)):
        if ra.get(k) != rb.get(k):
            diffs.append({"record": k, "openmw": ra.get(k), "openmwgodot": rb.get(k)})
    logs = {e: (work / f"{case['name']}.{e}.log").read_text(errors="replace") for e in ("omw", "godot")}
    for s in case.get("log_contains", []):
        for e, t in logs.items():
            if s not in t:
                diffs.append({"log": e, "missing": s})
    for s in case.get("log_absent", []):
        for e, t in logs.items():
            if s in t:
                diffs.append({"log": e, "unexpected": s})
    rep = {"case": case["name"], "status": {"openmw": a["status"], "openmwgodot": b["status"]},
           "actors": len(a["actors"]), "differences": diffs, "match": not diffs and a["status"] == "done"
           and b["status"] == "done"}
    (work / f"{case['name']}.diff.json").write_text(json.dumps(rep, indent=1, ensure_ascii=False), encoding="utf-8")
    return rep


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["prepare", "omw", "godot", "diff", "all"])
    ap.add_argument("--work", required=True)
    ap.add_argument("--case", default="mta_equipment")
    ap.add_argument("--openmw-src", default=str(ROOT / "gdextension_lua/third_party/openmw"))
    ap.add_argument("--omw", default=os.environ.get("OMW", "/tmp/omwx"))
    ap.add_argument("--godot", default=os.environ.get("GODOT", str(ROOT / "Godot_v4.8-stable_linux.x86_64")))
    ap.add_argument("--display", type=int, default=81)
    ap.add_argument("--timeout", type=float, default=150.0)
    a = ap.parse_args()
    work = Path(a.work)
    work.mkdir(parents=True, exist_ok=True)
    if a.cmd in ("prepare", "all"):
        prepare(work, Path(a.openmw_src))
        if a.cmd == "prepare":
            return 0
    case = _case(a.case)
    timeout = max(a.timeout, float(case.get("timeout", 0)))
    port = work / "port"
    if a.cmd in ("omw", "godot", "all"):
        port = prepare_case(work, case, Path(a.openmw_src))
    if a.cmd in ("omw", "all"):
        r = run_omw(work, case, Path(a.omw), a.display, timeout)
        print("openmw:", r["status"], len(r["actors"]), "aktorów")
    if a.cmd in ("godot", "all"):
        r = run_godot(work, case, a.godot, a.display + 1, timeout, port)
        print("openmwgodot:", r["status"], len(r["actors"]), "aktorów")
    if a.cmd in ("diff", "all"):
        rep = diff(work, case)
        print(json.dumps(rep, indent=1, ensure_ascii=False)[:4000])
        return 0 if rep["match"] else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
