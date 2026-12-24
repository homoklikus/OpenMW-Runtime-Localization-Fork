"""Wartości „fallback” z instalacji gracza (etap 10): pytania o klasę, komunikaty awansu, pogoda, woda, księżyce,
krew trafień ([Blood]: Blood_Model_0…, Blood_Texture_0… – combat/local.lua), filmy ([Movies]: Company Logo, Morrowind Logo, New Game – jak openmw-iniimporter: Movies_Company_Logo…), światło
podglądu postaci ([Inventory]: Inventory_DirectionalDiffuseR…) – w OpenMW
Fallback::Map ("Question_1_Question", "Level_Up_Level2"…), pochodzące z Morrowind.ini (sekcje [Question 1],
[Level Up]) albo z openmw.cfg (fallback=Klucz,Wartość). Zapis: world/fallbacks.json (tylko lokalnie – teksty gry)."""

from __future__ import annotations

import configparser
from pathlib import Path

PREFIXES = ("Question_", "Level_Up_", "Weather_", "Water_", "Moons_", "FontColor_", "Movies_", "Inventory_", "Blood_")
INI_SECTIONS = ("Question ", "Level Up", "Weather", "Water", "Moons", "FontColor", "Movies", "Inventory", "Blood")
# pojedyncze klucze [General] (openmw-iniimporter: General:Werewolf FOV → General_Werewolf_FOV – pole widzenia
# wilkołaka w pierwszej osobie, Player::update)
GENERAL_KEYS = ("Werewolf FOV",)
CFG_KEYS = tuple("General_" + k.replace(" ", "_") for k in GENERAL_KEYS)


def _from_openmw_cfg(path: Path) -> dict:
    out = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.strip()
        if not line.startswith("fallback="):
            continue
        kv = line[len("fallback="):]
        if "," not in kv:
            continue
        k, v = kv.split(",", 1)
        if k.startswith(PREFIXES) or k in CFG_KEYS:
            out[k] = v
    return out


def _from_ini(path: Path) -> dict:
    cp = configparser.ConfigParser(strict=False, interpolation=None)
    cp.optionxform = str
    try:
        cp.read_string(path.read_bytes().decode("cp1252", errors="replace"))
    except configparser.Error:
        return {}
    out = {}
    for sect in cp.sections():
        if sect == "General":
            for k in GENERAL_KEYS:
                if cp.has_option(sect, k):
                    out["General_" + k.replace(" ", "_")] = cp.get(sect, k).strip()
            continue
        if not sect.startswith(INI_SECTIONS):
            continue
        prefix = sect.replace(" ", "_") + "_"          # jak openmw-iniimporter: [Weather Clear] Sky Day Color →
        for k, v in cp.items(sect):                     # Weather_Clear_Sky_Day_Color
            out[prefix + k.replace(" ", "_")] = v.strip()
    return out


def find_values(cfg) -> dict:
    """openmw.cfg (gdy konwersja z niego) albo Morrowind.ini obok katalogu danych."""
    origin = Path(cfg.origin) if getattr(cfg, "origin", "") else None
    if origin is not None and origin.is_file() and origin.name.lower() == "openmw.cfg":
        vals = _from_openmw_cfg(origin)
        if vals:
            return vals
    cands = []
    if origin is not None:
        cands += [origin / "Morrowind.ini", origin.parent / "Morrowind.ini"]
    for d in cfg.data_dirs:
        p = Path(d)
        cands += [p.parent / "Morrowind.ini", p / "Morrowind.ini"]
    for c in cands:
        if c.is_file():
            return _from_ini(c)
    return {}


def export(cfg, wdir: Path, write_json) -> dict:
    vals = find_values(cfg)
    write_json(wdir / "fallbacks.json", {"format": "mwgodot-fallbacks", "version": 1, "values": vals})
    return {"values": len(vals)}
