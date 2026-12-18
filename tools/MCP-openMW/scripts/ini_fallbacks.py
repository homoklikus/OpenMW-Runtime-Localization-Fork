#!/usr/bin/env python3
"""Fallbacki z Morrowind.ini dokładnie jak oficjalny openmw-iniimporter (apps/mwiniimporter/importer.cpp):
lista kluczy z tablicy `fallback[]` źródła importera, wczytywanie ini (sekcje, komentarze „;”, puste wartości
pominięte, wartości wielokrotne), nazwa „Sekcja:Klucz” → „Sekcja_Klucz” (spacje i „:” na „_”).

Użycie: ini_fallbacks.py <importer.cpp> <Morrowind.ini> [--encoding cp1252] > fallbacki.cfg
Plik ini jest tylko czytany."""
import argparse
import re
import sys


def importer_keys(src: str) -> list[str]:
    body = src.split("const char* fallback[] = {", 1)[1].split("0 };", 1)[0]
    body = re.sub(r"//[^\n]*", "", body)
    return re.findall(r'"((?:[^"\\]|\\.)*)"', body)


def load_ini(path: str, encoding: str) -> dict[str, list[str]]:
    out: dict[str, list[str]] = {}
    section = ""
    with open(path, "rb") as f:
        for raw in f.read().split(b"\n"):
            line = raw.decode(encoding, errors="replace")
            if line.endswith("\r"):
                line = line[:-1]
            if not line:
                continue
            if line[0] == "[":
                pos = line.find("]")
                if pos < 2:
                    continue
                section = line[1:pos]
                continue
            c = line.find(";")
            if c >= 0:
                line = line[:c]
            pos = line.find("=")
            if pos < 1:
                continue
            value = line[pos + 1:]
            if not value:
                continue
            out.setdefault(section + ":" + line[:pos], []).append(value)
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("importer")
    ap.add_argument("ini")
    ap.add_argument("--encoding", default="cp1252")
    a = ap.parse_args()
    keys = importer_keys(open(a.importer, encoding="utf-8").read())
    ini = load_ini(a.ini, a.encoding)
    n = 0
    for k in keys:
        for v in ini.get(k, []):
            print("fallback=%s,%s" % (k.replace(" ", "_").replace(":", "_"), v))
            n += 1
    print("# %d kluczy importera, %d wartości" % (len(keys), n), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
