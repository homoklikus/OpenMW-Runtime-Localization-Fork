#!/usr/bin/env python3
"""Pomiar oficjalnego OpenMW 0.52 w tych samych miejscach i warunkach co tools/city_perf.gd portu.

  perf_openmw.py --omw KATALOG --cfg KATALOG_KONFIGURACJI --places miejsca.txt --work KATALOG_TYMCZASOWY
                 [--mod KATALOG=PLUGIN …] [--set „Sekcja/nazwa=wartość” …] [--settle 12] [--measure 20] [--stats 1] [--gamescope 1]

miejsca.txt: wiersze „nazwa pos:x,y,z,kąt°”. Ekran: gamescope --backend headless (karta graficzna, bez okna i bez fokusu użytkownika) albo
wskazany --display. Bez dźwięku, konfiguracja i zapisy tylko w --work; profil użytkownika bez zmian. Czas procesora wątku głównego i całego
procesu z /proc/PID/task/*/schedstat (nie zależy od czekania na zajęty procesor). --stats 1: dodatkowo średnie czasy podsystemów silnika
(OPENMW_OSG_STATS_FILE) – osobny przebieg, bo zbieranie spowalnia klatkę.
"""
from __future__ import annotations
import argparse, json, os, re, shutil, subprocess, sys, time
from pathlib import Path

HERE = Path(__file__).resolve().parent


def cpu(pid: int) -> tuple[float, float]:
    tot = main = 0.0
    for t in os.listdir(f"/proc/{pid}/task"):
        try:
            v = float(open(f"/proc/{pid}/task/{t}/schedstat").read().split()[0]) / 1e6
        except OSError:
            continue
        tot += v
        if int(t) == pid:
            main = v
    return main, tot


def find_pid(root: int, name: str) -> int | None:
    kids: dict[int, list[int]] = {}
    names = {}
    for p in filter(str.isdigit, os.listdir("/proc")):
        try:
            s = open(f"/proc/{p}/stat").read()
        except OSError:
            continue
        kids.setdefault(int(s[s.rindex(")") + 2:].split()[1]), []).append(int(p))
        names[int(p)] = s[s.index("(") + 1:s.rindex(")")]
    todo = [root]
    while todo:
        p = todo.pop()
        if names.get(p, "").startswith(name):
            return p
        todo += kids.get(p, [])
    return None


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for k in ("omw", "cfg", "places", "work"):
        ap.add_argument("--" + k, required=True)
    ap.add_argument("--mod", action="append", default=[]); ap.add_argument("--set", action="append", default=[])
    ap.add_argument("--settle", type=float, default=12); ap.add_argument("--measure", type=float, default=20)
    ap.add_argument("--stats", type=int, default=0); ap.add_argument("--gamescope", type=int, default=1); ap.add_argument("--display", default="")
    ap.add_argument("--size", default="1920x1080")
    a = ap.parse_args()
    w, h = a.size.split("x")
    work = Path(a.work).resolve()
    cfg, data = work / "cfg/openmw", work / "data"
    for d in (cfg, data, work / "run", work / "home"):
        d.mkdir(parents=True, exist_ok=True)
    os.chmod(work / "run", 0o700)
    shutil.copytree(HERE / "perf_openmw", data, dirs_exist_ok=True)
    pl = [l.split(None, 1) for l in Path(a.places).read_text(encoding="utf-8").splitlines() if l.strip()]
    rows = ",\n".join('  {"%s", %s}' % (n, p.removeprefix("pos:")) for n, p in pl)
    (data / "scripts/mwg_perf/places.lua").write_text(f"return {{ settle = {a.settle}, measure = {a.measure}, places = {{\n{rows}\n}} }}\n", encoding="utf-8")
    out = []
    mods = [m.rsplit("=", 1) for m in a.mod]
    for ln in (Path(a.cfg) / "openmw.cfg").read_text(encoding="utf-8").splitlines():
        out.append(ln)
        if ln.startswith("data=") and not any(x.startswith("data=") for x in out[:-1]):
            out += [f'data="{m[0]}"' for m in mods]
        if ln.startswith("content=Bloodmoon"):
            out += [f"content={m[1]}" for m in mods]
    out += [f'data="{data}"', "content=mwg_perf.omwscripts"]
    (cfg / "openmw.cfg").write_text("\n".join(out) + "\n", encoding="utf-8")
    s: dict[str, dict[str, str]] = {"Video": {"resolution x": w, "resolution y": h, "window mode": "2", "vsync mode": "0", "framerate limit": "0"},
                                    "Input": {"grab cursor": "false"}}
    for it in a.set:
        k, v = it.split("=", 1)
        sec, name = k.split("/", 1)
        s.setdefault(sec, {})[name] = v
    (cfg / "settings.cfg").write_text("".join(f"[{k}]\n" + "".join(f"{n} = {v}\n" for n, v in d.items()) for k, d in s.items()), encoding="utf-8")
    rel = sorted((d for d in Path(a.omw).glob("openmw-0.*-Linux-64Bit") if (d / "openmw.x86_64").exists()), key=lambda d: [int(x) for x in d.name.split("-")[1].split(".")])[-1]
    env = dict(os.environ, XDG_CONFIG_HOME=str(work / "cfg"), XDG_DATA_HOME=str(work / "home"), SDL_VIDEODRIVER="x11")
    if a.stats:
        env |= {"OPENMW_OSG_STATS_FILE": str(work / "stats.txt"), "OPENMW_OSG_STATS_LIST": "times"}
    game = [str(rel / "openmw.x86_64"), "--skip-menu", "--start", "Seyda Neen", "--no-sound"]
    inner = ["env", f"LD_LIBRARY_PATH={rel}/lib", f"OSG_LIBRARY_PATH={rel}/lib"] + game
    if a.gamescope:
        env["XDG_RUNTIME_DIR"] = str(work / "run")
        for k in ("DISPLAY", "WAYLAND_DISPLAY"):
            env.pop(k, None)
        cmd = ["gamescope", "--backend", "headless", "-W", w, "-H", h, "-w", w, "-h", h, "-r", "1000", "--"] + inner
    else:
        env["DISPLAY"] = a.display
        cmd = inner
    log = work / "openmw.log"
    res, act, beg, marks = [], {}, {}, []
    with open(log, "w") as f:
        p = subprocess.Popen(cmd, cwd=rel, env=env, stdout=f, stderr=subprocess.STDOUT, start_new_session=True)
        end = time.time() + 240 + len(pl) * (a.settle + a.measure + 60)
        seen, pid = 0, None
        try:
            while time.time() < end:
                time.sleep(0.02)
                txt = log.read_text(errors="replace").splitlines(keepends=True)
                for ln in [x for x in txt if x.endswith("\n")][seen:]:
                    seen += 1
                    if "MWG_PERF" not in ln:
                        if "Renderer" in ln or "OpenGL" in ln:
                            print(ln.strip()[-160:])
                        continue
                    m = ln.split("MWG_PERF", 1)[1].split()
                    pid = pid or find_pid(p.pid, "openmw")
                    if m[0] == "BEGIN" and pid:
                        beg[m[1]] = cpu(pid)
                        marks.append((m[1], time.time()))
                    elif m[0] == "ACTORS":
                        act[m[1]] = int(m[2])
                    elif m[0] == "END" and pid:
                        r = json.loads(ln.split(m[1], 1)[1])
                        c = cpu(pid)
                        r |= {"cell": m[1], "actors": act.get(m[1]), "main_cpu_ms": round((c[0] - beg[m[1]][0]) / r["frames"], 2),
                              "all_cpu_ms": round((c[1] - beg[m[1]][1]) / r["frames"], 2)}
                        rss = re.search(r"VmRSS:\s+(\d+)", open(f"/proc/{pid}/status").read())
                        r["rss_mb"] = int(rss[1]) // 1024 if rss else 0
                        res.append(r)
                        print("OPENMW_CITY", json.dumps(r, ensure_ascii=False), flush=True)
                    elif m[0] == "WARN":
                        print(ln.strip())
                if p.poll() is not None:
                    break
        finally:
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(20)
                except subprocess.TimeoutExpired:
                    p.kill()
    if len(res) < len(pl):
        print("niepełny przebieg", len(res), "/", len(pl)); print("".join(log.read_text(errors="replace").splitlines(keepends=True)[-15:]))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
