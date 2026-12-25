"""Uruchamianie gry i Construction Set: wykrywanie Godota, polecenia (listy argumentów, bez powłoki),
blokady instancji na profil, plik ustawień dla Runtime."""

from __future__ import annotations

import os
import shlex
import shutil
import platform
import subprocess
import sys
import time
from pathlib import Path

from .jsonio import read_json, write_json
from .settings import validate_game


def find_godot(configured: str = "", app_root: Path | None = None) -> str | None:
    cands = [configured, os.environ.get("MWGODOT_GODOT", "")]
    if app_root:
        cands += [str(app_root / "bin" / "godot"), str(app_root / "godot" / "godot")]
    for c in cands:
        if c and Path(c).is_file() and os.access(c, os.X_OK):
            return c
    # oficjalne pliki z godotengine.org położone obok projektu, np. Godot_v4.7.2-stable_linux.x86_64
    roots = [Path(app_root), Path(app_root).parent] if app_root else []
    roots.append(Path(__file__).resolve().parents[2])
    for r in roots:
        found = sorted((f for f in r.glob("Godot_v4*") if f.is_file() and os.access(f, os.X_OK)
                        and not f.name.endswith((".zip", ".tar.gz", ".tar.xz"))), key=lambda f: f.name, reverse=True)
        if found:
            return str(found[0])
    for n in ("godot", "godot4", "Godot"):
        w = shutil.which(n)
        if w:
            return w
    return None


def godot_version(godot: str, timeout: float = 10.0) -> str | None:
    try:
        r = subprocess.run([godot, "--version", "--headless"], capture_output=True, text=True, timeout=timeout)
        return r.stdout.strip().splitlines()[-1] if r.returncode == 0 and r.stdout.strip() else None
    except (OSError, subprocess.TimeoutExpired):
        return None


def find_project(configured: str = "", app_root: Path | None = None) -> Path | None:
    cands = [configured]
    here = Path(__file__).resolve()
    cands += [str(here.parents[2] / "godot")]           # repozytorium: converter/mwcore → ../godot
    if app_root:
        cands += [str(app_root / "godot"), str(app_root / "share" / "openmwgodot" / "godot")]
    for c in cands:
        if c and (Path(c) / "project.godot").exists():
            return Path(c)
    return None


def safe_split(extra: str) -> list[str]:
    """Dodatkowe parametry użytkownika → lista argumentów (shlex, bez wykonywania powłoki)."""
    try:
        return shlex.split(extra or "")
    except ValueError:
        return []


def project_needs_import(project: Path) -> bool:
    """Godot zna klasy skryptów (class_name) z .godot/global_script_class_cache.cfg, tworzonego przy imporcie.
    Po aktualizacji skryptów gra uruchomiona bez edytora nie widziałaby nowych klas – trzeba zaimportować."""
    project = Path(project)
    cache = project / ".godot" / "global_script_class_cache.cfg"
    if not cache.exists():
        return True
    t = cache.stat().st_mtime
    for p in project.rglob("*.gd"):
        if ".godot" in p.parts:
            continue
        if p.stat().st_mtime > t:
            return True
    return False


def import_project(godot: str, project: Path, timeout: float = 300.0) -> tuple[bool, str]:
    """`godot --headless --path P --import` – bez okna, kończy się po imporcie."""
    try:
        r = subprocess.run([godot, "--headless", "--path", str(project), "--import"], capture_output=True,
                           text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as e:
        return False, str(e)
    cache = Path(project) / ".godot" / "global_script_class_cache.cfg"
    if cache.exists():
        os.utime(cache)   # nawet gdy Godot nic nie zmienił – znacznik „zaimportowano po zmianach”
    return r.returncode == 0, (r.stdout + r.stderr)[-2000:]


INGAME_FILE = "ingame_settings.json"


def merge_ingame(pdata: Path, settings: dict) -> tuple[dict, bool]:
    """Ustawienia zmienione w grze (Esc → Ustawienia; plik <dane profilu>/ingame_settings.json) → ustawienia
    profilu. Zwraca (scalone, czy coś zmieniono). Po scaleniu plik jest zastępowany pustym (zapis atomowy, bez
    usuwania), żeby późniejsza zmiana w launcherze nie była nadpisywana starą wartością z gry."""
    f = Path(pdata) / INGAME_FILE
    d = read_json(f)
    vals = d.get("values") if isinstance(d, dict) else None
    if not isinstance(vals, dict) or not vals:
        return settings, False
    merged = validate_game({**settings, **vals})
    write_json(f, {"format": "mwgodot-ingame-settings", "version": 1, "values": {}})
    return merged, merged != validate_game(settings)


def write_runtime_settings(path: Path, settings: dict, profile_id: str, language: str) -> Path:
    write_json(path, {"format": "mwgodot-runtime-settings", "version": 1, "profile": profile_id,
                      "language": language, **validate_game(settings)})
    return path


def user_args(data: Path, base: Path, project: Path, settings: Path, profile: str, saves: Path,
              extra: list[str] | None = None) -> list[str]:
    a = [*(extra or []), f"--data={data}", f"--project={project}", f"--settings={settings}", f"--profile={profile}",
         f"--saves={saves}"]
    if Path(base).resolve() != Path(data).resolve():
        a.append(f"--base={base}")
    return a


def window_args(settings: dict | None) -> list[str]:
    """Okno od razu w trybie i rozdzielczości z ustawień (Engine::createWindow w OpenMW): pełny ekran – --fullscreen,
    okno – --resolution. Bez tego Godot tworzy okno domyślne i przełącza je dopiero w grze, a przy starcie
    z wczytaniem zapisu przejście w pełny ekran trafiało w środek wczytywania."""
    if not settings:
        return []
    mode = str(settings.get("window_mode", "windowed"))
    if mode in ("fullscreen", "exclusive"):
        return ["--fullscreen"]
    res = str(settings.get("resolution", ""))
    w, _, h = res.partition("x")
    return ["--resolution", f"{int(w)}x{int(h)}"] if w.isdigit() and h.isdigit() else []


def render_thread_args(project_dir: Path, settings: dict | None, extra: list[str]) -> list[str]:
    """Rysowanie w osobnym wątku. Tylko Linux x86_64 z biblioteką mw_platform: Godot 4.8 bez jej obejścia kończy się
    w tym trybie awarią sterownika NVIDIA przy zamykaniu gry (gdextension_platform/src/render_thread_exit_fix.cpp).
    Na innych systemach tryb nie był sprawdzony. Własny --render-thread w parametrach użytkownika ma pierwszeństwo."""
    if not settings or not settings.get("render_thread", False) or "--render-thread" in extra:
        return []
    if not (sys.platform.startswith("linux") and platform.machine() in ("x86_64", "AMD64")):
        return []
    if not any((Path(project_dir) / "bin").glob("libmw_platform.linux.*.x86_64.so")):
        return []
    return ["--render-thread", "separate"]


def game_command(godot: str, project_dir: Path, uargs: list[str], extra: str = "",
                 settings: dict | None = None) -> list[str]:
    own = safe_split(extra)
    return [godot, "--path", str(project_dir), *window_args(settings), *render_thread_args(project_dir, settings, own),
            *own, "res://main.tscn", "--", *uargs]


def editor_command(godot: str, project_dir: Path, uargs: list[str], extra: str = "") -> list[str]:
    return [godot, "-e", "--path", str(project_dir), *safe_split(extra), "--", *uargs]


class InstanceLock:
    """Blokada „jedna instancja gry/edytora na profil” (plik z PID; martwe blokady są ignorowane)."""

    def __init__(self, locks_dir: Path, kind: str, profile: str):
        self.path = Path(locks_dir) / f"{kind}-{profile}.lock"

    def holder(self) -> int | None:
        d = read_json(self.path)
        if not isinstance(d, dict):
            return None
        try:
            pid = int(d.get("pid", -1))
            os.kill(pid, 0)
            return pid
        except (ProcessLookupError, ValueError, TypeError):
            return None
        except PermissionError:
            return int(d.get("pid"))

    def acquire(self, pid: int) -> None:
        write_json(self.path, {"pid": pid, "time": time.time()})

    def release(self, pid: int | None = None) -> None:
        d = read_json(self.path)
        if pid is None or (isinstance(d, dict) and d.get("pid") == pid):
            self.path.unlink(missing_ok=True)
