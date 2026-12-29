#!/usr/bin/env python3
"""Etap 11B: porównanie zachowania API Lua w oryginalnym OpenMW 0.52 i w OpenMWGodot na tych samych danych.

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
import socket
import signal
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HERE = ROOT / "tools" / "lua_compare"
CELL = "Lua Test Hall"
ANNEX = "Lua Test Annex"     # niewczytana komórka – cel drzwi z teleportem (types.Door.destCell)
FIELD_GRID = "5,6"           # nazwana komórka zewnętrzna „Lua Test Field”
CONTENT = "mwg_luacmp.esm"


PORT_BASE: list = []         # --port-base: dane portu są nakładką profilu z modami (argument gry --base=…)


def _case(path: str) -> dict:
    p = Path(path)
    if not p.is_file():
        p = HERE / "cases" / (path if path.endswith(".json") else path + ".json")
    c = json.loads(p.read_text(encoding="utf-8"))
    mods_root = os.environ.get("MODS", str(Path.home() / "e11mods"))
    for m in c.get("mods", []):
        m["dir"] = m["dir"].replace("$MODS", mods_root).replace("$TRMODS", os.environ.get("TRMODS", mods_root)).replace("$TESTDATA", str(ROOT / "godot" / "tests" / "data"))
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
                        "--content", g["name"], "--cell", CELL, "--cell", ANNEX, "--grid", FIELD_GRID, "--out", str(out)], cwd=ROOT / "converter",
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
    if case.get("probe_custom"):           # sonda lokalna dołączana przez sondę globalną (obj:addScript)
        shutil.copy2(HERE / "probes" / case["probe_custom"], d / "scripts" / "rlfprobe" / "custom.lua")
        lines += "CUSTOM: scripts/rlfprobe/custom.lua\n"
    if case.get("probe_menu"):             # sonda MENU (openmw.menu)
        shutil.copy2(HERE / "probes" / case["probe_menu"], d / "scripts" / "rlfprobe" / "menu.lua")
        lines += "MENU: scripts/rlfprobe/menu.lua\n"
    if case.get("probe_load"):             # sonda LOAD (openmw.content)
        shutil.copy2(HERE / "probes" / case["probe_load"], d / "scripts" / "rlfprobe" / "load.lua")
        lines += "LOAD: scripts/rlfprobe/load.lua\n"
    for f in (d / "scripts" / "rlfprobe").glob("*.lua") if case.get("probe_vars") else []:     # @NAZWA@ → wartość
        t = f.read_text(encoding="utf-8")
        for k, v in case["probe_vars"].items():
            t = t.replace(f"@{k}@", str(v))
        f.write_text(t, encoding="utf-8")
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
                        "--cell", CELL, "--cell", ANNEX, "--grid", FIELD_GRID, "--out", str(out)], cwd=ROOT / "converter", capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("konwersja: " + r.stderr[-2000:])
    print("prepare: gotowe", data, out)


def _xvfb(display: int):
    Path(f"/tmp/.X{display}-lock").unlink(missing_ok=True)
    sock = Path(f"/tmp/.X11-unix/X{display}")
    if sock.is_symlink():                     # pozostałość poprzedniego przebiegu (zamiennik Xvfb) – gasnący serwer
        sock.unlink()
    # serwer poprzedniego etapu może jeszcze gasnąć i przyjmować połączenia – poczekaj, aż przestanie, inaczej gra
    # dostałaby ekran, który znika w trakcie jej startu
    for _ in range(100):
        with socket.socket(socket.AF_UNIX) as c:
            if c.connect_ex(str(sock)) != 0:
                break
        time.sleep(0.1)
    else:
        raise SystemExit(f"ekran :{display} zajęty przez inny serwer X – zakończ go albo podaj inny --display")
    p = subprocess.Popen(["Xvfb", f":{display}", "-screen", "0", "1024x768x24", "+extension", "GLX", "-nolisten", "tcp", "-noreset"],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    # -noreset: bez tego Xvfb po rozłączeniu próbnego połączenia resetuje się, a gra startująca w tej chwili nie ma ekranu
    # czekaj, aż ekran przyjmuje połączenia: bez ekranu Godot przełącza się po cichu na inny sterownik i inne tempo klatek
    end = time.time() + 60
    while time.time() < end and p.poll() is None:
        with socket.socket(socket.AF_UNIX) as c:
            try:
                c.connect(f"/tmp/.X11-unix/X{display}")
                return p
            except OSError:
                time.sleep(0.2)
    p.terminate()
    raise SystemExit(f"Xvfb :{display} nie wystartował")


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


def _input(log: Path, display: int, state: dict) -> None:
    """Wiersze sondy „RLF_INPUT <polecenie xdotool>” → zdarzenia XTEST na ekranie Xvfb porównania (nigdy na ekranie
    użytkownika). „@x,y” w poleceniu mousemove – położenie względem okna silnika."""
    if not log.is_file():
        return
    env = dict(os.environ, DISPLAY=f":{display}")
    lines = re.findall(r"RLF_INPUT ([^\r\n]+)", log.read_text(errors="replace"))
    for cmd in lines[state.get("n", 0):]:
        state["n"] = state.get("n", 0) + 1
        if "win" not in state:
            ids = subprocess.run(["xdotool", "search", "--onlyvisible", "--name", ".+"], env=env, capture_output=True,
                                 text=True, timeout=20).stdout.split()
            best = (0, None, 0, 0)
            for w in ids:
                g = subprocess.run(["xdotool", "getwindowgeometry", "--shell", w], env=env, capture_output=True, text=True).stdout
                v = dict(x.split("=", 1) for x in g.split() if "=" in x)
                area = int(v.get("WIDTH", 0)) * int(v.get("HEIGHT", 0))
                if area > best[0]:
                    best = (area, w, int(v["X"]), int(v["Y"]))
            state["win"] = best
            if best[1]:
                subprocess.run(["xdotool", "windowfocus", best[1]], env=env, capture_output=True)
                time.sleep(0.3)
        cmd = re.sub(r"@(\d+),(\d+)", lambda m: f"{int(m[1]) + state['win'][2]} {int(m[2]) + state['win'][3]}", cmd)
        subprocess.run(["xdotool", *cmd.split()], env=env, capture_output=True, timeout=20, check=False)


def _has_marker(log: Path, marker: str) -> bool:
    """Znacznik końca jako całe słowo: „RLF_LUA DONE” nie może pasować do „RLF_LUA DONE_G” sondy globalnej
    (wcześniej koniec był ogłaszany przed wypisaniem wyników sondy gracza – wyniki niepełne przy obciążeniu)."""
    return log.is_file() and re.search(re.escape(marker) + r"(?![\w])", log.read_text(errors="replace")) is not None


def _wait(proc, log: Path, timeout: float, done_marker: str, display: int = 0, shot_prefix: Path | None = None) -> str:
    end = time.time() + timeout
    taken: set = set()
    keys: dict = {}
    # MWGODOT_STALL_DUMP=s: dziennik Godota bez zmian przez s sekund – SIGSEGV, żeby obsługa awarii wypisała stos GDScript
    stall = float(os.environ.get("MWGODOT_STALL_DUMP", 0)) if log.name.endswith(".godot.log") else 0.0
    size, grew = -1, time.time()
    while time.time() < end:
        if stall:
            n = log.stat().st_size if log.exists() else 0
            if n != size:
                size, grew = n, time.time()
            elif time.time() - grew > stall and proc.poll() is None:
                proc.send_signal(signal.SIGSEGV)
                stall = 0.0
        if display:
            _input(log, display, keys)
        if shot_prefix is not None:
            _shots(log, display, shot_prefix, taken)
        if proc.poll() is not None:
            if _has_marker(log, done_marker):
                return "done"            # core.quit() po wierszu DONE
            return f"exited ({proc.returncode})"
        if _has_marker(log, done_marker):
            time.sleep(1.0)
            return "done"
        time.sleep(0.1 if keys else 0.5)
    return "timeout"


def parse(text: str) -> dict:
    # OpenMW dzieli wiersze dziennika dłuższe niż 4 KiB i wstawia w środek ponowny znacznik czasu
    text = re.sub(r"(?<!\n)\[\d\d:\d\d:\d\d\.\d{3} \*\] ", "", text)
    res = {"actors": {}, "records": []}
    for line in text.splitlines():
        if "RLF_LUA " not in line or "RLF_LUA DONE" in line:
            continue
        kind, _, body = line.split("RLF_LUA ", 1)[1].partition(" ")
        try:
            d = json.loads(body)
        except ValueError:
            # wiersz sondy niebędący poprawnym JSON-em to błąd sondy – nie może zniknąć z porównania
            res.setdefault("parse_errors", []).append(kind)
            continue
        if kind == "actor":
            res["actors"][d.get("recordId", "?")] = d
        else:
            res["records"].append({"kind": kind, "data": d})
    return res


def _wait_exit(p, seconds: float) -> None:
    try:
        p.wait(seconds)
    except subprocess.TimeoutExpired:
        pass


def audio_segments(path: Path) -> list:
    """Segmenty dźwięku z pliku WAV (16/32 bit, mono/stereo): okna 20 ms, RMS i dominująca częstotliwość (FFT);
    sąsiednie okna z dźwiękiem o tej samej częstotliwości (±4 %) – jeden segment {freq, dur, db} (db względem
    najgłośniejszego segmentu)."""
    import struct as st
    import numpy as np
    data = path.read_bytes()
    i, fmt, raw = 12, None, b""
    while i + 8 <= len(data):              # RIFF: fmt (PCM 1, float 3, WAVE_FORMAT_EXTENSIBLE) i data
        cid, size = data[i:i + 4], st.unpack_from("<I", data, i + 4)[0]
        body = data[i + 8:i + 8 + size]
        if cid == b"fmt ":
            tag, ch, sr, _br, _ba, bits = st.unpack_from("<HHIIHH", body, 0)
            if tag == 0xFFFE and len(body) >= 26:
                tag = st.unpack_from("<H", body, 24)[0]
            fmt = (tag, ch, sr, bits)
        elif cid == b"data":
            raw = body
        i += 8 + size + (size & 1)
    if fmt is None:
        raise ValueError("WAV bez fmt")
    tag, ch, sr, bits = fmt
    if tag == 3:
        x = np.frombuffer(raw[:len(raw) - len(raw) % 4], dtype=np.float32).astype(np.float64)
    elif bits == 16:
        x = np.frombuffer(raw[:len(raw) - len(raw) % 2], dtype=np.int16).astype(np.float64) / 32767.0
    elif bits == 32:
        x = np.frombuffer(raw[:len(raw) - len(raw) % 4], dtype=np.int32).astype(np.float64) / 2147483647.0
    else:
        raise ValueError(f"nieobsługiwany format WAV {fmt}")
    if ch > 1:
        x = x[:len(x) - len(x) % ch].reshape(-1, ch).mean(axis=1)
    win = int(sr * 0.02)
    segs, cur = [], None
    for i in range(0, len(x) - win, win):
        f = x[i:i + win]
        rms = float(np.sqrt(np.mean(f * f)))
        if rms < 0.002:
            if cur:
                segs.append(cur)
            cur = None
            continue
        spec = np.abs(np.fft.rfft(f * np.hanning(win), n=win * 8))
        freq = float(np.argmax(spec) * sr / (win * 8))
        # odniesienie: mediana segmentu, nie pierwsze okno (obejmuje narastanie dźwięku i zaniża częstotliwość)
        ref = float(np.median(cur["fs"])) if cur else 0.0
        if cur and abs(freq - ref) <= 0.04 * ref:
            cur["fs"].append(freq)
            cur["n"] += 1
            cur["e"] += rms * rms
        else:
            if cur:
                segs.append(cur)
            cur = {"fs": [freq], "n": 1, "e": rms * rms, "t": i / sr}
    if cur:
        segs.append(cur)
    segs = [s for s in segs if s["n"] >= 3]           # krótsze niż 60 ms – przejścia/trzaski
    out = [{"freq": round(float(np.median(s["fs"]))), "dur": round(s["n"] * 0.02, 2), "rms": (s["e"] / s["n"]) ** 0.5, "t": round(s["t"], 2)}
           for s in segs]
    top = max((s["rms"] for s in out), default=1.0) or 1.0
    import math
    for s in out:
        s["db"] = round(20 * math.log10(s.pop("rms") / top), 1)
    return out


def stream_frame_time(log: Path) -> float:
    """Czas klatki, w której grała muzyka (wiersz RLF_STREAM_FRAME sondy); bez pomiaru 0."""
    m = re.findall(r"RLF_STREAM_FRAME ([0-9.]+)", log.read_text(errors="replace")) if log.is_file() else []
    return float(m[-1]) if m else 0.0


def audio_filter_latency(segs: list, windows: list, frame: float = 0.0) -> tuple:
    """Usuwa krótkie segmenty dźwięku, którego zatrzymanie następuje w następnej klatce po starcie (np. streamMusic
    zatrzymane przez music.lua): czy cokolwiek zabrzmi, zależy wyłącznie od opóźnienia wyjścia dźwięku silnika
    (OpenAL Soft buforuje strumień, Godot miesza od razu), a nie od semantyki API. Okno: częstotliwość (±4 %)
    i maksymalna długość (max_dur albo max_dur_frame – zapas ponad zmierzony czas klatki) – dłuższy segment tej
    częstotliwości nadal jest porównywany."""
    kept, dropped = [], []
    for x in segs:
        if any(abs(x["freq"] - w["freq"]) <= 0.04 * w["freq"] and x["dur"] <= (w["max_dur_frame"] + frame if "max_dur_frame" in w else w["max_dur"])
               for w in windows):
            dropped.append(x)
        else:
            kept.append(x)
    return kept, dropped


def audio_compare(a: list, b: list) -> list:
    """Kolejne segmenty obu nagrań: ta sama częstotliwość (±4 %), czas (±0,1 s lub 15 %), poziom względny (±3 dB)."""
    diffs = []
    if len(a) != len(b):
        diffs.append({"audio": "liczba segmentów", "openmw": a, "openmwgodot": b})
        return diffs
    for i, (x, y) in enumerate(zip(a, b)):
        bad = []
        if abs(x["freq"] - y["freq"]) > 0.04 * x["freq"]:
            bad.append("częstotliwość")
        if x["dur"] > 1.15 or y["dur"] > 1.15:
            # pętla albo utwór przerwany przez skrypt: długość zależy od chwili wywołania – oba dłuższe niż ton
            if not (x["dur"] > 1.15 and y["dur"] > 1.15):
                bad.append("czas")
        elif abs(x["dur"] - y["dur"]) > max(0.1, 0.15 * x["dur"]):
            bad.append("czas")
        if abs(x["db"] - y["db"]) > 3.0:
            bad.append("poziom")
        if bad:
            diffs.append({"audio": f"segment {i}: " + ", ".join(bad), "openmw": x, "openmwgodot": y})
    return diffs


def run_omw(work: Path, case: dict, omw: Path, display: int, timeout: float) -> dict:
    probe = _probe_dir(work, case)
    cfg = work / f"omw_{case['name']}"
    shutil.rmtree(cfg, ignore_errors=True)
    (cfg / "openmw").mkdir(parents=True)
    real = case.get("real")                # pełne dane gry: konfiguracja (kopia, tylko odczyt „Data Files”) zamiast wtyczki
    lines = [f'data="{work / "data"}"'] if not real else \
        [x for x in (Path(real["cfg"]) / "openmw.cfg").read_text(encoding="utf-8").splitlines() if x.strip()]
    for m in case.get("mods", []):
        lines.append(f'data="{m["dir"]}"')
    lines.append(f'data="{probe}"')
    if not real:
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
    rel = omw / "openmw-0.52.0-Linux-64Bit"
    if (rel / "ld-omw").is_file():          # tools/openmw-xvfb/setup.sh: nowsze glibc/libstdc++ (Ubuntu 22.04)
        gl = omw / "glibc/usr/lib/x86_64-linux-gnu"
        cmd = [str(rel / "ld-omw"), "--library-path",
               f"{gl}:{omw}/stdcxx/usr/lib/x86_64-linux-gnu:{rel}/lib:/usr/lib/x86_64-linux-gnu:/lib/x86_64-linux-gnu",
               str(rel / "openmw.x86_64")]
    else:
        env["LD_LIBRARY_PATH"] = str(rel / "lib")
        cmd = [str(rel / "openmw.x86_64")]
    cmd += ["--skip-menu", "--start", real["cell"] if real else CELL]
    cmd += case.get("omw_args", [])        # np. --script-all: kompilacja wszystkich skryptów na starcie
    if case.get("seed") is not None:
        cmd += ["--random-seed", str(case["seed"])]
    wav = work / f"{case['name']}.omw.wav"
    if case.get("audio"):
        # OpenAL Soft (z wydania OpenMW): wyjście „wave” do pliku zamiast urządzenia – bez głośników użytkownika
        wav.unlink(missing_ok=True)
        conf = cfg / "alsoft.conf"
        conf.write_text(f"[general]\ndrivers=wave\nfrequency=48000\nchannels=stereo\n[wave]\nfile={wav}\n",
                        encoding="utf-8")
        env["ALSOFT_CONF"] = str(conf)
        env["ALSOFT_DRIVERS"] = "wave"
    else:
        cmd.append("--no-sound")
        if case.get("sound"):
            # dźwięk włączony bez nagrania (OpenAL „null”) – isSoundPlaying itd. bez urządzenia
            cmd.remove("--no-sound")
            env["ALSOFT_DRIVERS"] = "null"
    log = work / f"{case['name']}.omw.log"
    x = _xvfb(display)
    try:
        with open(log, "w") as out:
            p = subprocess.Popen(cmd, cwd=rel, env=env, stdout=out, stderr=subprocess.STDOUT)
            status = _wait(p, log, timeout, case.get("done_marker", "RLF_LUA DONE"), display, work / f"{case['name']}.omw")
            if case.get("audio"):
                _wait_exit(p, 20)          # plik dźwięku domyka się przy zamknięciu silnika
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(10)
                except subprocess.TimeoutExpired:
                    p.kill()
    finally:
        x.terminate()                           # nie SIGKILL: zamiennik Xvfb musi zamknąć swój serwer
        try:
            x.wait(20)
        except subprocess.TimeoutExpired:
            x.kill()
    text = log.read_text(errors="replace")
    res = {"engine": "openmw-0.52.0", "status": status, **parse(text)}
    (work / f"{case['name']}.omw.json").write_text(json.dumps(res, indent=1, ensure_ascii=False), encoding="utf-8")
    return res


def run_godot(work: Path, case: dict, godot: str, display: int, timeout: float, port: Path | None = None) -> dict:
    probe = _probe_dir(work, case)
    port = port or work / "port"
    dirs = [m["dir"] for m in case.get("mods", [])] + [str(probe)]
    files = [str(Path(m["dir"]) / m["omwscripts"]) for m in case.get("mods", [])] + [str(probe / "rlfprobe.omwscripts")]
    proj = work / f"godot_proj_{case['name']}"
    shutil.rmtree(proj, ignore_errors=True)
    pre = ["--audio-driver", "Dummy"] if case.get("audio") else []
    wav = work / f"{case['name']}.godot.wav"
    cmd = [godot, "--path", str(ROOT / "godot"), "--resolution", "800x600", "--position", "0,0", *pre, "--",
           f"--data={port}", *PORT_BASE, f"--project={proj}",
           f"--start={case['real']['cell']}" if case.get("real") else f"--cell={CELL}", f"--lua-data={';'.join(dirs)}", f"--lua-scripts={';'.join(files)}", f"--seed={case.get('seed') or 1}"]
    if case.get("audio"):
        wav.unlink(missing_ok=True)
        cmd.append(f"--audio-record={wav}")
    if case.get("builtin"):                # wbudowane skrypty OpenMW (lista dozwolonych portu) – OpenMW ma je zawsze
        cmd.append("--lua-builtin=1")
    log = work / f"{case['name']}.godot.log"
    x = _xvfb(display)
    try:
        with open(log, "w") as out:
            p = subprocess.Popen(cmd, env=dict(os.environ, DISPLAY=f":{display}"), stdout=out, stderr=subprocess.STDOUT)
            status = _wait(p, log, timeout, case.get("done_marker", "RLF_LUA DONE"), display, work / f"{case['name']}.godot")
            if case.get("audio"):
                _wait_exit(p, 20)
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(10)
                except subprocess.TimeoutExpired:
                    p.kill()
    finally:
        x.terminate()                           # nie SIGKILL: zamiennik Xvfb musi zamknąć swój serwer
        try:
            x.wait(20)
        except subprocess.TimeoutExpired:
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
    for e, d in (("openmw", a), ("openmwgodot", b)):
        for k in d.get("parse_errors", []):
            diffs.append({"record": k, "unparseable_in": e})
    # rekordy sond: porównanie po rodzaju (kolejność wierszy sond GLOBAL/PLAYER może się przeplatać inaczej)
    ra = {r["kind"]: r["data"] for r in a.get("records", [])}
    rb = {r["kind"]: r["data"] for r in b.get("records", [])}
    for path, why in (case.get("known") or {}).items():
        # różnica zamierzona, z uzasadnieniem w przypadku; wartość portu musi być dokładnie taka, jak zapisana
        kind, *keys = path.split(".")
        want = why["openmwgodot"]
        if keys:
            x, y = ra.get(kind), rb.get(kind)
            if isinstance(x, dict) and isinstance(y, dict) and y.get(keys[0]) == want:
                y[keys[0]] = x.get(keys[0])
        elif rb.get(kind) == want and kind in ra:
            rb[kind] = ra[kind]
    for path, tol in (case.get("tolerance") or {}).items():
        # wartości zmieniające się z czasem (np. regeneracja): "rodzaj.pole.pole" → dopuszczalna różnica; w granicach
        # tolerancji wartość portu zastępowana wartością OpenMW, poza nimi zostaje i jest zgłaszana jako różnica
        kind, *keys = path.split(".")
        x, y = ra.get(kind), rb.get(kind)
        for key in keys[:-1]:
            x, y = ((v.get(key) if isinstance(v, dict) else None) for v in (x, y))
        if isinstance(x, dict) and isinstance(y, dict):
            u, v = x.get(keys[-1]), y.get(keys[-1])
            if all(isinstance(q, (int, float)) for q in (u, v)) and abs(u - v) <= tol:
                y[keys[-1]] = u
    for k in sorted(set(ra) | set(rb)):
        if ra.get(k) != rb.get(k):
            diffs.append({"record": k, "openmw": ra.get(k), "openmwgodot": rb.get(k)})
    logs = {e: (work / f"{case['name']}.{e}.log").read_text(errors="replace") for e in ("omw", "godot")}
    # lines_regex: wiersze wypisywane przez testy dostarczone z modem (pierwsza grupa wyrażenia), w kolejności
    if case.get("lines_regex"):
        la, lb = (re.findall(case["lines_regex"], logs[e], re.M) for e in ("omw", "godot"))
        if not la or not lb:
            diffs.append({"lines": "brak wierszy testów moda", "openmw": len(la), "openmwgodot": len(lb)})
        for i in range(max(len(la), len(lb))):
            x, y = la[i] if i < len(la) else None, lb[i] if i < len(lb) else None
            if x != y:
                diffs.append({"record": f"line_{i}", "openmw": x, "openmwgodot": y})
    for s in case.get("log_contains", []):
        for e, t in logs.items():
            if s not in t:
                diffs.append({"log": e, "missing": s})
    for s in case.get("log_absent", []):
        for e, t in logs.items():
            if s in t:
                diffs.append({"log": e, "unexpected": s})
    audio = None
    if case.get("audio"):
        wa, wb = work / f"{case['name']}.omw.wav", work / f"{case['name']}.godot.wav"
        if not wa.is_file() or not wb.is_file():
            diffs.append({"audio": "brak nagrania", "openmw": wa.is_file(), "openmwgodot": wb.is_file()})
        else:
            audio = {"openmw": audio_segments(wa), "openmwgodot": audio_segments(wb)}
            win = case.get("audio_latency_windows") or []
            if win:
                sa, da = audio_filter_latency(audio["openmw"], win, stream_frame_time(work / f"{case['name']}.omw.log"))
                sb, db = audio_filter_latency(audio["openmwgodot"], win, stream_frame_time(work / f"{case['name']}.godot.log"))
                audio["latency_ignored"] = {"openmw": da, "openmwgodot": db}
            else:
                sa, sb = audio["openmw"], audio["openmwgodot"]
            diffs += audio_compare(sa, sb)
    shots = {}
    for name, sc in (case.get("shot_check") or {}).items():
        # zrzuty okien modu z obu silników: ten sam prostokąt (okno OpenMW wyśrodkowane na ekranie Xvfb – przesunięcie
        # omw_offset, port w (0,0)); średnia różnica pikseli i udział pikseli różnych o > 40 – progi w przypadku
        pa, pb = work / f"{case['name']}.omw.{name}.png", work / f"{case['name']}.godot.{name}.png"
        if not pa.is_file() or not pb.is_file():
            diffs.append({"shot": name, "missing": [str(x) for x in (pa, pb) if not x.is_file()]})
            continue
        from PIL import Image
        import numpy as np
        x0, y0, x1, y1 = sc["box"]
        ox, oy = sc.get("omw_offset", [0, 0])
        ia = np.asarray(Image.open(pa).convert("RGB").crop((ox + x0, oy + y0, ox + x1, oy + y1)), dtype=np.int32)
        ib = np.asarray(Image.open(pb).convert("RGB").crop((x0, y0, x1, y1)), dtype=np.int32)
        d = np.abs(ia - ib)
        mad, frac = float(d.mean()), float((d.max(axis=2) > 40).mean())
        shots[name] = {"mad": round(mad, 2), "frac40": round(frac, 4)}
        if mad > sc.get("max_mad", 16) or frac > sc.get("max_frac40", 0.12):
            diffs.append({"shot": name, **shots[name], "limits": [sc.get("max_mad", 16), sc.get("max_frac40", 0.12)]})
    rep = {"case": case["name"], "status": {"openmw": a["status"], "openmwgodot": b["status"]}, "audio": audio,
           "shots": shots,
           "actors": len(a["actors"]), "differences": diffs, "match": not diffs and a["status"] == "done"
           and b["status"] == "done"}
    (work / f"{case['name']}.diff.json").write_text(json.dumps(rep, indent=1, ensure_ascii=False), encoding="utf-8")
    return rep


def run_stats(work: Path, case: dict, a, port: Path | None, timeout: float) -> dict:
    """--runs N: przypadek powtórzony N razy w każdym silniku z ziarnami 1…N (plus jedno powtórzenie ziarna 1), rekordy
    porównane statystycznie (tools/compare_stats.py)."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import compare_stats
    runs = {"omw": [], "godot": []}
    out = work / f"{case['name']}_runs"
    out.mkdir(exist_ok=True)
    for i in list(range(1, a.runs + 1)) + [1]:
        c = dict(case, seed=i)
        for e in ("omw", "godot"):
            r = run_omw(work, c, Path(a.omw), a.display, timeout) if e == "omw" else run_godot(work, c, a.godot, a.display + 1, timeout, port)
            if r["status"] != "done":
                raise SystemExit(f"przebieg {i} ({e}): {r['status']}")
            d = {x["kind"]: x["data"] for x in r["records"]} | {f"actor {k}": v for k, v in r["actors"].items()}
            runs[e].append(d)
            (out / f"{e}_{len(runs[e])}.json").write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
    st = case.get("stats", {})
    rep = compare_stats.analyse(runs["omw"][:-1], runs["godot"][:-1], st.get("tol", 0.01), st.get("alpha", 0.05), st.get("ignore", []))
    rep["niepowtarzalne_przy_tym_samym_ziarnie"] = {e: compare_stats.repeatability(v[0], v[-1], st.get("tol", 0.01)) for e, v in runs.items()}
    (work / f"{case['name']}.stats.json").write_text(json.dumps(rep, indent=1, ensure_ascii=False), encoding="utf-8")
    return rep


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["prepare", "omw", "godot", "diff", "all"])
    ap.add_argument("--work", required=True)
    ap.add_argument("--case", default="mta_equipment")
    ap.add_argument("--openmw-src", default=str(ROOT / "gdextension_lua/third_party/openmw"))
    ap.add_argument("--omw", default=os.environ.get("OMW", "/tmp/omwx"))
    ap.add_argument("--godot", default=os.environ.get("GODOT", str(ROOT / "Godot_v4.8-stable_linux.x86_64")))
    ap.add_argument("--real-cfg", help="katalog z openmw.cfg gracza (kopia): porównanie na pełnych danych gry")
    ap.add_argument("--port-data", help="--real-cfg: katalog konwersji portu z tych samych danych")
    ap.add_argument("--port-base", help="--port-data to nakładka profilu z modami: katalog konwersji bazowej")
    ap.add_argument("--start", default="Seyda Neen", help="--real-cfg: komórka startowa")
    ap.add_argument("--display", type=int, default=81)
    ap.add_argument("--timeout", type=float, default=150.0)
    ap.add_argument("--seed", type=int, help="ziarno losowania obu silników (OpenMW --random-seed, port --seed)")
    ap.add_argument("--scenario", type=int, help="przypadki losowe: ziarno scenariusza (to samo w obu silnikach)")
    ap.add_argument("--count", type=int, help="przypadki losowe: liczba sytuacji")
    ap.add_argument("--runs", type=int, default=1, help="> 1: powtórzenia z ziarnami 1…N i porównanie statystyczne")
    a = ap.parse_args()
    work = Path(a.work)
    work.mkdir(parents=True, exist_ok=True)
    if a.port_base:
        PORT_BASE[:] = [f"--base={a.port_base}"]
    if a.real_cfg:                         # porównanie na danych gry: bez wtyczki syntetycznej, wyniki zostają lokalnie
        case = _case(a.case)
        case["real"] = {"cfg": a.real_cfg, "cell": a.start}
        case["seed"] = a.seed
        if a.scenario is not None:
            case.setdefault("probe_vars", {})["SCENARIO"] = a.scenario
        if a.count is not None:
            case.setdefault("probe_vars", {})["COUNT"] = a.count
        timeout = max(a.timeout, float(case.get("timeout", 0)))
        if a.runs > 1:
            rep = run_stats(work, case, a, Path(a.port_data), timeout)
            print(json.dumps(rep, indent=1, ensure_ascii=False)[:6000])
            return 0 if rep["zgodność"] else 1
        if a.cmd in ("omw", "all"):
            print("openmw:", run_omw(work, case, Path(a.omw), a.display, timeout)["status"])
        if a.cmd in ("godot", "all"):
            print("openmwgodot:", run_godot(work, case, a.godot, a.display + 1, timeout, Path(a.port_data))["status"])
        if a.cmd in ("diff", "all"):
            rep = diff(work, case)
            print(f"rekordy różne: {len(rep['differences'])}, zgodność: {rep['match']}")
            return 0 if rep["match"] else 1
        return 0
    if a.cmd in ("prepare", "all"):
        prepare(work, Path(a.openmw_src))
        if a.cmd == "prepare":
            return 0
    case = _case(a.case)
    case["seed"] = a.seed
    timeout = max(a.timeout, float(case.get("timeout", 0)))
    port = work / "port"
    if a.cmd in ("omw", "godot", "all"):
        port = prepare_case(work, case, Path(a.openmw_src))
    if a.runs > 1:
        rep = run_stats(work, case, a, port, timeout)
        print(json.dumps(rep, indent=1, ensure_ascii=False)[:6000])
        return 0 if rep["zgodność"] else 1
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
