#!/usr/bin/env python3
"""Porównanie wizualne OpenMW 0.52 i portu na danych gry, w ukrytym ekranie (gamescope --backend headless albo Xvfb).

  shots   – lista ujęć: plik MCP (openmw_capture_plan) i/lub wnętrza z danych portu (--interior NAZWA …) + warianty
  omw     – zrzuty OpenMW: scenariusz Lua z MCP-openMW (rlf_capture), klawisz F12 przez XTest w ukrytym ekranie
  port    – zrzuty portu (tools/capture_godot.py) z ustawieniami odpowiadającymi domyślnym OpenMW
  compare – miary liczbowe (jasność, różnica barw, SSIM, zgodność krawędzi); obrazy zostają w katalogu wyników

Nie dotyka ekranu, klawiatury ani myszy użytkownika. Obrazów z gry nie wolno dodawać do repozytorium.
"""
from __future__ import annotations
import argparse, json, math, os, shutil, subprocess, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MCP = ROOT / "tools/MCP-openMW"
sys.path[:0] = [str(MCP / "src"), str(ROOT / "tools/openmw-xvfb")]
# ustawienia portu jak domyślne OpenMW: bez cieni, shadera wody i trawy, zasięg 7168 j.
PORT = {"shadows": "off", "water_shader": False, "grass": False, "view_distance": 7168 / 70.0, "resolution": "1280x720"}
SIZE = (1280, 720)


def interior_shot(data: Path, name: str, i: int) -> dict:
    """Kamera nad węzłem siatki ścieżek, w stronę najdalszego węzła; aktorzy z danych zamrożeni."""
    key = "int:" + name.lower()
    idx = json.loads((data / "world/index.json").read_text(encoding="utf-8"))["cells"]
    rel = next((c["file"] for c in idx if str(c.get("key", "")).lower() == key), None)
    if rel is None:
        raise SystemExit(f"brak komórki {name}")
    c = json.loads((data / "world" / rel).read_text(encoding="utf-8"))
    pts = (c.get("pathgrid") or {}).get("points") or []
    if len(pts) < 2:
        raise SystemExit(f"{name}: komórka bez siatki ścieżek")
    a, b = max(((p, q) for p in pts for q in pts), key=lambda pq: math.dist(pq[0][:2], pq[1][:2]) if abs(pq[0][2] - pq[1][2]) < 150 else 0)
    # gracz poza kadrem: przy kamerze statycznej OpenMW rysuje jego ciało (stojąc pod kamerą zasłaniał pół obrazu)
    dx, dy = b[0] - a[0], b[1] - a[1]
    side = lambda p: ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (math.hypot(dx, dy) or 1)
    away = [p for p in pts if side(p) < -60] or [max(pts, key=lambda p: math.dist(p[:2], b[:2]) if p is not a else -1)]
    hide = min(away, key=side)
    objs = json.loads((data / "world/objects.json").read_text(encoding="utf-8"))
    act = []
    for r in c.get("refs", []):
        t = str((objs.get(str(r.get("base", "")).lower()) or {}).get("type", ""))
        if t in ("NPC_", "CREA"):
            act.append({"id": str(r["base"]), "pos": [float(x) for x in r["mw"]["pos"]], "rotz": float(r["mw"]["rot"][2])})
    return {"id": f"int{i}", "cell": [0, 0], "interior": name, "camera": [float(a[0]), float(a[1]), float(a[2]) + 120.0],
            "player": [float(hide[0]), float(hide[1]), float(hide[2])], "yaw": math.atan2(b[0] - a[0], b[1] - a[1]), "pitch": 0.08,
            "hour": 12.0, "weather": None, "actors": act, "note": f"{len(act)} aktorów"}


def cmd_shots(a):
    shots = []
    if a.plan:
        p = json.loads(Path(a.plan).read_text(encoding="utf-8"))
        shots = p["shots"] if isinstance(p, dict) else p
    base = {s["id"]: s for s in shots}
    for v in a.variant:                       # id:godzina:pogoda
        sid, h, w = v.split(":")
        shots.append({**base[sid], "id": f"{sid}-{w.replace(' ', '')}{h}", "hour": float(h), "weather": w})
    shots += [interior_shot(Path(a.data), n, i + 1) for i, n in enumerate(a.interior)]
    Path(a.out).write_text(json.dumps({"shots": shots}, ensure_ascii=False, indent=1), encoding="utf-8")
    print(len(shots), "ujęć")


def start_xvfb(display: int) -> subprocess.Popen:
    """Xvfb gotowy do przyjęcia klientów (pod obciążeniem start trwa dłużej niż stałe 2 s)."""
    import socket
    sock = Path(f"/tmp/.X11-unix/X{display}")
    if sock.is_symlink():                     # pozostałość poprzedniego przebiegu (zamiennik Xvfb) – gasnący serwer
        sock.unlink()
    x = subprocess.Popen(["Xvfb", f":{display}", "-screen", "0", f"{SIZE[0]}x{SIZE[1]}x24"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    end = time.time() + 60
    while time.time() < end and x.poll() is None:
        with socket.socket(socket.AF_UNIX) as c:
            try:
                c.connect(f"/tmp/.X11-unix/X{display}")
                return x
            except OSError:
                time.sleep(0.2)
    x.terminate()
    x.wait(20)
    raise SystemExit(f"Xvfb :{display} nie wystartował")


def extra_settings(items) -> str:
    """--set „Sekcja/nazwa=wartość” → wpisy settings.cfg."""
    out = ""
    for it in items or []:
        k, v = it.split("=", 1)
        sec, name = k.split("/", 1)
        out += f"[{sec}]\n{name} = {v}\n"
    return out


def cmd_omw(a):
    from openmw_mcp import capture
    from mwscript_compare import KeySender
    raw = json.loads(Path(a.shots).read_text(encoding="utf-8"))["shots"]
    keep = set(capture.Shot.__dataclass_fields__)
    shots = [capture.Shot(**{k: v for k, v in s.items() if k in keep and k not in ("visibility", "note")}) for s in raw]
    out = Path(a.out)
    cfg, data = out / "cfg", out / "data"
    for d in (cfg / "openmw", data / "scripts/rlf_capture", out / "run"):
        d.mkdir(parents=True, exist_ok=True)
    os.chmod(out / "run", 0o700)
    shutil.copy2(capture.LUA_DIR / "rlf_capture.omwscripts", data / "rlf_capture.omwscripts")
    for f in ("global.lua", "player.lua", "actor.lua"):
        shutil.copy2(capture.LUA_DIR / "scripts/rlf_capture" / f, data / "scripts/rlf_capture" / f)
    (data / "scripts/rlf_capture/scenario.lua").write_text(capture.scenario_lua(shots, capture.DEFAULT_TIMING), encoding="utf-8")
    src = [x for x in (Path(a.cfg) / "openmw.cfg").read_text(encoding="utf-8").splitlines() if x.strip()]
    (cfg / "openmw/openmw.cfg").write_text("\n".join(src + [f'data="{data}"', "content=rlf_capture.omwscripts"]) + "\n", encoding="utf-8")
    (cfg / "openmw/settings.cfg").write_text(
        f"[Video]\nresolution x = {SIZE[0]}\nresolution y = {SIZE[1]}\nwindow mode = 2\nvsync mode = 0\n[General]\nscreenshot format = png\n"
        "[Camera]\nfield of view = 60\n[Input]\ngrab cursor = false\n" + extra_settings(a.set), encoding="utf-8")
    # najnowszy OpenMW w katalogu (jak tools/openmw-xvfb/run.sh)
    rel = sorted((d for d in Path(a.omw).glob("openmw-0.*-Linux-64Bit") if (d / "openmw.x86_64").exists()), key=lambda d: [int(x) for x in d.name.split("-")[1].split(".")])[-1]
    env = dict(os.environ, DISPLAY=f":{a.display}", XDG_CONFIG_HOME=str(cfg), XDG_DATA_HOME=str(cfg / "data"), XDG_RUNTIME_DIR=str(out / "run"),
               LD_LIBRARY_PATH=str(rel / "lib"), OSG_LIBRARY_PATH=str(rel / "lib"), SDL_VIDEODRIVER="x11")
    x = start_xvfb(a.display)
    log, done, res = out / "openmw.log", 0, []
    ids = {x.id for x in shots}
    shots_dir = cfg / "data/openmw/screenshots"
    try:
        keys = KeySender(a.display, a.omw)
        with open(log, "w") as f:
            p = subprocess.Popen([str(rel / "openmw.x86_64"), "--skip-menu", "--start", "Balmora", "--no-sound"], cwd=rel, env=env, stdout=f,
                                 stderr=subprocess.STDOUT)
            end = time.time() + 60 + 25 * len(shots)
            while time.time() < end and p.poll() is None:
                time.sleep(0.2)
                text = log.read_text(errors="replace")
                # każde ujęcie raz; niepełny (jeszcze zapisywany) wiersz pomijany
                ready = list(dict.fromkeys(i for i in (ln.split(capture.READY, 1)[1].strip() for ln in text.splitlines() if capture.READY in ln) if i in ids))
                for sid in ready[done:]:
                    before = set(shots_dir.glob("*"))
                    keys.press("F12")
                    t = time.time() + 5
                    new = []
                    while time.time() < t and not new:
                        time.sleep(0.2)
                        new = [q for q in set(shots_dir.glob("*")) - before if q.stat().st_size > 0]
                    if new:
                        time.sleep(0.5)
                        shutil.copy2(new[0], out / f"shot-{sid}.png")
                    res.append({"id": sid, "ok": bool(new)})
                done = len(ready)
                if capture.DONE in text:
                    break
            if p.poll() is None:
                p.terminate()
                p.wait(15)
    finally:
        x.terminate()
        x.wait(20)
    (out / "result.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    print("OpenMW:", sum(r["ok"] for r in res), "/", len(shots))


def cmd_port(a):
    raw = json.loads(Path(a.shots).read_text(encoding="utf-8"))["shots"]
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    f = out / "shots.json"
    f.write_text(json.dumps({"shots": [{**s, "port_settings": {**PORT, **(s.get("port_settings") or {}), **{k: json.loads(v) for k, v in (x.split("=", 1) for x in a.set)}}} for s in raw]}), encoding="utf-8")
    x = start_xvfb(a.display)
    try:
        subprocess.run([sys.executable, str(ROOT / "tools/capture_godot.py"), "--shots", str(f), "--out", str(out), "--godot", a.godot, "--project",
                        str(ROOT / "godot"), "--data", a.data], env=dict(os.environ, DISPLAY=f":{a.display}"))
    finally:
        x.terminate()
        x.wait(20)
    r = json.loads((out / "result.json").read_text(encoding="utf-8"))
    print("port:", sum(bool(s["file"]) for s in r["shots"]), "/", len(raw), r["errors"][:5])


def metrics(pa: Path, pb: Path) -> dict:
    import numpy as np
    from PIL import Image
    ia = Image.open(pa).convert("RGB")
    ib = Image.open(pb).convert("RGB")
    if ib.size != ia.size:
        ib = ib.resize(ia.size)
    a, b = (np.asarray(i, dtype=np.float32) for i in (ia, ib))
    ya, yb = (v @ np.array([0.299, 0.587, 0.114], np.float32) for v in (a, b))

    def box(v, n=8):
        h, w = v.shape[0] // n * n, v.shape[1] // n * n
        return v[:h, :w].reshape(h // n, n, w // n, n).mean(axis=(1, 3))
    ma, mb = box(ya), box(yb)
    va, vb, cv = box(ya * ya) - ma * ma, box(yb * yb) - mb * mb, box(ya * yb) - ma * mb
    ssim = ((2 * ma * mb + 6.5) * (2 * cv + 58.5) / ((ma * ma + mb * mb + 6.5) * (va + vb + 58.5))).mean()
    corr = lambda p, q: float(np.corrcoef(p.ravel(), q.ravel())[0, 1])
    edge = lambda y: box(np.hypot(np.diff(y, axis=0)[:, :-1], np.diff(y, axis=1)[:-1]))
    return {"jasność": [round(float(ya.mean()), 1), round(float(yb.mean()), 1)], "barwa": [[round(float(x), 1) for x in v.mean(axis=(0, 1))] for v in (a, b)],
            "różnica": round(float(np.abs(a - b).mean()), 2), "ssim": round(float(ssim), 3), "korelacja": round(corr(ma, mb), 3),
            "krawędzie": round(corr(edge(ya), edge(yb)), 3), "udział_pikseli_>40": round(float((np.abs(a - b).max(axis=2) > 40).mean()), 3)}


def cmd_compare(a):
    rep = {}
    for s in json.loads(Path(a.shots).read_text(encoding="utf-8"))["shots"]:
        pa, pb = (Path(d) / f"shot-{s['id']}.png" for d in (a.a, a.b))
        rep[s["id"]] = metrics(pa, pb) if pa.is_file() and pb.is_file() else {"brak": [str(p.name) + ("" if p.is_file() else " brak") for p in (pa, pb)]}
        print(s["id"], json.dumps(rep[s["id"]], ensure_ascii=False))
    if a.out:
        Path(a.out).write_text(json.dumps(rep, indent=1, ensure_ascii=False), encoding="utf-8")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest="cmd", required=True)
    s = sp.add_parser("shots"); s.add_argument("--plan"); s.add_argument("--data", required=True); s.add_argument("--interior", nargs="*", default=[])
    s.add_argument("--variant", nargs="*", default=[]); s.add_argument("--out", required=True); s.set_defaults(f=cmd_shots)
    s = sp.add_parser("omw"); s.add_argument("--shots", required=True); s.add_argument("--omw", required=True); s.add_argument("--cfg", required=True)
    s.add_argument("--set", action="append", default=[]); s.add_argument("--display", type=int, default=171); s.add_argument("--out", required=True); s.set_defaults(f=cmd_omw)
    s = sp.add_parser("port"); s.add_argument("--shots", required=True); s.add_argument("--godot", required=True); s.add_argument("--data", required=True)
    s.add_argument("--set", action="append", default=[]); s.add_argument("--display", type=int, default=173); s.add_argument("--out", required=True); s.set_defaults(f=cmd_port)
    s = sp.add_parser("compare"); s.add_argument("--shots", required=True); s.add_argument("--a", required=True); s.add_argument("--b", required=True)
    s.add_argument("--out"); s.set_defaults(f=cmd_compare)
    a = ap.parse_args()
    a.f(a)


if __name__ == "__main__":
    main()
