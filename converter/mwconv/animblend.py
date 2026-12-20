"""Etap 11B: reguły płynnych przejść animacji z modów (OpenMW 0.51: [Game] smooth animation transitions,
components/sceneutil/animblendrules.cpp, components/resource/animblendrulesmanager.cpp).

Pliki konfiguracji: globalny animations/animation-config.yaml (aktorzy) i plik obok animacji modelu
(meshes/…/xbase_anim.yaml – ta sama nazwa co .kf, rozszerzenie .yaml albo .json). Konwerter zbiera je z katalogów
danych w kolejności VFS (późniejszy wygrywa) do world/anim_blend.json: {ścieżka VFS małymi literami: tekst}.
Tekst parsuje gra (mw_anim_blend_rules.gd) – tak jak OpenMW czyta plik w chwili ładowania animacji.
"""
from __future__ import annotations

import os
from pathlib import Path

ROOTS = ("animations", "meshes")
EXTS = (".yaml", ".json")


def collect(data_dirs: list) -> dict:
    files: dict[str, str] = {}
    for d in data_dirs:
        base = Path(d)
        if not base.is_dir():
            continue
        for entry in base.iterdir():
            if not entry.is_dir() or entry.name.lower() not in ROOTS:
                continue
            for dirpath, _dirs, names in os.walk(entry):
                for n in names:
                    if not n.lower().endswith(EXTS):
                        continue
                    p = Path(dirpath) / n
                    key = p.relative_to(base).as_posix().lower()
                    try:
                        files[key] = p.read_text(encoding="utf-8")
                    except (OSError, UnicodeDecodeError):
                        continue
    return files


def export(cfg, wdir: Path, write_json) -> dict:
    files = collect(list(cfg.data_dirs))
    path = Path(wdir) / "anim_blend.json"
    if files:
        write_json(path, {"format": "mwgodot-anim-blend", "version": 1, "files": files})
    elif path.exists():
        path.unlink()
    return {"files": len(files)}
