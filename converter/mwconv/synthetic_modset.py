"""Duże syntetyczne zestawy modów (etap 11, pkt 6) – generator plików zawartości o znanym wyniku scalania.

Nie zastępuje testów prawdziwych dużych modów (Patch for Purists, Tamriel Data, Tamriel Rebuilt): sprawdza
semantykę i skalę (setki pluginów, łańcuchy masterów, nadpisania, usunięcia, wspólne komórki i tematy dialogów,
konflikty plików), nie zawartość konkretnych modów.

Układ: `ms_base.esm` (MISC misc_shared, LEVI l_shared, statyka, komórka „Shared Hall” z 2 obiektami, temat
„shared_topic” z jedną odpowiedzią) + `ms_mod_000.esp` … `ms_mod_{n-1}.esp`. Mod i:
* master: ms_base.esm, a gdy i % 5 != 0 także ms_mod_{i-1}.esp (łańcuchy po 5);
* MISC misc_shared z wartością 1000 + i (nadpisanie – wygrywa ostatni w kolejności), nowy MISC misc_mod_i;
* i % 7 == 6 (i ≥ 1): usuwa misc_mod_{i-1} (DELE) – działa, bo mod i-1 jest wcześniej;
* LEVI l_shared = [misc_mod_i] (cały rekord zastępowany, bez scalania);
* nowa komórka zewnętrzna (100 + i, 0) z 3 obiektami; jeden obiekt w „Shared Hall” (scalanie komórek);
* odpowiedź si_i w „shared_topic” wstawiona za si_{i-1} (PNAM) – kolejność odpowiedzi = kolejność ładowania;
* plik textures/ms_shared.dds (konflikt plików – wygrywa ostatni) i textures/ms_mod_i.dds (opcjonalnie).
"""
from __future__ import annotations

import struct
from pathlib import Path

from .esm import writer as W

BASE = "ms_base.esm"


def misc(mid: str, value: int, deleted: bool = False) -> bytes:
    subs = [W.sub("NAME", W.zs(mid))]
    if deleted:
        subs.append(W.sub("DELE", b"\0\0\0\0"))
    subs += [W.sub("MODL", W.zs("m\\misc_box.nif")), W.sub("FNAM", W.zs(mid)),
             W.sub("MCDT", struct.pack("<fii", 1.0, value, 0))]
    return W.record("MISC", subs)


def levi(lid: str, items: list[str]) -> bytes:
    subs = [W.sub("NAME", W.zs(lid)), W.sub("DATA", struct.pack("<i", 1)), W.sub("NNAM", bytes([0])),
            W.sub("INDX", struct.pack("<i", len(items)))]
    for iid in items:
        subs += [W.sub("INAM", W.zs(iid)), W.sub("INTV", struct.pack("<h", 1))]
    return W.record("LEVI", subs)


def mod_name(i: int) -> str:
    return f"ms_mod_{i:03d}.esp"


def _file(path: Path, recs: list[bytes], masters: list[tuple[str, int]], is_master: bool) -> int:
    data = W.header(masters, len(recs), is_master=is_master) + b"".join(recs)
    path.write_bytes(data)
    return len(data)


def generate(dir_: Path, n: int, textures: bool = False, dds: bytes | None = None) -> dict:
    """Zapisuje bazę i n modów w dir_; zwraca oczekiwany wynik scalania przy kolejności ms_mod_000 … n-1."""
    d = Path(dir_)
    d.mkdir(parents=True, exist_ok=True)
    base_recs = [W.stat("ms_box", "m\\misc_box.nif"), misc("misc_shared", 1), levi("l_shared", ["misc_shared"]),
                 W.cell("Shared Hall", interior=True, refs=[W.ref_subs(1, "ms_box", (0, 0, 0)),
                                                            W.ref_subs(2, "ms_box", (64, 0, 0))]),
                 W.dial("shared_topic", 0), W.info("si_base", "", "", "Base answer.")]
    sizes = {BASE: _file(d / BASE, base_recs, [], True)}
    deleted = set()
    for i in range(n):
        masters = [(BASE, sizes[BASE])]
        if i % 5:
            masters.append((mod_name(i - 1), sizes[mod_name(i - 1)]))
        recs = [misc("misc_shared", 1000 + i), misc(f"misc_mod_{i:03d}", i), levi("l_shared", [f"misc_mod_{i:03d}"])]
        if i >= 1 and i % 7 == 6:
            recs.append(misc(f"misc_mod_{i - 1:03d}", 0, deleted=True))
            deleted.add(f"misc_mod_{i - 1:03d}")
        recs.append(W.cell("", grid=(100 + i, 0), refs=[W.ref_subs(k + 1, "ms_box", (k * 100.0, 0, 0)) for k in range(3)]))
        recs.append(W.cell("Shared Hall", interior=True, refs=[W.ref_subs(1, "ms_box", (0, 64.0 * (i + 1), 0))]))
        prev = "si_base" if i == 0 else f"si_{i - 1:03d}"
        recs += [W.dial("shared_topic", 0), W.info(f"si_{i:03d}", prev, "", f"Answer {i}.")]
        sizes[mod_name(i)] = _file(d / mod_name(i), recs, masters, False)
        if textures and dds:
            t = d / "textures"
            t.mkdir(exist_ok=True)
            (t / f"ms_mod_{i:03d}.dds").write_bytes(dds)
    if textures and dds:
        (d / "textures" / "ms_shared.dds").write_bytes(dds)
    return {
        "content": [BASE] + [mod_name(i) for i in range(n)],
        "misc_shared_value": 1000 + n - 1 if n else 1,
        "misc_present": [f"misc_mod_{i:03d}" for i in range(n) if f"misc_mod_{i:03d}" not in deleted],
        "misc_deleted": sorted(deleted),
        "levi_items": [f"misc_mod_{n - 1:03d}"] if n else ["misc_shared"],
        "shared_hall_refs": 2 + n,
        "ext_cells": [f"ext:{100 + i},0" for i in range(n)],
        "topic_order": ["si_base"] + [f"si_{i:03d}" for i in range(n)],
    }
