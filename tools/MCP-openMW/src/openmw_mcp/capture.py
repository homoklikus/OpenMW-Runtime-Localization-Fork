"""Porównania wizualne: uruchomienie silnika z ujęciami (Lua rlf_capture), zrzuty ekranu i porównanie obrazów.

Profile użytkownika pozostają nietknięte: każde uruchomienie dostaje własny katalog w Raporty/mcp/zrzuty/<run>/<profil>/
(cfg/ jako OSTATNI katalog konfiguracji — tam trafiają log, ustawienia i world.cfg; data/ ze skryptem Lua; userdata/).
Zrzut: akcja Screenshot silnika (F12, xdotool) — dokładny obraz z gry; gdy plik się nie pojawi, `import -window`.
Oba silniki pracują przez XWayland (SDL_VIDEODRIVER=x11; dla Flatpaka --socket=x11 tylko na czas uruchomienia).
"""

from __future__ import annotations

import datetime as dt
import json
import math
import os
import shutil
import subprocess
import time
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Callable, Optional

from . import profiles
from .land import CELL, LandIndex

LUA_DIR = Path(__file__).resolve().parents[2] / "lua"
READY, SHOT, DONE = "RLF_CAPTURE READY ", "RLF_CAPTURE SHOT ", "RLF_CAPTURE DONE"
SETTINGS_OVERRIDES = {
    "Video": {"resolution x": "1920", "resolution y": "1080", "window mode": "2", "vsync mode": "0"},
    "General": {"screenshot format": "png"},
    "Camera": {"field of view": "60"},
    # kursor nie jest przechwytywany: okno silnika nie zabiera myszy użytkownikowi (etap 10, zrzuty bez fokusu)
    "Input": {"grab cursor": "false"},
}
COPY_USER_FILES = ("world.cfg", "shaders.yaml", "input_v3.xml")


@dataclass
class Shot:
    """yaw/pitch w konwencji API Lua openmw.camera (jak rot obiektu): yaw = kurs (0 = +Y, rośnie w stronę +X),
    pitch dodatni = w dół."""
    id: str
    cell: list
    camera: list
    player: list
    yaw: float
    pitch: float
    hour: float = 12.0
    weather: Optional[str] = "Clear"
    note: str = ""
    visibility: Optional[dict] = None            # ocena kadru (etap 2b) — tylko w plan.json, nie w scenariuszu Lua
    fov: Optional[float] = None
    actors: Optional[list] = None                # aktorzy zamrażani w kadrze: [{"id", "pos", "rotz"}] (etap 2d)
    dump_enabled: Optional[bool] = None          # etap 5: stan włączenia obiektów ze skryptami (RLF_ENABLED)
    interior: Optional[str] = None               # etap 10: nazwa komórki wnętrza (kamera i gracz w jej układzie)
    console: Optional[str] = None                # tylko profil zewnętrzny (OpenMWGodot): polecenia konsoli przed zrzutem
    port_settings: Optional[dict] = None         # tylko profil zewnętrzny: nadpisania ustawień portu dla ujęcia
    settle: Optional[float] = None               # etap 10: własny czas ustalania [s] (przejście pogody w OpenMW
                                                 # liczy się w sekundach rzeczywistych: 1 / Transition_Delta, do ~67 s)
    daysPassed: Optional[int] = None             # etap 10: DaysPassed (faza i położenie księżyców) w obu silnikach
    timeScale: Optional[float] = None            # etap 10: skala czasu w czasie ustalania (pogoda: 1 – bez losowania
                                                 # nowej pogody regionu co kilka godzin gry przy szybkim czasie)


def repeat_shots(shots: list[Shot], repeat: int = 1) -> list[Shot]:
    """Seria ujęć powtórzona `repeat` razy (kolejne przebiegi: id-r2, id-r3…). Drugi przebieg odwiedza te same
    miejsca przy już wczytanych zasobach — różnica między -r1 a -r2 wskazuje na opóźnione doładowanie."""
    if repeat < 1 or repeat > 5:
        raise ValueError("repeat musi być w zakresie 1–5")
    out = list(shots)
    for k in range(2, repeat + 1):
        out += [Shot(**{**s.__dict__, "id": f"{s.id}-r{k}"}) for s in shots]
    return out


def _lua_value(v) -> str:
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(float(v)) if isinstance(v, float) else str(v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, (list, tuple)):
        return "{ " + ", ".join(_lua_value(x) for x in v) + " }"
    if isinstance(v, dict):
        return "{ " + ", ".join(f"{k} = {_lua_value(x)}" for k, x in v.items()) + " }"
    raise TypeError(f"nieobsługiwany typ w scenariuszu: {type(v)}")


def scenario_lua(shots: list[Shot], timing: dict) -> str:
    lines = ["-- Wygenerowano przez MCP-openMW (capture.py). Scenariusz ujęć porównawczych.", "return {"]
    for k in ("initialDelay", "settleSeconds", "renderSeconds", "captureSeconds", "fastTimeScale"):
        lines.append(f"    {k} = {_lua_value(float(timing[k]))},")
    lines.append("    shots = {")
    for s in shots:
        d = asdict(s)
        d.pop("note", None)
        d.pop("visibility", None)
        d.pop("console", None)
        d.pop("port_settings", None)
        for k in ("fov", "actors", "dump_enabled", "interior", "settle", "timeScale", "daysPassed"):
            if d.get(k) is None:
                d.pop(k, None)
        lines.append("        " + _lua_value(d) + ",")
    lines += ["    },", "}", ""]
    return "\n".join(lines)


DEFAULT_TIMING = {"initialDelay": 6.0, "settleSeconds": 5.0, "renderSeconds": 5.0, "captureSeconds": 6.0,
                  "fastTimeScale": 3000.0}


# --- punkt widzenia ---------------------------------------------------------------------------------------

def _occlusion(land: LandIndex, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float,
               samples: int = 24, margin: float = 20.0) -> int:
    """Liczba punktów na odcinku kamera→cel (bez końców), w których teren wystaje ponad linię wzroku − margin.
    Wykrywa zbocze przed kamerą, które zasłania kadr (MCP 0.6.0: ujęcie (15,−9) z drugiego przebiegu)."""
    hidden = 0
    for i in range(1, samples):
        t = i / samples
        h = land.height_at(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)
        if h is not None and h > z0 + (z1 - z0) * t - margin:
            hidden += 1
    return hidden


def _view_blocked(land: LandIndex, camx: float, camy: float, camz: float, heading: float, distance: float,
                  target_z: float, half_fov_deg: float = 40.0, rays: int = 5) -> int:
    """_occlusion dla kilku promieni w poziomym polu widzenia (±half_fov_deg) z tym samym pochyleniem co oś kamery.
    Zbocze z boku kadru też go zasłania (drugi przebieg, (15,−9): skała w prawej połowie obrazu)."""
    total = 0
    for i in range(rays):
        a = heading + math.radians(-half_fov_deg + 2.0 * half_fov_deg * i / (rays - 1))
        total += _occlusion(land, camx, camy, camz, camx + math.sin(a) * distance, camy + math.cos(a) * distance,
                            target_z)
    return total


def shot_from_camera(land: LandIndex, cam, cx: int, cy: int, hour: float, weather: Optional[str], shot_id: str,
                     target: tuple, report: Optional[dict] = None) -> Shot:
    """Ujęcie z kamery wybranej przez visibility.suggest (yaw = kurs, pitch > 0 = w dół — konwencja Lua);
    gracz 250 j. za kamerą (poza kadrem)."""
    px, py = cam.x - math.sin(cam.yaw) * 250.0, cam.y - math.cos(cam.yaw) * 250.0
    vis = None
    if report:
        vis = {"score": report.get("score"), "target_visible": report.get("target", {}).get("visible_fraction"),
               "blockers": list(report.get("target", {}).get("blockers", {}))[:5],
               "frame": report["frame"]["shares"], "near_occlusion": report["frame"]["near_occlusion_share"],
               "confidence": report["confidence"]["score"]}
    th = land.height_at(*target) or 0.0
    return Shot(id=shot_id, cell=[cx, cy], camera=[round(cam.x, 1), round(cam.y, 1), round(cam.z, 1)],
                player=[round(px, 1), round(py, 1), round((land.height_at(px, py) or cam.z - 128.0) + 10.0, 1)],
                yaw=round(cam.yaw, 5), pitch=round(cam.pitch, 5), hour=hour, weather=weather,
                note=f"cel ({target[0]:.0f}, {target[1]:.0f}, {th:.0f}), wybór z obiektami (MCP etap 2b)",
                visibility=vis)


def viewpoint(land: LandIndex, cx: int, cy: int, target: Optional[tuple[float, float]] = None,
              distance: float = 700.0, eye: float = 128.0, hour: float = 12.0, weather: Optional[str] = "Clear",
              shot_id: Optional[str] = None, density: Optional[Callable[[float, float], float]] = None) -> Shot:
    """Kamera patrzy na `target` (domyślnie: najgęstszy teksel komórki wg `density`, inaczej środek komórki)
    z odległości `distance`, z kierunku (co 22,5°), w którym kamera stoi nad wodą, teren nie zasłania celu
    i kamera jest jak najniżej względem celu."""
    if target is None:
        target = pick_target(cx, cy, density)
    tx, ty = target
    th = land.height_at(tx, ty) or 0.0
    best_dir = None
    for k in range(16):
        a = k * math.pi / 8
        dx, dy = math.sin(a), math.cos(a)                     # kurs 0 = +Y (północ), rośnie w stronę +X
        camx, camy = tx - dx * distance, ty - dy * distance
        h = land.height_at(camx, camy)
        if h is None or h <= 0:
            continue
        score = (th - h) * 3.0 if h < th else (h - th)    # kamera poniżej celu patrzy w zbocze — kara
        score += 500.0 * _view_blocked(land, camx, camy, h + eye, a, distance, th + 30.0)
        if best_dir is None or score < best_dir[0]:
            best_dir = (score, a, camx, camy, h)
    if best_dir is None:
        best_dir = (0.0, 0.0, tx, ty - distance, max(th, 0.0))
    _, heading, camx, camy, h = best_dir
    camz = h + eye
    down = max(math.atan2(camz - (th + 30.0), distance), 0.08)   # zawsze lekko w dół (trawa w kadrze)
    px, py = camx - math.sin(heading) * 250.0, camy - math.cos(heading) * 250.0
    # Konwencja API Lua (camerabindings.cpp: setYaw(v) → Camera::setYaw(−v), setPitch(v) → Camera::setPitch(−v);
    # Camera: setYaw(−rot[2]), setPitch(−rot[0])), czyli jak rot obiektu: yaw = kurs, pitch > 0 = w dół.
    # MCP 0.5.0–0.5.1 negował oba kąty drugi raz (kamera patrzyła lustrzanie względem osi Y i w górę).
    yaw, pitch = heading, down
    return Shot(id=shot_id or f"c{cx}_{cy}", cell=[cx, cy], camera=[round(camx, 1), round(camy, 1), round(camz, 1)],
                player=[round(px, 1), round(py, 1), round((land.height_at(px, py) or h) + 10.0, 1)],
                yaw=round(yaw, 5), pitch=round(pitch, 5), hour=hour, weather=weather,
                note=f"cel ({tx:.0f}, {ty:.0f}, {th:.0f}), odległość {distance:.0f}")


# --- przygotowanie uruchomienia ---------------------------------------------------------------------------

def _write_settings(path: Path, overrides: dict) -> None:
    out = []
    for sec, kv in overrides.items():
        out.append(f"[{sec}]")
        out += [f"{k} = {v}" for k, v in kv.items()]
        out.append("")
    path.write_text("\n".join(out), encoding="utf-8")


def fallback_lines(path: Optional[str]) -> str:
    """Wartości fallback (Morrowind.ini) z pliku fallbacks.json konwertera OpenMWGodot jako linie openmw.cfg
    przebiegu (ostatni katalog konfiguracji wygrywa – ConfigurationManager łączy mapy fallback z pierwszeństwem
    późniejszego pliku). Etap 10: profil odniesienia ma tylko domyślne fallbacki OpenMW (bez burzy popiołu, zarazy,
    zamieci, z mniejszymi księżycami), a port – wartości z Morrowind.ini gracza; bez tego obraz pogody i księżyców
    porównywałby różne dane wejściowe. Puste wartości pomijane (walidator OpenMW ich nie przyjmuje)."""
    if not path:
        return ""
    values = json.loads(Path(path).read_text(encoding="utf-8")).get("values", {})
    out = [f"fallback={k},{v}" for k, v in sorted(values.items())
           if str(v).strip() and "\n" not in str(v) and "," not in str(k)]
    return "\n".join(out) + ("\n" if out else "")


def _options_settings(options: Optional[dict]) -> dict:
    """Nadpisania settings.cfg z opcji kolejki ujęć (np. {"resolution": [3440, 1440]})."""
    out = {sec: dict(kv) for sec, kv in SETTINGS_OVERRIDES.items()}
    res = (options or {}).get("resolution")
    if res:
        out["Video"]["resolution x"], out["Video"]["resolution y"] = str(int(res[0])), str(int(res[1]))
    # dodatkowe ustawienia przebiegu OpenMW (np. {"Fog": {"exponential fog": "false"}} – mgła jak w porcie)
    for sec, kv in ((options or {}).get("openmw_settings") or {}).items():
        out.setdefault(sec, {}).update({k: str(v) for k, v in kv.items()})
    return out


def _official_profile(env, options: Optional[dict]) -> str:
    """Profil OpenMW porównywany w tym przebiegu (options["profiles"] – lista profili przebiegu), wg niego
    ustawienia portu; bez listy – official-ref."""
    for p in (options or {}).get("profiles") or []:
        if env.cfg.get("profiles", {}).get(p, {}).get("target") == "official":
            return p
    return "official-ref"


def prepare_external(env, profile: str, shots: list[Shot], run_dir: Path, options: Optional[dict] = None) -> dict:
    """Profil "target": "external" – inny silnik (np. OpenMWGodot) z własnym programem zrzutów. MCP przekazuje
    listę ujęć (shots.json, ta sama konwencja kamery) i odbiera <katalog>/shot-<id>.png + result.json
    {"shots": [{"id", "file", "method"}], "errors": [...]}. Polecenie: "command" + {shots} {out} w "args"."""
    prof = env.cfg["profiles"][profile]
    base = run_dir / profile
    base.mkdir(parents=True, exist_ok=True)
    shot_dicts = [asdict(s) for s in shots]
    res = (options or {}).get("resolution")
    # ustawienia renderowania jak profil odniesienia (z nadpisaniami przebiegu OpenMW), potem jawne port_settings
    common = profiles.port_render_settings(env, (options or {}).get("ref_profile") or _official_profile(env, options),
                                           (options or {}).get("openmw_settings"))
    common.update((options or {}).get("port_settings") or {})    # np. zasięg widzenia jak profil OpenMW
    if res:                                       # rozdzielczość portu jak OpenMW (ustawienia portu dla ujęcia)
        common["resolution"] = f"{int(res[0])}x{int(res[1])}"
    if common:
        for d in shot_dicts:
            d["port_settings"] = {**common, **(d.get("port_settings") or {})}
    (base / "shots.json").write_text(json.dumps({"shots": shot_dicts}, ensure_ascii=False, indent=1),
                                     encoding="utf-8")
    subst = {"shots": str(base / "shots.json"), "out": str(base)}
    for k, v in prof.get("paths", {}).items():
        subst[k] = str(env.p(v))
    cmd = [str(c).format(**subst) for c in prof["command"]]
    plan = {"profile": profile, "target": "external", "kind": "external", "cmd": cmd, "cwd": str(base), "env": {},
            "run_dir": str(base), "log": str(base / "stdout.log"), "screenshots": str(base),
            "shots": [asdict(s) for s in shots], "resolution": list(res) if res else None}
    (base / "plan.json").write_text(json.dumps(plan, ensure_ascii=False, indent=1), encoding="utf-8")
    return plan


def run_external(plan: dict, timeout: float, popen=subprocess.Popen) -> dict:
    base = Path(plan["run_dir"])
    res_file = base / "result.json"
    res_file.unlink(missing_ok=True)
    out = open(base / "runner.log", "w", encoding="utf-8")
    proc = popen(plan["cmd"], cwd=plan["cwd"], env=engine_env(plan["env"]), stdout=out, stderr=subprocess.STDOUT)
    try:
        code = proc.wait(timeout=timeout * max(1, len(plan["shots"])))
        status = "done" if code == 0 else f"process exited ({code})"
    except subprocess.TimeoutExpired:
        proc.terminate()
        status = "timeout"
    finally:
        out.close()
    data = json.loads(res_file.read_text(encoding="utf-8")) if res_file.is_file() else {"shots": [], "errors": []}
    res = {"profile": plan["profile"], "status": status, "shots": data.get("shots", []), "log": plan["log"],
           "errors": data.get("errors", []), "engine_bounds": 0}
    (base / "result_mcp.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    return res


def prepare(env, profile: str, shots: list[Shot], run_dir: Path, timing: Optional[dict] = None,
            start_cell: str = "Balmora", options: Optional[dict] = None) -> dict:
    """options (kolejka ujęć): {"resolution": [w, h], "no_focus": true} – zrzut OpenMW bez aktywowania okna."""
    prof = env.cfg["profiles"][profile]
    if prof.get("target") == "external":
        return prepare_external(env, profile, shots, run_dir, options)
    eff = profiles.effective(env, profile)
    base = run_dir / profile
    cfg, data, ud = base / "cfg", base / "data", base / "userdata"
    for d in (cfg, data / "scripts/rlf_capture", ud / "data", ud / "screenshots"):
        d.mkdir(parents=True, exist_ok=True)
    shutil.copy2(LUA_DIR / "rlf_capture.omwscripts", data / "rlf_capture.omwscripts")
    for f in ("global.lua", "player.lua", "actor.lua"):
        shutil.copy2(LUA_DIR / "scripts/rlf_capture" / f, data / "scripts/rlf_capture" / f)
    (data / "scripts/rlf_capture/scenario.lua").write_text(scenario_lua(shots, {**DEFAULT_TIMING, **(timing or {})}),
                                                           encoding="utf-8")
    (cfg / "openmw.cfg").write_text(f'data="{data}"\ncontent=rlf_capture.omwscripts\n'
                                    + fallback_lines((options or {}).get("fallbacks_json")), encoding="utf-8")
    _write_settings(cfg / "settings.cfg", _options_settings(options))
    user_cfg = Path(eff["user_config_dir"])
    copied = []
    for name in COPY_USER_FILES:
        if (user_cfg / name).is_file():
            shutil.copy2(user_cfg / name, cfg / name)
            copied.append(name)
    cmd, cwd, run_env = engine_command(env, profile, cfg, ud, base, start_cell)
    plan = {"profile": profile, "target": eff["target"], "cmd": cmd, "cwd": cwd, "env": run_env,
            "run_dir": str(base), "log": str(cfg / "openmw.log"), "screenshots": str(ud / "screenshots"),
            "copied_user_files": copied, "shots": [asdict(s) for s in shots],
            "no_focus": bool((options or {}).get("no_focus")),
            "resolution": list((options or {}).get("resolution") or [int(SETTINGS_OVERRIDES["Video"]["resolution x"]),
                                                                     int(SETTINGS_OVERRIDES["Video"]["resolution y"])])}
    (base / "plan.json").write_text(json.dumps(plan, ensure_ascii=False, indent=1), encoding="utf-8")
    return plan


def engine_command(env, profile: str, cfg: Path, ud: Path, base: Path, start_cell: str = "Balmora"):
    """Polecenie uruchomienia silnika profilu z katalogiem konfiguracji `cfg` jako OSTATNIM (log, ustawienia)
    i własnym user-data. Zwraca (cmd, cwd, env)."""
    eff = profiles.effective(env, profile)
    prof = env.cfg["profiles"][profile]
    common = ["--skip-menu", f"--start={start_cell}", "--no-sound", f"--user-data={ud}"]
    run_env = {"SDL_VIDEODRIVER": "x11"}
    if eff["target"] == "official":
        cli = prof.get("cli", {})
        cfgs = [str(env.p(c)) for c in cli.get("config", [])] + [str(cfg)]
        # fallback-x11 w uprawnieniach aplikacji ukrywa X11 w sesji Wayland mimo --socket=x11 — wyłączamy go
        # (i Wayland) tylko na czas tego uruchomienia; bez 'flatpak override'.
        cmd = ["flatpak", "run", "--nosocket=wayland", "--nosocket=fallback-x11", "--socket=x11",
               "--env=SDL_VIDEODRIVER=x11", "--command=openmw",
               env.target("official")["app_id"], "--replace=config"] + [f"--config={c}" for c in cfgs] + common
        if cli.get("data-local"):
            cmd.append(f"--data-local={env.p(cli['data-local'])}")
        cwd = str(base)
    else:
        bin_dir = env.p(prof["binary_dir"])
        dirs = [str(Path(d)) for d in eff["active_config_dirs"]] + [str(cfg)]
        cmd = [str(bin_dir / "openmw"), "--replace=config"] + [f"--config={d}" for d in dirs] + common
        cwd = str(bin_dir)
    return cmd, cwd, run_env


# --- uruchomienie i zrzuty --------------------------------------------------------------------------------

def _xauth_candidates(runtime_dir: Path, home: Path) -> list[Path]:
    """Pliki autoryzacji X11 sesji: XWayland GNOME (mutter), KDE/SDDM (xauth_*), GDM, ~/.Xauthority."""
    out: list[Path] = []
    for pattern in (".mutter-Xwaylandauth.*", "xauth_*", "gdm/Xauthority", ".Xauthority"):
        out += [p for p in runtime_dir.glob(pattern) if p.is_file()]
    if (home / ".Xauthority").is_file():
        out.append(home / ".Xauthority")
    return out


def x11_env(environ: Optional[dict] = None, runtime_dir: Optional[Path] = None,
            home: Optional[Path] = None) -> dict:
    """Uzupełnia DISPLAY/XAUTHORITY, gdy serwer MCP wystartował bez nich (np. z sesji Wayland bez zmiennych X11):
    bez XAUTHORITY XWayland odrzuca połączenie („Authorization required”) i SDL zgłasza „x11 not available”.
    Zmienne ustawione i wskazujące na istniejący plik zostają bez zmian; nic nie jest zapisywane ani czytane."""
    environ = os.environ if environ is None else environ
    extra: dict = {}
    if not environ.get("DISPLAY"):
        extra["DISPLAY"] = ":0"
    xa = environ.get("XAUTHORITY")
    if not xa or not Path(xa).is_file():
        rd = runtime_dir or Path(environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
        cands = _xauth_candidates(rd, home or Path(environ.get("HOME") or Path.home()))
        if cands:
            extra["XAUTHORITY"] = str(max(cands, key=lambda p: p.stat().st_mtime))
    return extra


def engine_env(plan_env: dict) -> dict:
    """Środowisko procesu silnika: bieżące + uzupełnienie X11 + zmienne planu."""
    return {**os.environ, **x11_env(), **plan_env}


def write_x11_diag(base: Path) -> None:
    """Diagnostyka X11 przebiegu (nazwy zmiennych i ścieżki – bez zawartości plików autoryzacji)."""
    try:
        rd = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
        names = sorted(p.name for p in rd.iterdir()) if rd.is_dir() else None
        diag = {k: os.environ.get(k) for k in ("DISPLAY", "WAYLAND_DISPLAY", "XAUTHORITY", "XDG_RUNTIME_DIR")}
        diag.update({"uid": os.getuid(), "runtime_dir": str(rd), "runtime_entries": names, "added": x11_env()})
        (base / "x11_env.json").write_text(json.dumps(diag, ensure_ascii=False, indent=1), encoding="utf-8")
    except OSError:
        pass


def _x(cmd: list[str], timeout: float = 10.0) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env={**os.environ, **x11_env()})


def find_window(timeout: float = 15.0) -> Optional[str]:
    end = time.time() + timeout
    while time.time() < end:
        r = _x(["xdotool", "search", "--onlyvisible", "--name", "^OpenMW"], 5)
        ids = [w for w in r.stdout.split() if w.strip()]
        if ids:
            return ids[-1]
        time.sleep(0.5)
    return None


def grab(window: Optional[str], shots_dir: Path, dest: Path, wait: float = 5.0, no_focus: bool = False) -> str:
    """F12 w oknie gry (zrzut silnika); gdy plik się nie pojawi — import -window. Zwraca użytą metodę.
    no_focus: okno nie jest aktywowane – F12 wysłany wprost do okna (XSendEvent, `key --window`), więc klawiatura
    i mysz użytkownika zostają przy jego oknach; metoda z sufiksem „-nofocus”."""
    before = set(shots_dir.glob("*"))
    if window and no_focus:
        _x(["xdotool", "key", "--window", window, "F12"], 5)
        end = time.time() + wait
        while time.time() < end:
            new = [p for p in set(shots_dir.glob("*")) - before if p.stat().st_size > 0]
            if new:
                time.sleep(0.5)
                shutil.move(str(max(new, key=lambda p: p.stat().st_mtime)), dest)
                return "engine-F12-nofocus"
            time.sleep(0.2)
        r = _x(["import", "-window", window, str(dest)], 15)
        return "import-window-nofocus" if r.returncode == 0 and dest.is_file() else "failed"
    if window:
        _x(["xdotool", "windowactivate", "--sync", window], 5)
        time.sleep(0.3)
        _x(["xdotool", "key", "--clearmodifiers", "F12"], 5)
        end = time.time() + wait
        while time.time() < end:
            new = [p for p in set(shots_dir.glob("*")) - before if p.stat().st_size > 0]
            if new:
                time.sleep(0.5)                                # dokończenie zapisu
                shutil.move(str(max(new, key=lambda p: p.stat().st_mtime)), dest)
                return "engine-F12"
            time.sleep(0.2)
        r = _x(["import", "-window", window, str(dest)], 15)
        if r.returncode == 0 and dest.is_file():
            return "import-window"
    return "failed"


def run(plan: dict, timeout: float = 300.0, popen=subprocess.Popen, grabber=grab, window_finder=find_window) -> dict:
    log = Path(plan["log"])
    if log.exists():
        log.unlink()
    base = Path(plan["run_dir"])
    out = open(base / "stdout.log", "w", encoding="utf-8")
    write_x11_diag(base)
    proc = popen(plan["cmd"], cwd=plan["cwd"], env=engine_env(plan["env"]), stdout=out,
                 stderr=subprocess.STDOUT)
    results, seen, window, status = [], 0, None, "timeout"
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
                        kw = {"no_focus": True} if plan.get("no_focus") else {}
                        method = grabber(window, Path(plan["screenshots"]), dest, **kw)
                        results.append({"id": sid, "file": str(dest) if dest.is_file() else None, "method": method})
                    elif DONE in line:
                        status = "done"
                seen = len(lines)
            if status == "done" or proc.poll() is not None:
                if status != "done":
                    status = f"process exited ({proc.returncode})"
                break
            time.sleep(0.25)
    finally:
        if proc.poll() is None:
            try:
                proc.wait(timeout=15)
            except subprocess.TimeoutExpired:
                proc.terminate()
        out.close()
    errors = []
    if log.is_file():
        errors = [l for l in log.read_text(encoding="utf-8", errors="replace").splitlines()
                  if " E] " in l or "RLF_CAPTURE WARN" in l or "Lua error" in l or "[E]" in l][:20]
    bounds = parse_bounds(log) if log.is_file() else []
    if bounds:
        (base / "bounds.json").write_text(json.dumps(bounds, ensure_ascii=False), encoding="utf-8")
    res = {"profile": plan["profile"], "status": status, "shots": results, "log": str(log), "errors": errors,
           "engine_bounds": len(bounds)}
    (base / "result.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    return res


BBOX = "RLF_BBOX "


def parse_bounds(log: Path) -> list[dict]:
    """Granice obiektów z silnika (Lua getBoundingBox) zapisane przez skrypt ujęć: środek, połowa rozmiaru, pozycja."""
    out = []
    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        if BBOX not in line:
            continue
        f = line.split(BBOX, 1)[1].split()
        if len(f) < 13:
            continue
        try:
            nums = [float(v) for v in f[-9:]]
        except ValueError:
            continue
        out.append({"shot": f[0], "type": f[1], "id": f[2], "record": " ".join(f[3:-9]),
                    "center": nums[0:3], "half": nums[3:6], "position": nums[6:9]})
    return out


def pick_target(cx: int, cy: int, density: Optional[Callable[[float, float], float]]) -> tuple[float, float]:
    """Najgęstszy teksel komórki (bez dwóch tekseli przy krawędziach) albo środek komórki."""
    best, tx, ty = -1.0, (cx + 0.5) * CELL, (cy + 0.5) * CELL
    if density is not None:
        for j in range(2, 14):
            for i in range(2, 14):
                x, y = (cx + (i + 0.5) / 16) * CELL, (cy + (j + 0.5) / 16) * CELL
                v = density(x, y)
                if v > best:
                    best, tx, ty = v, x, y
    return tx, ty


def new_run_dir(env, label: str = "") -> Path:
    stamp = dt.datetime.now().strftime("%Y-%m-%d-%H%M%S")
    d = env.p("Raporty/mcp/zrzuty") / (stamp + (f"-{label}" if label else ""))
    d.mkdir(parents=True, exist_ok=True)
    return d


# --- porównanie obrazów -----------------------------------------------------------------------------------

def _vegetation_ratio(img) -> float:
    """Udział pikseli „roślinnych” (zieleń/oliwka: G dominuje, umiarkowana jasność) w dolnych 2/3 obrazu."""
    w, h = img.size
    raw = img.crop((0, h // 3, w, h)).convert("RGB").resize((320, max(1, int(320 * (h * 2 / 3) / w)))).tobytes()
    n = len(raw) // 3
    veg = 0
    for i in range(0, n * 3, 3):
        r, g, b = raw[i], raw[i + 1], raw[i + 2]
        if g > r * 0.95 and g > b * 1.08 and 25 < g < 235:
            veg += 1
    return veg / max(n, 1)


def geometry_check(sizes: dict, requested: Optional[list], tol: int = 4) -> dict:
    """Etap 10: ujęcia porównywalne tylko przy rozmiarze obrazu równym żądanej rozdzielczości. OpenMW w oknie
    (window mode 2) liczy rzut dla żądanej wysokości, a menedżer okien przycina okno do obszaru roboczego
    (3440×1440 → 3440×1331 pod panelem KDE): zrzut obejmuje wtedy węższy kąt (pionowo 56,2° zamiast 60°), port
    renderuje pełne 60° w przyciętym oknie – obraz OpenMW powiększony o 1440/1331 (2026-12-15, mur Pelagiadu)."""
    bad = []
    if requested:
        for k, (w, h) in sizes.items():
            if abs(w - int(requested[0])) > tol or abs(h - int(requested[1])) > tol:
                bad.append(f"{k}: obraz {w}x{h} ≠ żądane {int(requested[0])}x{int(requested[1])} "
                           "(okno przycięte – zmniejsz rozdzielczość do obszaru roboczego ekranu)")
    vals = list(sizes.values())
    if len(vals) >= 2 and any(abs(v[0] - vals[0][0]) > tol or abs(v[1] - vals[0][1]) > tol for v in vals[1:]):
        bad.append(f"różne rozmiary ujęć: {sizes}")
    return {"ok": not bad, "problems": bad}


def compare(a: Path, b: Path, out: Path, labels=("official", "fork"), requested: Optional[list] = None) -> dict:
    try:
        from PIL import Image, ImageChops, ImageDraw, ImageStat
    except ImportError:
        return {"error": "brak Pillow — zainstaluj: .venv/bin/pip install -e '.[capture]'"}
    ia, ib = Image.open(a).convert("RGB"), Image.open(b).convert("RGB")
    geom = geometry_check({labels[0]: ia.size, labels[1]: ib.size}, requested)
    if ia.size != ib.size:
        ib = ib.resize(ia.size)
    diff = ImageChops.difference(ia, ib)
    stat = ImageStat.Stat(diff)
    w, h = ia.size
    sheet = Image.new("RGB", (w * 2, h + 40), (20, 20, 20))
    sheet.paste(ia, (0, 40))
    sheet.paste(ib, (w, 40))
    d = ImageDraw.Draw(sheet)
    d.text((10, 10), f"{labels[0]}: {a.name}", fill=(255, 255, 255))
    d.text((w + 10, 10), f"{labels[1]}: {b.name}", fill=(255, 255, 255))
    sheet.save(out)
    va, vb = _vegetation_ratio(ia), _vegetation_ratio(ib)
    return {"sheet": str(out), "size": [w, h], "mean_abs_diff_rgb": [round(x, 2) for x in stat.mean],
            "vegetation_ratio": {labels[0]: round(va, 4), labels[1]: round(vb, 4)},
            "vegetation_delta": round(vb - va, 4), "geometry": geom, "comparable": geom["ok"]}


# --- przebieg w tle: python -m openmw_mcp.capture <run_dir> ---------------------------------------------

def npc_shot(ref: dict, shot_id: str, distance: float = 230.0, eye: float = 105.0, look: float = 85.0,
             hour: float = 12.0, weather: Optional[str] = "Clear", fov: Optional[float] = 55.0,
             side: float = 0.0) -> Shot:
    """Ujęcie NPC z przodu (ref: {"id", "pos" [x,y,z], "rotz", "cell" [cx,cy]}): kamera w odległości distance
    w kierunku, w którym NPC patrzy (rotz = kurs; side – przesunięcie kąta), na wysokości eye nad stopami, celuje
    w punkt look nad stopami; aktor zamrożony na pozycji z danych. Gracz za kamerą."""
    x, y, z = (float(v) for v in ref["pos"])
    h = float(ref.get("rotz", 0.0)) + side
    cx, cy = x + math.sin(h) * distance, y + math.cos(h) * distance
    yaw = math.atan2(x - cx, y - cy)
    pitch = math.atan2(eye - look, distance)
    px, py = cx + math.sin(h) * 200.0, cy + math.cos(h) * 200.0
    cell = ref.get("cell") or [math.floor(x / 8192.0), math.floor(y / 8192.0)]
    return Shot(id=shot_id, cell=list(cell), camera=[round(cx, 1), round(cy, 1), round(z + eye, 1)],
                player=[round(px, 1), round(py, 1), round(z + 10.0, 1)], yaw=round(yaw, 5), pitch=round(pitch, 5),
                hour=hour, weather=weather, note=f"NPC {ref['id']} z przodu", fov=fov,
                actors=[{"id": ref["id"], "pos": [x, y, z], "rotz": float(ref.get("rotz", 0.0))}])


QUEUE_NAME = "kolejka-ujec.json"


def apply_queue(run_dir: Path, env=None) -> Optional[dict]:
    """Kolejka ujęć: <Raporty/mcp/zrzuty>/kolejka-ujec.json {"shots": [...], "timing": {...}} zastępuje ujęcia
    następnego przebiegu (np. ujęcia NPC wyliczone poza serwerem MCP, bez jego restartu). Plany profili są
    przygotowywane od nowa, a plik kolejki przenoszony do katalogu przebiegu (ślad, co zrobiono)."""
    q = run_dir.parent / QUEUE_NAME
    if not q.is_file():
        return None
    data = json.loads(q.read_text(encoding="utf-8"))
    shots = [Shot(**{k: v for k, v in s.items() if k in Shot.__dataclass_fields__}) for s in data["shots"]]
    if env is None:
        from .environment import load_env
        env = load_env()
    profiles_list = [json.loads(p.read_text(encoding="utf-8"))["profile"] for p in run_dir.glob("*/plan.json")]
    opts = {**(data.get("options") or {}), "profiles": profiles_list}   # profil odniesienia ustawień portu
    for prof in profiles_list:
        prepare(env, prof, shots, run_dir, data.get("timing"), options=opts)
    q.replace(run_dir / QUEUE_NAME)
    return {"shots": [s.id for s in shots], "profiles": profiles_list}


ROLL = "RLF_CAPTURE ROLL "


def parse_rolls(log: Path) -> dict:
    """Obrót kopuły nocy OpenMW w chwili ujęcia (skrypt rlf_capture) – {id: radiany}."""
    out = {}
    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        if ROLL in line:
            f = line.split(ROLL, 1)[1].split()
            if len(f) == 2:
                try:
                    out[f[0]] = float(f[1])
                except ValueError:
                    pass
    return out


def inject_rolls(shots_json: Path, rolls: dict) -> None:
    """Ujęcia portu dostają ten sam obrót gwiazd co OpenMW (star_roll), zanim silnik zewnętrzny wystartuje."""
    d = json.loads(shots_json.read_text(encoding="utf-8"))
    for s in d.get("shots", []):
        if s.get("id") in rolls:
            s["star_roll"] = rolls[s["id"]]
    tmp = shots_json.with_suffix(".tmp")
    tmp.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
    tmp.replace(shots_json)


def gate_plans(run_dir: Path, plans: list, env=None) -> Optional[dict]:
    """Etap 10: kamera i postać każdego ujęcia sprawdzone przed uruchomieniem silników (placement.gate_shots)
    na danych profilu OpenMW przebiegu. Wynik w run_dir/placement.json."""
    from . import placement
    prof = next((p["profile"] for p in plans if p.get("target") != "external"), None)
    if prof is None or not plans:
        return None
    try:
        if env is None:
            from .environment import load_env
            env = load_env()
        rep = placement.gate_shots(placement.scene_for_profile(env, prof), plans[0]["shots"])
    except Exception as e:  # noqa: BLE001
        rep = {"ok": False, "rejected": [f"walidacja pozycji nie powiodła się: {e}"], "points": []}
    (run_dir / "placement.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
    return rep


def run_all(run_dir: Path, timeout: float = 300.0) -> dict:
    """Uruchamia kolejno plany z run_dir/*/plan.json (najpierw official, potem fork), potem porównuje pary."""
    queued = apply_queue(run_dir)
    if queued:
        print("kolejka ujęć:", json.dumps(queued, ensure_ascii=False))
    order = {"official": 0, "fork": 1, "external": 2}
    plans = sorted((json.loads(p.read_text(encoding="utf-8")) for p in run_dir.glob("*/plan.json")),
                   key=lambda p: order.get(p["target"], 3))
    gate = gate_plans(run_dir, plans)
    if gate is not None and not gate["ok"]:
        summary = {"run_dir": str(run_dir), "status": "rejected_positions", "rejected": gate["rejected"],
                   "results": {}, "comparisons": [], "finished": dt.datetime.now().isoformat(timespec="seconds")}
        (run_dir / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=1), encoding="utf-8")
        (run_dir / "progress.json").write_text(json.dumps({"running": None, "finished": [], "rejected": True}),
                                               encoding="utf-8")
        return summary
    progress = run_dir / "progress.json"
    done = {}
    rolls: dict = {}
    for plan in plans:
        progress.write_text(json.dumps({"running": plan["profile"], "finished": list(done)}), encoding="utf-8")
        if plan.get("kind") == "external" and rolls:
            inject_rolls(Path(plan["run_dir"]) / "shots.json", rolls)
        done[plan["profile"]] = run_external(plan, timeout) if plan.get("kind") == "external" else run(plan, timeout)
        if plan.get("kind") != "external" and Path(plan["log"]).is_file():
            rolls = rolls or parse_rolls(Path(plan["log"]))
    comparisons = []
    # odniesienie = pierwszy profil (oficjalny OpenMW, jeśli jest); porównanie z każdym kolejnym
    if len(plans) >= 2:
        a = plans[0]["profile"]
        fa = {s["id"]: s["file"] for s in done[a]["shots"] if s["file"]}
        for other in plans[1:]:
            b = other["profile"]
            fb = {s["id"]: s["file"] for s in done[b]["shots"] if s["file"]}
            for sid in sorted(set(fa) & set(fb)):
                name = f"compare-{sid}.png" if len(plans) == 2 else f"compare-{sid}-{b}.png"
                comparisons.append({"id": sid, "pair": [a, b],
                                    **compare(Path(fa[sid]), Path(fb[sid]), run_dir / name, labels=(a, b),
                                              requested=plans[0].get("resolution"))})
    summary = {"run_dir": str(run_dir), "results": done, "comparisons": comparisons,
               "finished": dt.datetime.now().isoformat(timespec="seconds")}
    (run_dir / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=1), encoding="utf-8")
    progress.write_text(json.dumps({"running": None, "finished": list(done)}), encoding="utf-8")
    return summary


def status(run_dir: Path) -> dict:
    out = {"run_dir": str(run_dir)}
    for name in ("progress.json", "summary.json"):
        p = run_dir / name
        if p.is_file():
            out[name.split(".")[0]] = json.loads(p.read_text(encoding="utf-8"))
    out["files"] = sorted(str(p.relative_to(run_dir)) for p in run_dir.rglob("*.png"))
    return out


if __name__ == "__main__":
    import sys
    rd = Path(sys.argv[1])
    print(json.dumps(run_all(rd, float(sys.argv[2]) if len(sys.argv) > 2 else 300.0), ensure_ascii=False, indent=1))
