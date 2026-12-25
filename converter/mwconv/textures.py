"""Konwersja tekstur gry (DDS/TGA/BMP) do PNG czytanego przez Godota (import edytora i runtime).

PNG jest formatem pośrednim (bezstratnym). Kompresję VRAM (BCn/ETC2) wykonuje Godot. Planowany
etap 2: bezpośredni zapis KTX2/BasisU przez nasz binarny Godot uruchamiany headless.
"""

from __future__ import annotations

import io
import os
from pathlib import Path

from PIL import Image


def texture_out_rel(vfs_key: str) -> str:
    """'textures/tx_a.dds' → 'textures/tx_a.png' (ścieżka względna w katalogu wyników)."""
    base, _ = os.path.splitext(vfs_key)
    return base + ".png"


EXT_PRIORITY = {".dds": 0, ".tga": 1, ".bmp": 2}


def dedupe_textures(keys) -> set:
    """Kilka plików źródłowych → ten sam plik wynikowy (tx_a.dds i tx_a.tga → tx_a.png): zostaje jeden,
    z pierwszeństwem .dds jak w grze. Bez tego dwa zadania pisały ten sam PNG naraz."""
    best: dict = {}
    for k in keys:
        rel = texture_out_rel(k).lower()
        cur = best.get(rel)
        if cur is None or EXT_PRIORITY.get(os.path.splitext(k)[1], 9) < EXT_PRIORITY.get(os.path.splitext(cur)[1], 9):
            best[rel] = k
    return set(best.values())


def _tga_palette(data: bytes) -> Image.Image:
    """TGA z paletą (typ 1 i 9), której Pillow nie czyta (32-bitowa paleta) – jak ReaderWriterTGA z OSG."""
    idlen, _cmap, typ = data[0], data[1], data[2]
    first, count, depth = int.from_bytes(data[3:5], "little"), int.from_bytes(data[5:7], "little"), data[7]
    w, h, bpp, desc = int.from_bytes(data[12:14], "little"), int.from_bytes(data[14:16], "little"), data[16], data[17]
    if typ not in (1, 9) or bpp != 8 or depth not in (15, 16, 24, 32) or not w or not h:
        raise ValueError(f"nieobsługiwany TGA (typ {typ}, paleta {depth}, {bpp} bpp)")
    size = (depth + 7) // 8
    p = 18 + idlen
    pal = []
    for i in range(count):
        e = data[p + i * size:p + (i + 1) * size]
        if size == 2:
            v = int.from_bytes(e, "little")
            pal.append((((v >> 10) & 31) * 255 // 31, ((v >> 5) & 31) * 255 // 31, (v & 31) * 255 // 31, 255))
        else:
            pal.append((e[2], e[1], e[0], e[3] if size == 4 else 255))
    p += count * size
    if typ == 1:
        idx = data[p:p + w * h]
    else:
        idx = bytearray()
        while len(idx) < w * h:
            c = data[p]
            if c & 0x80:
                idx += data[p + 1:p + 2] * ((c & 0x7F) + 1)
                p += 2
            else:
                idx += data[p + 1:p + 2 + c]
                p += 2 + c
        idx = bytes(idx[:w * h])
    if len(idx) < w * h:
        raise ValueError("ucięty TGA")
    black = (0, 0, 0, 255)
    img = Image.new("RGBA", (w, h))
    img.putdata([pal[i - first] if 0 <= i - first < count else black for i in idx])
    if not desc & 0x20:
        img = img.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    if desc & 0x10:
        img = img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return img


def convert_texture(data: bytes, out_path: Path) -> dict:
    try:
        img = Image.open(io.BytesIO(data))
        img.load()
    except (ValueError, OSError):
        if len(data) < 18 or data[2] not in (1, 9):
            raise
        img = _tga_palette(data)
    has_alpha = False
    if img.mode in ("RGBA", "LA", "PA") or (img.mode == "P" and "transparency" in img.info):
        img = img.convert("RGBA")
        lo, _hi = img.getchannel("A").getextrema()
        has_alpha = lo < 255
        if not has_alpha:
            img = img.convert("RGB")
    elif img.mode != "RGB":
        img = img.convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    # unikalny plik tymczasowy na proces – równoległe zadania nie mogą pisać do tego samego pliku
    tmp = out_path.with_name(f".{out_path.stem}.{os.getpid()}.{os.urandom(4).hex()}.tmp.png")
    try:
        img.save(tmp, "PNG", compress_level=3)
        os.replace(tmp, out_path)
    finally:
        if tmp.exists():
            tmp.unlink()
    return {"width": img.width, "height": img.height, "has_alpha": has_alpha, "mode": img.mode}
