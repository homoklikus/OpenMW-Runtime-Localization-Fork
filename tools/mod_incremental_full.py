#!/usr/bin/env python3
"""Etap 11: konwersja przyrostowa modów na PEŁNEJ konwersji bazowej użytkownika (wszystkie komórki, modele,
tekstury). Bazy nie zmienia (tylko odczyt – sprawdzane sumą MD5 świata i czasem modyfikacji pamięci podręcznej);
profil testowy i mody w katalogu roboczym. Scenariusze:

  A  instalacja moda (Dynamic Morag Tong Armor)            B  ponowne uruchomienie bez zmian
  C  aktualizacja moda (zmieniona tekstura i rekord ARMO)   D  drugi mod: zamiennik tekstury z bazy + plugin
  D2 zmiana kolejności ładowania                            E  usunięcie zamiennika tekstury
  F  usunięcie moda z zasobami (zostaje sam plugin)

Po każdym kroku: czasy, liczby zasobów (do konwersji / z bazy / usunięte z nakładki), rozmiar profilu, a po A, C,
D2 i F – weryfikacja świata profilu (tools/verify_world_export.py, nakładka na bazę). Wynik: JSON na wyjściu.

    python3 tools/mod_incremental_full.py --base …/MorrowindGoDot/base --work …/.mwgodot-e11/full \
        --mta …/.mwgodot-e11/mods/mta --pcp-core "…/00 Core"
"""
import argparse
import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
CONV = REPO / "converter"


def md5_tree(root: Path) -> str:
    h = hashlib.md5()
    for p in sorted(root.rglob("*")):
        if p.is_file():
            h.update(p.relative_to(root).as_posix().encode())
            h.update(hashlib.md5(p.read_bytes()).digest())
    return h.hexdigest()


def du(root: Path) -> tuple[int, int]:
    n = b = 0
    for p in root.rglob("*"):
        if p.is_file():
            n += 1
            b += p.stat().st_size
    return n, b


def base_args(base: Path) -> tuple[list, list, list]:
    """(data_dirs, archives, content) jak w konwersji bazowej – z manifestu świata bazy."""
    man = json.loads((base / "world" / "manifest.json").read_text())
    dirs = list(man["data_dirs"])

    def find(name):
        for d in reversed(dirs):
            for p in Path(d).iterdir() if Path(d).is_dir() else []:
                if p.name.lower() == name.lower():
                    return str(p)
        raise SystemExit(f"nie znaleziono {name} w katalogach danych bazy")
    return dirs, [find(a) for a in man["archives"]], [find(c["name"]) for c in man["content"]]


def flora_args(base: Path) -> list:
    k = json.loads((base / ".mwconv" / "export_state.json").read_text())["key"]["flora"]
    a = ["--flora", str(k["source"]) if k["enabled"] else "off", "--flora-density", f"{float(k['density']):g}",
         "--flora-exclusion", f"{float(k['exclusion_distance']):g}",
         "--groundcover-density", f"{float(k['groundcover_density']):g}"]
    return a


def patch_armor_value(esp: Path, rec_id: str, new_value: int) -> int:
    """Zmiana wartości (złoto) w AODT rekordu ARMO – aktualizacja moda. Zwraca starą wartość."""
    b = bytearray(esp.read_bytes())
    off = 0
    while off < len(b):
        typ, size = b[off:off + 4].decode("latin1"), struct.unpack_from("<I", b, off + 4)[0]
        body = off + 16
        if typ == "ARMO":
            p, name, aodt = body, None, None
            while p < body + size:
                st, ss = b[p:p + 4].decode("latin1"), struct.unpack_from("<I", b, p + 4)[0]
                if st == "NAME":
                    name = bytes(b[p + 8:p + 8 + ss]).rstrip(b"\0").decode("latin1").lower()
                elif st == "AODT":
                    aodt = p + 8
                p += 8 + ss
            if name == rec_id.lower() and aodt is not None:
                old = struct.unpack_from("<i", b, aodt + 8)[0]          # type, weight, VALUE, health, …
                struct.pack_into("<i", b, aodt + 8, new_value)
                esp.write_bytes(bytes(b))
                return old
        off = body + size
    raise SystemExit(f"nie znaleziono ARMO {rec_id}")


class Runner:
    def __init__(self, a):
        self.base = Path(a.base)
        self.work = Path(a.work)
        self.prof = self.work / "prof"
        self.dirs, self.arch, self.content = base_args(self.base)
        self.flora = flora_args(self.base)
        self.steps = []

    def convert(self, label, mod_dirs, mod_content, verify=False):
        args = [sys.executable, "-m", "mwconv", "convert", "--out", str(self.prof), "--base-out", str(self.base)]
        for d in self.dirs + [str(x) for x in mod_dirs]:
            args += ["--data", d]
        for x in self.arch:
            args += ["--archive", x]
        for c in self.content + [str(x) for x in mod_content]:
            args += ["--content", c]
        args += self.flora + ["--all-cells", "--all-models", "--all-textures"]
        t0 = time.time()
        p = subprocess.run(args, cwd=CONV, capture_output=True, text=True)
        dt = round(time.time() - t0, 1)
        (self.work / f"log_{label}.txt").write_text(p.stdout + p.stderr)
        rep = {}
        try:
            rep = json.loads((self.prof / "reports" / "conversion.json").read_text())
            rep = rep.get("stats", rep) if isinstance(rep.get("stats"), dict) else rep
        except (OSError, ValueError):
            pass
        n, b = du(self.prof)
        st = {"step": label, "exit": p.returncode, "seconds": dt, "profile_files": n, "profile_mb": round(b / 2**20, 1),
              "models": rep.get("models"), "textures": rep.get("textures"), "world_overlay": rep.get("world_overlay"),
              "overlay_stale_removed": rep.get("overlay_stale_removed"), "sounds": rep.get("sounds"),
              "world_export": {k: v for k, v in (rep.get("world_export") or {}).items() if k != "missing_models"},
              "log_tail": [l for l in (p.stdout + p.stderr).splitlines() if not l.startswith(("[", " ", "{", "}"))][-8:]}
        if verify and p.returncode == 0:
            v = subprocess.run([sys.executable, str(REPO / "tools" / "verify_world_export.py"), "--out", str(self.prof),
                                "--base-out", str(self.base), "--all-cells", *sum((["--data", d] for d in self.dirs + [str(x) for x in mod_dirs]), []),
                                *sum((["--archive", x] for x in self.arch), [])], capture_output=True, text=True)
            try:
                vj = json.loads(v.stdout)
                st["verify"] = {k: vj[k] for k in ("ok", "problems", "cells_expected", "cells_index", "files_equal",
                                                   "files_equal_within_float_ulp", "files_different_count")}
            except ValueError:
                st["verify"] = {"ok": False, "error": (v.stdout + v.stderr)[-1500:]}
        self.steps.append(st)
        print(json.dumps(st, ensure_ascii=False), flush=True)
        return st


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", required=True)
    ap.add_argument("--work", required=True)
    ap.add_argument("--mta", required=True, help="rozpakowany Dynamic Morag Tong Armor")
    ap.add_argument("--pcp-core", required=True, help="folder „00 Core” Potential Character Progression")
    a = ap.parse_args()
    r = Runner(a)
    work = r.work
    work.mkdir(parents=True, exist_ok=True)
    if r.prof.exists():
        shutil.rmtree(r.prof)                       # profil testowy (nasz katalog roboczy)
    mods = work / "mods"
    if mods.exists():
        shutil.rmtree(mods)
    mta = mods / "mta"
    shutil.copytree(a.mta, mta)
    pcp = mods / "pcp"
    shutil.copytree(a.pcp_core, pcp)
    base_md5 = md5_tree(r.base / "world")
    base_cache_mtime = (r.base / ".mwconv" / "cache.sqlite").stat().st_mtime
    esp = "Dynamic_Morag_Tong_Armor.esp"
    pcp_esp = next(p.name for p in pcp.iterdir() if p.suffix.lower() == ".omwaddon")
    res = {"base": str(r.base), "steps": r.steps}

    r.convert("A_install_mta", [mta], [mta / esp], verify=True)
    r.convert("B_unchanged", [mta], [mta / esp])
    # C: aktualizacja – inna tekstura (bajty innej tekstury moda) i zmieniona wartość zbroi
    texs = sorted(p for p in mta.rglob("*") if p.is_file() and p.suffix.lower() == ".dds")   # Textures/ i Icons/
    shutil.copy(texs[1], texs[0])
    old = patch_armor_value(mta / esp, "nx9_tong_cuirass", 4321)
    res["update"] = {"texture": texs[0].relative_to(mta).as_posix(), "armor_value": [old, 4321]}
    c = r.convert("C_update_mta", [mta], [mta / esp], verify=True)
    armor = r.prof / "world" / "records" / "armor.json"
    if not armor.exists():
        armor = r.base / "world" / "records" / "armor.json"
    arm = json.loads(armor.read_text())
    recs = arm.get("records", arm) if isinstance(arm, dict) else arm
    res["update"]["armor_value_in_profile"] = (recs.get("nx9_tong_cuirass") or {}).get("value") if isinstance(recs, dict) else None
    # D: zamiennik tekstury z bazy (nazwa tekstury bazowej, treść z moda) + plugin PCP (GMST)
    import sqlite3
    con = sqlite3.connect(f"file:{r.base / '.mwconv' / 'cache.sqlite'}?mode=ro", uri=True)
    vanilla = next(k for (k,) in con.execute("SELECT key FROM assets WHERE kind='texture' AND status='ok' "
                                              "AND key LIKE 'textures/tx\\_%' ESCAPE '\\' ORDER BY key LIMIT 1"))
    con.close()
    texrep = mods / "texrep"
    (texrep / Path(vanilla).parent).mkdir(parents=True, exist_ok=True)
    shutil.copy(texs[2], texrep / vanilla)
    res["texture_replacer"] = vanilla
    png = Path(vanilla).with_suffix(".png").as_posix()
    r.convert("D_add_texrep_pcp", [mta, texrep, pcp], [mta / esp, pcp / pcp_esp])
    res["texrep_png_in_profile_after_D"] = (r.prof / png).is_file()
    r.convert("D2_reorder", [mta, texrep, pcp], [pcp / pcp_esp, mta / esp], verify=True)
    r.convert("E_remove_texrep", [mta, pcp], [pcp / pcp_esp, mta / esp])
    res["texrep_png_in_profile_after_E"] = (r.prof / png).is_file()
    r.convert("F_remove_mta", [pcp], [pcp / pcp_esp], verify=True)
    res["mta_files_in_profile_after_F"] = sorted(p.relative_to(r.prof).as_posix() for p in r.prof.rglob("*")
                                                 if "nx9" in p.as_posix().lower())[:20]   # pliki i puste katalogi
    res["base_world_unchanged"] = md5_tree(r.base / "world") == base_md5
    res["base_cache_unchanged"] = (r.base / ".mwconv" / "cache.sqlite").stat().st_mtime == base_cache_mtime
    ok = (all(s["exit"] == 0 for s in r.steps) and all(s.get("verify", {"ok": True})["ok"] for s in r.steps)
          and res["texrep_png_in_profile_after_D"] and not res["texrep_png_in_profile_after_E"]
          and not res["mta_files_in_profile_after_F"] and res["base_world_unchanged"] and res["base_cache_unchanged"]
          and res["update"]["armor_value_in_profile"] == 4321)
    res["ok"] = ok
    (work / "result.json").write_text(json.dumps(res, ensure_ascii=False, indent=1))
    print("MWGODOT_INCREMENTAL " + json.dumps({"ok": ok}, ensure_ascii=False))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
