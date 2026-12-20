"""Etap 11: testy na prawdziwych modach z legalnych źródeł (GitHub, licencja MIT). Mody NIE są w repozytorium –
test czyta archiwa ZIP z katalogu MWGODOT_REAL_MODS (bez niego – pominięty). Archiwa (git archive HEAD):

* Qlonever_pcp-openmw.zip – Potential Character Progression (OpenMW Lua + .omwaddon, układ wielofolderowy
  „00 Core” / „01 Modified Level-Up Requirements (N)”), MIT;
* wgrodzicki_dynamic-morag-tong-armor.zip – Dynamic Morag Tong Armor (ESP + meshes/textures/icons + Lua), MIT;
* celediel_Morrowind-NPCs-Go-Home.zip – NPCs Go Home (wyłącznie MWSE), MIT.

Oczekiwania wynikają z zawartości modów (nagłówki, rekordy, pliki), nie z działania portu.
"""

import os
import shutil
from pathlib import Path

import pytest

from mwconv.esm import writer as W
from mwconv.world import content_problems, load_world
from mwcore import install, mods
from tests.test_mwcore import fake_game, paths  # noqa: F401  (fixture)

REAL = os.environ.get("MWGODOT_REAL_MODS")
pytestmark = pytest.mark.skipif(not REAL, reason="MWGODOT_REAL_MODS nie ustawione (prawdziwe mody spoza repozytorium)")

PCP = "Qlonever_pcp-openmw.zip"
MTA = "wgrodzicki_dynamic-morag-tong-armor.zip"
NGH = "celediel_Morrowind-NPCs-Go-Home.zip"


def _game_with_expansions(tmp_path, synth_data) -> Path:
    """Sztuczna gra z Tribunal.esm i Bloodmoon.esm (puste mastery) – mody wymagają wszystkich trzech."""
    g = fake_game(tmp_path, synth_data)
    for n in ("Tribunal.esm", "Bloodmoon.esm"):
        (g / "Data Files" / n).write_bytes(W.header([("Morrowind.esm", 0)], 0, desc=n) )
    (g / "Morrowind.ini").write_text("[Archives]\n[Game Files]\nGameFile0=Morrowind.esm\nGameFile1=Tribunal.esm\n"
                                     "GameFile2=Bloodmoon.esm\n")
    return g


def _zip(name) -> Path:
    p = Path(REAL) / name
    if not p.is_file():
        pytest.skip(f"brak {p}")
    return p


def test_pcp_multi_folder_lua(paths, tmp_path, synth_data):  # noqa: F811
    g = _game_with_expansions(tmp_path, synth_data)
    rep = install.inspect(g)
    store = mods.ModStore(paths)
    m = store.install(_zip(PCP), name="PCP")
    assert m.data_root.endswith("/00 Core")
    assert [p["file"] for p in m.plugins] == ["PotentialCharacterProgression.omwaddon"]
    assert len(m.alt_roots) == 6 and all("Modified Level-Up Requirements" in a["root"] for a in m.alt_roots)
    assert m.features["openmw_lua"] == ["PotentialCharacterProgression.omwscripts"]
    assert m.features["openmw_lua_files"] >= 9
    rb = mods.resolve(rep.config, [m.id], store)            # bez Lua mod psuje awans – zablokowany
    assert rb.content == ["Morrowind.esm", "Tribunal.esm", "Bloodmoon.esm"] and rb.blocked[0]["mod"] == m.id
    m = store.set_allow_unsupported(m.id, True)
    r = mods.resolve(rep.config, [m.id], store)
    assert r.ok and r.content == ["Morrowind.esm", "Tribunal.esm", "Bloodmoon.esm",
                                  "PotentialCharacterProgression.omwaddon"]
    assert {u["feature"] for u in r.unsupported} == {"openmw_lua", "openmw_lua_files"}
    # dwie opcje naraz (jak dwa wpisy data= w OpenMW): późniejsza wygrywa rekord GMST
    roots = [a["root"] for a in m.alt_roots]
    r10 = next(x for x in roots if "(10)" in x)
    r30 = next(x for x in roots if "(30)" in x)
    store.select_roots(m.id, [r30, r10])               # kolejność jak w archiwum: (10) przed (30)
    r2 = mods.resolve(rep.config, [m.id], store)
    assert r2.content[-3:] == ["PotentialCharacterProgression.omwaddon",
                               "PotentialCharacterProgression_ModifiedLevelUps_10.omwaddon",
                               "PotentialCharacterProgression_ModifiedLevelUps_30.omwaddon"]
    assert content_problems(r2.config.content) == []
    w = load_world(r2.config.content)
    gm = w.records["GMST"]
    assert gm["ileveluptotal"]["value"] == 30 and gm["ileveluptotal"]["overridden"][-1].endswith("_10.omwaddon")
    # rdzeń bez Lua zeruje mnożniki atrybutów (iLevelUp01Mult…10Mult = 0) – port to wczytuje wiernie; launcher
    # ostrzega, że część Lua nie działa (§ 5 raportu)
    assert all(gm[f"ilevelup{i:02d}mult"]["value"] == 0 for i in range(1, 11))


def test_morag_tong_armor_assets_and_overrides(paths, tmp_path, synth_data, monkeypatch):  # noqa: F811
    monkeypatch.setenv(mods.LUA_RUNTIME_ENV, str(tmp_path / "brak_mw_lua.so"))     # bez środowiska Lua portu
    g = _game_with_expansions(tmp_path, synth_data)
    rep = install.inspect(g)
    store = mods.ModStore(paths)
    m = store.install(_zip(MTA), name="Dynamic Morag Tong Armor")
    assert [p["file"] for p in m.plugins] == ["Dynamic_Morag_Tong_Armor.esp"]
    assert m.plugins[0]["masters"] == ["Bloodmoon.esm", "Tribunal.esm", "Morrowind.esm"]
    files = store.file_list(m)
    assert "meshes/nx9/a/nx9_tongarmor.nif" in files and "icons/nx9/ros_mtar_boots.dds" in files
    assert m.features["openmw_lua"] == ["dynamic_morag_tong_armor.omwscripts"] and m.features["openmw_lua_files"] == 2
    assert mods.resolve(rep.config, [m.id], store).blocked[0]["features"] == {"openmw_lua": 1}
    # etap 11B: ta wersja moda jest zweryfikowana (lua_verified.json) – ze środowiskiem Lua nie jest blokowana,
    # a jej .omwscripts trafia do konfiguracji gry (world/lua.json); zmieniony skrypt – znowu blokada
    rt = tmp_path / "libmw_lua.so"
    rt.write_bytes(b"\0")
    monkeypatch.setenv(mods.LUA_RUNTIME_ENV, str(rt))
    rv = mods.resolve(rep.config, [m.id], store)
    assert rv.blocked == [] and rv.content[-1] == "Dynamic_Morag_Tong_Armor.esp"
    assert [Path(p).name for p in rv.config.lua_scripts] == ["dynamic_morag_tong_armor.omwscripts"]
    assert not {u["feature"] for u in rv.unsupported} & {"openmw_lua", "openmw_lua_files"}
    root = Path(store.layers(m)[0][0])
    g_lua = next(root.rglob("global.lua"))
    orig = g_lua.read_bytes()
    g_lua.write_bytes(orig + b"\n-- zmiana\n")
    assert mods.resolve(rep.config, [m.id], store).blocked[0]["features"] == {"openmw_lua": 1}
    g_lua.write_bytes(orig)
    monkeypatch.setenv(mods.LUA_RUNTIME_ENV, str(tmp_path / "brak_mw_lua.so"))
    m = store.set_allow_unsupported(m.id, True)
    r = mods.resolve(rep.config, [m.id], store)
    assert r.ok and r.content[-1] == "Dynamic_Morag_Tong_Armor.esp"
    # mastery w nagłówku w innej kolejności niż ładowanie – OpenMW sprawdza tylko, że każdy jest wcześniej
    assert content_problems(r.config.content) == []
    w = load_world(r.config.content)
    arm = w.records["ARMO"]
    assert arm["nx9_tong_cuirass"]["model"].lower().replace("\\", "/") == "nx9/a/ros_mtar_cuirass_gnd.nif"
    assert len([k for k in w.records.get("BODY", {}) if k.startswith("nx9_")]) == 13
    assert "ros_mtar_skirt_bodypart" in w.records["BODY"]


def test_mwse_only_mod_is_reported(paths, tmp_path, synth_data):  # noqa: F811
    g = _game_with_expansions(tmp_path, synth_data)
    rep = install.inspect(g)
    store = mods.ModStore(paths)
    m = store.install(_zip(NGH), name="NPCs Go Home")
    assert m.plugins == [] and m.features == {"mwse_files": 14}
    r = mods.resolve(rep.config, [m.id], store)
    assert r.ok and r.blocked == [{"mod": m.id, "name": "NPCs Go Home", "features": {"mwse_files": 14}}]
    m = store.set_allow_unsupported(m.id, True)
    r = mods.resolve(rep.config, [m.id], store)
    assert r.ok and [u["feature"] for u in r.unsupported] == ["mwse_files"]
    assert store.file_list(m) and all(f.startswith("mwse/") for f in store.file_list(m))


def test_three_mods_together(paths, tmp_path, synth_data, monkeypatch):  # noqa: F811
    monkeypatch.setenv(mods.LUA_RUNTIME_ENV, str(tmp_path / "brak_mw_lua.so"))
    g = _game_with_expansions(tmp_path, synth_data)
    rep = install.inspect(g)
    store = mods.ModStore(paths)
    ids = [store.install(_zip(z), name=n).id for z, n in ((PCP, "PCP"), (MTA, "MTA"), (NGH, "NGH"))]
    assert len(mods.resolve(rep.config, ids, store).blocked) == 3
    for i in ids:
        store.set_allow_unsupported(i, True)
    r = mods.resolve(rep.config, ids, store)
    assert r.ok and r.content[-2:] == ["PotentialCharacterProgression.omwaddon", "Dynamic_Morag_Tong_Armor.esp"]
    assert not [c for c in r.conflicts if len([p for p in c["providers"] if p in ids]) > 1]
    r2 = mods.resolve(rep.config, list(reversed(ids)), store)
    assert r2.signature != r.signature
    assert r2.content[-2:] == ["Dynamic_Morag_Tong_Armor.esp", "PotentialCharacterProgression.omwaddon"]
    shutil.rmtree(paths.mods_dir / ids[0])                  # odinstalowany mod: profil zgłasza brak
    r3 = mods.resolve(rep.config, ids, store)
    assert r3.missing_mods == [ids[0]] and not r3.ok
