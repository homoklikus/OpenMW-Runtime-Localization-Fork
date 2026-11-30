"""Daleki teren (etap 10, roadmapa 2.5): dane terenu wszystkich komórek zewnętrznych w jednym pliku binarnym
dla MWDistantLand (odpowiednik Terrain::Storage w QuadTreeWorld OpenMW – kawałki terenu poza aktywną siatką).

world/distant/land.json – nagłówek: granice siatki komórek, wspólna paleta tekstur terenu, indeks komórek,
                          układ bloku; world/distant/land.bin – bloki komórek w kolejności indeksu:
  wysokości f32 65×65 [m], normalne i8 65×65×3 (układ Godota), kolory u8 65×65×3, indeksy palety u16 16×16
  (wiersze od południa, jak w world/terrain/<x>_<y>.json). Tylko lokalnie – dane z gry gracza.
"""
from __future__ import annotations

import base64
import json
from pathlib import Path

import numpy as np

N = 65
BLOCK = N * N * 4 + N * N * 3 + N * N * 3 + 16 * 16 * 2


def _arr(b64, dtype, shape, default):
    if not b64:
        return np.full(shape, default, dtype)
    a = np.frombuffer(base64.b64decode(b64), dtype=dtype)
    return a.reshape(shape) if a.size == int(np.prod(shape)) else np.full(shape, default, dtype)


def export(terrain_json: dict, wdir: Path, write_json) -> dict:
    """terrain_json: (x, y) → słownik jak terrain_to_json. Zwraca statystykę."""
    cells = sorted(g for g, t in terrain_json.items() if t.get("heights_f32_b64"))
    ddir = Path(wdir) / "distant"
    if not cells:
        return {"cells": 0}
    ddir.mkdir(parents=True, exist_ok=True)
    palette: list[str] = []
    pidx: dict[str, int] = {}
    index = {}
    hmin, hmax = {}, {}
    with open(ddir / "land.bin.tmp", "wb") as f:
        for i, g in enumerate(cells):
            t = terrain_json[g]
            h = _arr(t.get("heights_f32_b64"), "<f4", (N, N), 0.0)
            nrm = _arr(t.get("normals_i8_b64"), np.int8, (N, N, 3), 0)
            if not t.get("normals_i8_b64"):
                nrm[..., 1] = 127
            col = _arr(t.get("colors_u8_b64"), np.uint8, (N, N, 3), 255)
            grid = _arr(t.get("texture_grid_u8_b64"), np.uint8, (16, 16), 0)
            pal = t.get("texture_palette") or [""]
            remap = []
            for p in pal:
                if p not in pidx:
                    pidx[p] = len(palette)
                    palette.append(p)
                remap.append(pidx[p])
            tex = np.array(remap, np.uint16)[np.clip(grid, 0, len(remap) - 1)]
            f.write(h.astype("<f4").tobytes())
            f.write(nrm.astype(np.int8).tobytes())
            f.write(col.astype(np.uint8).tobytes())
            f.write(tex.astype("<u2").tobytes())
            index[f"{g[0]}_{g[1]}"] = i
            hmin[f"{g[0]}_{g[1]}"] = round(float(h.min()), 3)
            hmax[f"{g[0]}_{g[1]}"] = round(float(h.max()), 3)
    (ddir / "land.bin.tmp").replace(ddir / "land.bin")          # zapis atomowy
    xs = [g[0] for g in cells]
    ys = [g[1] for g in cells]
    write_json(ddir / "land.json", {
        "format": "mwgodot-distant", "version": 1, "verts": N, "block_bytes": BLOCK,
        "layout": {"heights_f32": 0, "normals_i8": N * N * 4, "colors_u8": N * N * 7, "textures_u16": N * N * 10},
        "bounds": [min(xs), min(ys), max(xs), max(ys)], "palette": palette, "cells": index,
        "height_min": hmin, "height_max": hmax})
    return {"cells": len(cells), "palette": len(palette), "bytes": len(cells) * BLOCK}


def load_header(wdir: Path) -> dict:
    return json.loads((Path(wdir) / "distant" / "land.json").read_text(encoding="utf-8"))
