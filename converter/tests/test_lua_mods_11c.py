"""Etap 11C: mody Lua odblokowane przez mwcore/lua_verified.json – instalacja z klonu, brak blokady ze środowiskiem Lua,
ponowna blokada po zmianie skryptu. Mody nie są w repozytorium (bez katalogu – test pominięty)."""

import os
import shutil
from pathlib import Path

import pytest

from mwcore import install, mods
from tests.test_mwcore import paths  # noqa: F401  (fixture)
from tests.test_real_mods import _game_with_expansions

# etap 11C: mody Lua z GitHuba (MIT) zweryfikowane w porcie – klony w MWGODOT_LUA_MODS
LUA_MODS = Path(os.environ.get("MWGODOT_LUA_MODS", str(Path.home() / "e11mods")))
LUA_11C = [("volcmen_openmw-mods/wayfinder/mod", "Wayfinder", "wayfinder.omwscripts"),
           ("OffTheClockMods_morrowind-openmw-mods/Src/InfiniteArrowsBolts", "OTC Infinite Arrows and Bolts",
            "OtcInfiniteArrowsBolts.omwscripts"),
           ("OffTheClockMods_morrowind-openmw-mods/Src/SkillGainMultiplier", "OTC Skill Gain Multiplier",
            "OtcSkillGainMultiplier.omwscripts"),
           ("OffTheClockMods_morrowind-openmw-mods/Src/NoWeaponArmorWear", "OTC No Weapon and Armor Wear",
            "OtcNoWeaponArmorWear.omwscripts"),
           ("Qlonever_CSC-OpenMW/00 Core", "Custom Skill Caps", "CustomSkillCaps.omwscripts"),
           ("Jeferson10380_Customizable-Skill-Multiplier-OpenMW/SkillMult", "Skill Multiplier",
            "skill_mult.omwscripts"),
           ("Jeferson10380_Customizable-Skill-Multiplier-OpenMW/SkillMultUncapped", "Skill Multiplier Uncapped",
            "skill_mult_uncapped.omwscripts")]


@pytest.mark.parametrize("rel,name,scripts", LUA_11C)
def test_verified_lua_mods_11c(paths, tmp_path, synth_data, monkeypatch, rel, name, scripts):  # noqa: F811
    src = LUA_MODS / rel
    if not src.is_dir():
        pytest.skip(f"brak {src}")
    rt = tmp_path / "libmw_lua.so"
    rt.write_bytes(b"\0")
    monkeypatch.setenv(mods.LUA_RUNTIME_ENV, str(rt))
    rep = install.inspect(_game_with_expansions(tmp_path, synth_data))
    store = mods.ModStore(paths)
    m = store.install(Path(shutil.make_archive(str(tmp_path / "mod"), "zip", src)), name=name)
    assert mods.lua_verified(m, store)["name"] == name
    r = mods.resolve(rep.config, [m.id], store)
    assert r.blocked == [] and [Path(p).name for p in r.config.lua_scripts] == [scripts]
    # każda zmiana skryptu cofa weryfikację
    f = next(Path(store.layers(m)[0][0]).rglob("*.lua"))
    f.write_bytes(f.read_bytes() + b"\n-- zmiana\n")
    assert mods.resolve(rep.config, [m.id], store).blocked
