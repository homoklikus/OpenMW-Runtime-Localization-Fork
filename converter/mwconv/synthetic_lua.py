"""Etap 11B: wtyczka testowa skryptów Lua (własne rekordy testowe – NIE zasoby Morrowinda).

mwg_lua.esp (nad mwg_synthtown.esm i mwg_actors.esp) odtwarza warunki, których potrzebuje mod Dynamic Morag Tong
Armor (MIT): frakcję o identyfikatorze „Morag Tong” z 10 rangami, NPC tej frakcji w różnych rangach i rekordy
przedmiotów o identyfikatorach, których używa skrypt moda (modele i wartości – syntetyczne z mwg_actors.esp).
Dodatkowo NPC spoza frakcji i skrzynia do testów API (inwentarz, moveInto, remove, teleport).
"""
from __future__ import annotations

import math
import struct
from pathlib import Path

from .esm import writer as W
from .synthetic_actor import _armor, _clothing, _npc
from .synthetic_world import height_at

# id przedmiotu: (typ ARMO/CLOT, wartość) – identyfikatory jak w skrypcie moda, dane testowe
LUA_ARMORS = {
    "morag_tong_helm": 0, "NX9_Tong_Cuirass": 1, "NX9_Tong_Pauldron_L": 2, "NX9_Tong_Pauldron_R": 3,
    "NX9_Tong_Greaves": 4, "NX9_Tong_Boots": 5, "NX9_Tong_Gauntlet_L": 6, "NX9_Tong_Gauntlet_R": 7,
}
LUA_CLOTHES = {"common_robe_03_b": 4, "common_glove_l_moragtong": 6, "common_glove_r_moragtong": 5,
               "Ros_mtar_skirt": 7}

# refnum: (NPC, ranga w FACT (0..9), x, y, obrót) – w zasięgu startu testów (2000, 2300)
LUA_REFS = {
    1: ("synth_mt_r1", 0, 2150.0, 2550.0, 0.0),     # najniższa ranga – skrypt moda: armorSetsByRank[1] = nil
    2: ("synth_mt_r3", 2, 2250.0, 2550.0, 0.0),
    3: ("synth_mt_r7", 6, 2350.0, 2550.0, 0.0),
    4: ("synth_mt_r9", 8, 2450.0, 2550.0, 0.0),
    5: ("synth_mt_none", -1, 2550.0, 2550.0, 0.0),  # bez frakcji
}
START_INVENTORY = ["synth_cuirass", "synth_shirt_cheap"]


def _fact() -> bytes:
    fadt = struct.pack("<2i", 6, 7) + b"".join(struct.pack("<5i", 30, 30, 10 * i, 5 * i, 10 * i) for i in range(10)) \
        + struct.pack("<7i", 25, 24, -1, -1, -1, -1, -1) + struct.pack("<i", 0)
    return W.record("FACT", [W.sub("NAME", W.zs("Morag Tong")), W.sub("FNAM", W.zs("Synthetic Tong"))]
                    + [W.sub("RNAM", W.zs(f"Rank {i + 1}").ljust(32, b"\0")) for i in range(10)]
                    + [W.sub("FADT", fadt)])


# skrypt globalny do testów pauzy i współpracy z Lua: licznik klatek, w których działa MWScript, i GetSecondsPassed
LUA_MWSCRIPT = """Begin mwg_lua_tick
set mwgluatick to mwgluatick + 1
set mwgluasecs to mwgluasecs + GetSecondsPassed
End"""


BUILTIN_GMST_F = {"fVanityDelay": 30.0, "fCombatArmorMinMult": 0.25, "fDifficultyMult": 5.0, "fLightMaxMod": 0.6,
                  "fMedMaxMod": 0.9, "fUnarmoredBase1": 0.1, "fUnarmoredBase2": 0.065}
BLOOD_TEXTURE = "tx_synth_grass.dds"
BUILTIN_GMST_I = {"iBaseArmorSkill": 30, "iBootsWeight": 20, "iCuirassWeight": 30, "iGauntletWeight": 5,
                  "iGreavesWeight": 15, "iHelmWeight": 5, "iPauldronWeight": 10, "iShieldWeight": 15,
                  "iVoiceHitOdds": 30}


# ESM::Skill 0–26: (atrybut ESM::Attribute, specjalizacja 0 walka / 1 magia / 2 skradanie)
SKILL_ATTR_SPEC = [(3, 0), (0, 0), (5, 0), (5, 0), (5, 0), (0, 0), (0, 0), (5, 0), (4, 0), (1, 1), (2, 1), (2, 1),
                   (6, 1), (1, 1), (2, 1), (2, 1), (1, 1), (4, 1), (1, 2), (3, 2), (0, 2), (3, 2), (4, 2), (3, 2),
                   (6, 2), (6, 2), (4, 2)]


def write_lua_test(data_dir: Path) -> Path:
    from .synthetic_actor import _script_rec
    data_dir = Path(data_dir)
    recs = [_fact(), _script_rec("mwg_lua_tick", LUA_MWSCRIPT)]
    for g in ("mwgluatick", "mwgluasecs"):
        recs.append(W.record("GLOB", [W.sub("NAME", W.zs(g)), W.sub("FNAM", b"f"), W.sub("FLTV", struct.pack("<f", 0.0))]))
    recs += [_armor(k, t, 5.0, 10, 100, 10, "a\\a_synth_cuirass.nif", []) for k, t in LUA_ARMORS.items()]
    recs += [_clothing(k, t, 5, "c\\c_synth_shirt_cheap.nif", []) for k, t in LUA_CLOTHES.items()]
    # tekstowe GMST interfejsu, których szukają wbudowane skrypty (strony ustawień, mwui) – gra ma je zawsze;
    # wartość = nazwa (bez tekstów gry)
    recs += [_gmst(n, "s", n) for n in ("sYes", "sNo", "sOK", "sCancel", "sClose", "sOn", "sOff", "sNone",
                                            "sMagicOpenSuccess", "sMagicLockSuccess", "sMagicCannotRecast")]
    # liczbowe GMST czytane przez wbudowane skrypty (camera.lua, combat/local.lua) – domyślne wartości gry
    # (apps/opencs/model/world/defaultgmsts.cpp)
    recs += [_gmst(n, "f", v) for n, v in BUILTIN_GMST_F.items()]
    recs += [_gmst(n, "i", v) for n, v in BUILTIN_GMST_I.items()]
    # krew trafień (combat/local.lua spawnBloodEffect): modele i tekstura cząsteczek z danych syntetycznych – jak w grze
    # w [Blood] Morrowind.ini (fallback OpenMW nadpisuje GMST o tej samej nazwie)
    ini = data_dir.parent / "Morrowind.ini"               # plik innych testów (pytania o klasę, filmy) – dopisanie sekcji
    ini = ini if ini.is_file() else data_dir / "Morrowind.ini"
    old = ini.read_text(encoding="cp1252").split("[Blood]")[0] if ini.is_file() else ""
    ini.write_text(old + "[Blood]\n" + "".join(f"Model {i}=synth\\hard_particles.nif\n" for i in range(3))
                   + f"Texture 0={BLOOD_TEXTURE}\n", encoding="cp1252")
    recs += [_gmst("Blood_Model_%d" % i, "s", "synth\\hard_particles.nif") for i in range(3)]
    recs += [_gmst("Blood_Texture_0", "s", BLOOD_TEXTURE)]
    # pozostałe rekordy SKIL (gra ma wszystkie 27; mwg_actors.esp definiuje część) – atrybut i specjalizacja gry
    defined = {5, 16, 20, 8, 24, 9, 10, 14, 15}
    recs += [W.record("SKIL", [W.sub("INDX", struct.pack("<i", i)), W.sub("SKDT", struct.pack("<ii4f", a, sp, 1, 1, 1, 1))])
             for i, (a, sp) in enumerate(SKILL_ATTR_SPEC) if i not in defined]
    for rn, (nid, rank, *_rest) in LUA_REFS.items():
        if rank >= 0:
            recs.append(_npc(nid, False, START_INVENTORY, faction="Morag Tong", rank=rank))
        else:
            recs.append(_npc(nid, False, START_INVENTORY))
    refs = []
    for rn, (nid, _rank, x, y, rz) in LUA_REFS.items():
        refs.append(W.ref_subs(rn, nid, (x, y, height_at(x, y)), (0, 0, math.radians(rz))))
    # drzwi bez teleportu i zamka (rekord synth_door świata syntetycznego) – test_lua_activation (I.Activation)
    refs.append(W.ref_subs(len(LUA_REFS) + 1, "synth_door", (2650.0, 2250.0, height_at(2650.0, 2250.0)), (0, 0, 0)))
    recs.append(W.cell("Synthville", (0, 0), False, refs, region="Synthetic Region"))
    esp = data_dir / "mwg_lua.esp"
    esp.write_bytes(W.header([("mwg_synthtown.esm", 0), ("mwg_actors.esp", 0)], len(recs),
                             desc="synthetic Lua test", is_master=False) + b"".join(recs))
    # plik reguł przejść animacji „moda” obok animacji modelu (animation-config.yaml – test_anim_blend: eksport
    # konwertera do world/anim_blend.json); treść własna testu
    yml = data_dir / "meshes" / "mwgtest" / "xanim.yaml"
    yml.parent.mkdir(parents=True, exist_ok=True)
    yml.write_text('# synthetic mod rules\nblending_rules:\n  - from: "walkforward"\n    to: "runforward"\n'
                   '    easing: "sineInOut"\n    duration: 0.9\n', encoding="utf-8")
    return esp


# --- samodzielna wtyczka do porównania z oryginalnym OpenMW (tools/lua_compare.py) ----------------------------
# OpenMW wymaga kompletnych podrekordów (MCDT, NPDT …) – świat syntetyczny testów portu nie jest dla niego
# poprawny, więc porównanie używa osobnego, minimalnego pliku głównego: rasa, klasa, gracz, frakcja, przedmioty
# moda, NPC i jedno wnętrze. Modele nie istnieją (OpenMW i port tylko zgłaszają brak).
LUACMP_CELL = "Lua Test Hall"
LUACMP_ANNEX = "Lua Test Annex"   # niewczytana komórka – cel drzwi z teleportem (types_d), obiekty spoza sceny (coreapi)
LUACMP_FIELD = "Lua Test Field"   # nazwana komórka zewnętrzna (world.getCellByName – WorldModel::findCell)
LUACMP_FIELD_GRID = (5, 6)


def _default_gmsts(path: Path) -> list:
    """Nazwy i wartości domyślne GMST z OpenMW-CS (apps/opencs/model/world/defaultgmsts.cpp, kod OpenMW – GPL)
    – OpenMW przerywa start, gdy brakuje któregoś z odczytywanych ustawień. Teksty: sama nazwa (bez tekstów gry)."""
    import re
    src = Path(path).read_text(encoding="utf-8")

    def names(arr):
        m = re.search(r"DefaultGmsts::%s\[[^\]]*\] = \{(.*?)\};" % arr, src, re.S)
        return re.findall(r'"([^"]+)"', m.group(1)) if m else []

    def values(arr):
        m = re.search(r"DefaultGmsts::%s\[[^\]]*\] = \{(.*?)\};" % arr, src, re.S)
        if not m:
            return []
        body = re.sub(r"//[^\n]*", "", m.group(1))
        return [v.strip().rstrip("f") for v in body.split(",") if v.strip()]

    out = []
    for n, v in zip(names("Floats"), values("FloatsDefaultValues")):
        out.append((n, "f", float(v)))
    for n, v in zip(names("Ints"), values("IntsDefaultValues")):
        out.append((n, "i", int(float(v))))
    for n in names("Strings"):
        out.append((n, "s", n))
    return out


def _gmst(name: str, typ: str, val) -> bytes:
    subs = [W.sub("NAME", W.zs(name))]
    if typ == "f":
        subs.append(W.sub("FLTV", struct.pack("<f", val)))
    elif typ == "i":
        subs.append(W.sub("INTV", struct.pack("<i", val)))
    else:
        subs.append(W.sub("STRV", str(val).encode("latin-1")))
    return W.record("GMST", subs)


def write_luacmp(data_dir: Path, default_gmsts: Path) -> Path:
    from .synthetic_actor import BODYPARTS, MODELS, RACE, _body, _race
    data_dir = Path(data_dir)
    for rel, fn in MODELS.items():                   # szkielet, animacje i części ciała (syntetyczne)
        p = data_dir / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(fn())
    # scripts/omw/cursors.lua (0.52) wymaga tekstur kursorów
    from .synthetic import save_dds, tex_cursor
    for name, kind in (("tx_cursor", "arrow"), ("tx_cursormove", "move"), ("cursor_drop_ground", "drop")):
        save_dds(tex_cursor(kind), data_dir / "textures" / f"{name}.dds", "DXT5")
    # porównanie Lua: grupa „MWGTest” poza początkiem pliku KF (czasy bezwzględne animacji)
    from .synthetic_actor import make_kf
    (data_dir / "meshes" / "xbase_anim.kf").write_bytes(make_kf(False, extra_group=True))
    # OpenMW ładuje też xbase_anim.nif (szkielet z kluczami tekstowymi) i szkielet 1. osoby – kopie szkieletu
    for src, dst in (("base_anim.nif", "xbase_anim.nif"), ("base_anim_female.nif", "xbase_anim_female.nif"),
                     ("base_anim.nif", "xbase_anim.1st.nif"), ("base_anim.nif", "base_anim.1st.nif")):
        if (data_dir / "meshes" / src).is_file():
            (data_dir / "meshes" / dst).write_bytes((data_dir / "meshes" / src).read_bytes())
    # animacje 1. osoby (NpcAnimation: xbase_anim.1st.kf) – te same grupy co 3. osoby, jak w grze
    if (data_dir / "meshes" / "xbase_anim.kf").is_file():
        (data_dir / "meshes" / "xbase_anim.1st.kf").write_bytes((data_dir / "meshes" / "xbase_anim.kf").read_bytes())
    cldt = struct.pack("<15i", 0, 1, 0, *range(10), 0, 0)
    recs = [_race()] + [_body(k, *v) for k, v in BODYPARTS.items()] + [W.record("CLAS", [W.sub("NAME", W.zs("Commoner")), W.sub("FNAM", W.zs("Commoner")),
                                       W.sub("CLDT", cldt)]), _fact()]
    recs += [_gmst(*g) for g in _default_gmsts(default_gmsts)]
    recs += [W.record("SKIL", [W.sub("INDX", struct.pack("<i", i)), W.sub("SKDT", struct.pack("<ii4f", *SKILL_ATTR_SPEC[i],
                                                                                           1, 1, 1, 1))])
             for i in range(27)]
    from .synthetic_actor import _mgef
    recs += [_mgef(i, i % 6, 1.0) for i in range(143)]   # MagicEffect: wszystkie indeksy (OpenMW ich wymaga)
    # zmienne globalne wymagane przez OpenMW (MWWorld::Globals)
    for name, typ, val in (("dayspassed", "l", 1), ("gamehour", "f", 9), ("day", "s", 16), ("month", "s", 7),
                           ("year", "s", 427), ("timescale", "f", 30), ("chargenstate", "s", -1),
                           ("pchascrimegold", "s", 0), ("pchasgolddiscount", "s", 0), ("crimegolddiscount", "s", 0),
                           ("crimegoldturnin", "s", 0), ("pchasturnin", "s", 0), ("pcknownwerewolf", "s", 0),
                           ("werewolfclawmult", "f", 25), ("pcrace", "s", 0), ("pcvampire", "s", 0),
                           ("pcwerewolf", "s", 0)):
        recs.append(W.record("GLOB", [W.sub("NAME", W.zs(name)), W.sub("FNAM", typ.encode()),
                                      W.sub("FLTV", struct.pack("<f", float(val)))]))
    npdt = struct.pack("<h", 1) + bytes([30] * 8) + bytes([5] * 27) + b"\0" + struct.pack("<HHH", 10, 10, 10) \
        + bytes([50, 0, 0]) + b"\0" + struct.pack("<i", 0)
    recs.append(W.record("NPC_", [W.sub("NAME", W.zs("player")), W.sub("FNAM", W.zs("Player")),
                                  W.sub("RNAM", W.zs(RACE)), W.sub("CNAM", W.zs("Commoner")),
                                  W.sub("BNAM", W.zs("b_n_synth_m_head_01")), W.sub("KNAM", W.zs("b_n_synth_m_hair_01")),
                                  W.sub("NPDT", npdt), W.sub("FLAG", struct.pack("<i", 0x08))]))
    recs += [_armor(k, t, 5.0, 10, 100, 10, "a\\a_synth_cuirass.nif", []) for k, t in LUA_ARMORS.items()]
    recs += [_armor("synth_cuirass", 1, 18.0, 80, 200, 12, "a\\a_synth_cuirass.nif", [])]
    # etap 11C (testy modów Off the Clock): tarcza i wytrych o co najmniej 5 użyciach
    recs += [_armor("synth_cmp_shield", 8, 6.0, 40, 150, 10, "a\\a_synth_cuirass.nif", []),
             W.record("LOCK", [W.sub("NAME", W.zs("synth_cmp_lockpick")), W.sub("FNAM", W.zs("Comparison Lockpick")),
                               W.sub("MODL", W.zs("a\\a_synth_cuirass.nif")), W.sub("LKDT", struct.pack("<fifi", 0.25, 10, 1.0, 25))])]
    recs += [_clothing(k, t, 5, "c\\c_synth_shirt_cheap.nif", []) for k, t in LUA_CLOTHES.items()]
    recs += [_clothing("synth_shirt_cheap", 2, 2, "c\\c_synth_shirt_cheap.nif", [])]
    recs += [_clothing("synth_cmp_ring", 8, 5, "c\\c_synth_shirt_cheap.nif", [])]          # przypadek inv_stacks: dwa sloty
    for rn, (nid, rank, *_rest) in LUA_REFS.items():
        recs.append(_npc(nid, False, START_INVENTORY, faction="Morag Tong" if rank >= 0 else "", rank=max(rank, 0)))
    refs = [W.ref_subs(rn, nid, (x - 2350.0, y - 2550.0 + 300.0, 0.0), (0, 0, math.radians(rz)))
            for rn, (nid, _rank, x, y, rz) in LUA_REFS.items()]
    # drzwi bez teleportu, zamka i dźwięku – przypadek porównania activation (I.Activation, types.Door); model
    # musi istnieć – bez niego OpenMW nie wstawia obiektu do sceny („failed to render”, brak w nearby.doors)
    from .synthetic_actor import make_rigid as _mk_door
    (data_dir / "meshes" / "mwg").mkdir(parents=True, exist_ok=True)
    (data_dir / "meshes" / "mwg" / "cmp_door.nif").write_bytes(_mk_door("cmp_door", (60, 8, 120), (30, 0, 60)))
    recs.append(W.record("DOOR", [W.sub("NAME", W.zs("mwg_cmp_door")), W.sub("MODL", W.zs("mwg\\cmp_door.nif")),
                                  W.sub("FNAM", W.zs("Test Door"))]))
    refs.append(W.ref_subs(len(LUA_REFS) + 1, "mwg_cmp_door", (0.0, -500.0, 0.0), (0, 0, 0)))   # za graczem – poza zrzutami okien
    # przypadek switches: model z przełącznikami NIF (mody oświetlenia okien i zbierania roślin) – trzy bryły o różnej
    # wysokości; roślina to pojemnik organiczny
    from .synthetic_actor import _shape as _bar
    from .nif.writer import NifBuilder
    for fn, label, n in (("switch_lamp", "NightDaySwitch", 3), ("switch_plant", "HerbalismSwitch", 2)):
        nb = NifBuilder()
        root = nb.add("NiNode", name=fn)
        bars = [_bar(nb, f"Tri bar{i}", (40, 40, 40 + 40 * i), (0, 0, 20 + 20 * i)) for i in range(n)]
        if label == "HerbalismSwitch":
            bars.reverse()                       # przed zebraniem wyższa, po zebraniu niższa
        nb.set(root, children=[nb.add("NiSwitchNode", name=label, children=bars, initial_index=0)])
        (data_dir / "meshes" / "mwg" / f"{fn}.nif").write_bytes(nb.to_bytes())
    recs.append(W.record("ACTI", [W.sub("NAME", W.zs("mwg_cmp_lamp")), W.sub("MODL", W.zs("mwg\\switch_lamp.nif")),
                                  W.sub("FNAM", W.zs("Switch Lamp"))]))
    for rid, flags in (("mwg_cmp_plant", 0x08 | 1), ("mwg_cmp_plantbox", 0x08)):
        recs.append(W.record("CONT", [W.sub("NAME", W.zs(rid)), W.sub("MODL", W.zs("mwg\\switch_plant.nif")),
                                      W.sub("FNAM", W.zs("Test Plant")), W.sub("CNDT", struct.pack("<f", 50.0)),
                                      W.sub("FLAG", struct.pack("<i", flags)),
                                      W.sub("NPCO", struct.pack("<i", 3) + W.zs("misc_synth_spoon").ljust(32, b"\0")),
                                      W.sub("NPCO", struct.pack("<i", 1) + W.zs("synth_cuirass").ljust(32, b"\0"))]))
    # blok C (przypadek world): płyta – cel castRenderingRay, daleko od gracza i NPC (bez wpływu na inne przypadki)
    from .synthetic_actor import make_rigid
    (data_dir / "meshes" / "mwg").mkdir(parents=True, exist_ok=True)
    (data_dir / "meshes" / "mwg" / "cmp_floor.nif").write_bytes(make_rigid("cmp_floor", (200, 200, 20), (0, 0, 10)))
    recs.append(W.record("STAT", [W.sub("NAME", W.zs("mwg_cmp_floor")), W.sub("MODL", W.zs("mwg\\cmp_floor.nif"))]))
    refs.append(W.ref_subs(len(LUA_REFS) + 2, "mwg_cmp_floor", (3000.0, 3000.0, 0.0), (0, 0, 0)))
    # blok D (przypadek types_d): drzwi z teleportem, kluczem i pułapką oraz skrzynia z zamkiem – daleko od gracza
    # osobny rekord drzwi (przypadek activation szuka „mwg_cmp_door”). Cel: osobna pusta komórka – drzwi prowadzące do
    # tej samej komórki stają się dla OpenMW punktem powrotu (World::findInteriorPosition) i Scene::playerMoved
    # przenosiło tam gracza („falling into the void”), co zmieniało wyniki innych przypadków
    recs.append(W.record("DOOR", [W.sub("NAME", W.zs("mwg_cmp_tdoor")), W.sub("MODL", W.zs("mwg\\cmp_door.nif")),
                                  W.sub("FNAM", W.zs("Teleport Door"))]))
    refs.append(W.ref_subs(len(LUA_REFS) + 3, "mwg_cmp_tdoor", (300.0, -800.0, 0.0), (0, 0, 0),
                           extra={"door_dest": {"pos": [100.0, 200.0, 300.0], "rot": [0.0, 0.0, 1.5]},
                                  "door_dest_cell": LUACMP_ANNEX, "lock_level": 20, "key": "misc_synth_spoon",
                                  "trap": "synth_spark"}))
    refs.append(W.ref_subs(len(LUA_REFS) + 4, "synth_chest", (-300.0, -800.0, 0.0), (0, 0, 0),
                           extra={"lock_level": 10, "key": "misc_soulgem_synth"}))
    # listy LEVC do porównania types.LevelledCreature (stworzenie: synth_creature – rekord poniżej)
    recs += [_levc("mwg_cmp_lev", [("mwg_cmp_crea", 1), ("mwg_cmp_crea", 4)]),
             _levc("mwg_cmp_lev_all", [("mwg_cmp_lev", 1), ("mwg_cmp_crea", 6)], flags=1, chance_none=0),
             _levc("mwg_cmp_lev_none", [("mwg_cmp_crea", 1)], chance_none=100),
             _levc("mwg_cmp_lev_missing", [("mwg_cmp_nothing", 2)])]
    v = [0, 1] + [30] * 8 + [10, 0, 10, 5, 10, 0, 10, 1, 2, 1, 2, 1, 2, 0]
    recs.append(W.record("CREA", [W.sub("NAME", W.zs("mwg_cmp_crea")), W.sub("FNAM", W.zs("Test Creature")),
                                  W.sub("MODL", W.zs("mwg\\cmp_floor.nif")), W.sub("NPDT", struct.pack("<24i", *v)),
                                  W.sub("FLAG", struct.pack("<i", 0x40 | 0x08))]))
    # rekordy przedmiotów, pojemników, znaków urodzenia i stworzeń z danych syntetycznych aktorów (porównanie pól
    # rekordów types.* – przypadek records): bez typów już obecnych w tym pliku (ARMO, CLOT, NPC_, CREA, DOOR, STAT)
    recs += _luacmp_extra_records(recs)
    # I.SpellCasting (0.52, przypadek api052): zamknięcie i otwarcie zamka dotykiem, czar obszarowy na cel, a także statyki
    # efektów magicznych, bez których spellcasting/common.lua nie ma modeli
    from .synthetic_actor import _enam
    recs += [W.record("STAT", [W.sub("NAME", W.zs(n)), W.sub("MODL", W.zs("mwg\\cmp_floor.nif"))])
             for n in ("VFX_DefaultArea", "VFX_DefaultHit", "VFX_DefaultCast", "VFX_DefaultBolt", "VFX_Reflect", "VFX_Absorb")]
    for sid, enams in (("mwg_lock_spell", [_enam(12, 1, 30, 30, 0)]), ("mwg_open_spell", [_enam(13, 1, 100, 100, 0)]),
                       ("mwg_area_spell", [_enam(79, 2, 5, 5, 20, attr=0, area=15), _enam(75, 0, 1, 1, 5)])):
        recs.append(W.record("SPEL", [W.sub("NAME", W.zs(sid)), W.sub("FNAM", W.zs(sid)),
                                      W.sub("SPDT", struct.pack("<iii", 0, 0, 1))] + enams))
    # region i skrypt MWScript (core.regions, core.mwscripts – przypadek records)
    recs.append(W.record("REGN", [W.sub("NAME", W.zs("MWG Cmp Region")), W.sub("FNAM", W.zs("Comparison Region")),
                                  W.sub("WEAT", bytes([30, 20, 10, 10, 10, 5, 5, 5, 3, 2])),
                                  W.sub("BNAM", W.zs("mwg_cmp_lev")), W.sub("CNAM", bytes([12, 34, 56, 0])),
                                  W.sub("SNAM", W.zs("MWG Tone").ljust(32, b"\0")[:32] + bytes([40])),
                                  W.sub("SNAM", W.zs("Menu Click").ljust(32, b"\0")[:32] + bytes([7]))]))
    src = "Begin mwg_cmp_script\r\nshort x\r\nset x to 1\r\nEnd mwg_cmp_script\r\n"
    recs.append(W.record("SCPT", [W.sub("SCHD", W.zs("mwg_cmp_script").ljust(32, b"\0")[:32] + struct.pack("<5i", 1, 0, 0, 0, 2)),
                                  W.sub("SCVR", b"x\0"), W.sub("SCTX", src.encode("cp1252"))]))
    recs.append(W.record("SSCR", [W.sub("DATA", b"987654"), W.sub("NAME", W.zs("mwg_cmp_script"))]))
    # przedmiot ze skryptem: ContainerStore::stacks nigdy nie łączy go w stos (przypadek inv_stacks)
    recs.append(W.record("MISC", [W.sub("NAME", W.zs("mwg_cmp_scripted")), W.sub("MODL", W.zs("m\\spoon.nif")), W.sub("FNAM", W.zs("Cmp Scripted")),
                                  W.sub("MCDT", struct.pack("<fii", 0.5, 3, 0)), W.sub("SCRI", W.zs("mwg_cmp_script"))]))
    # skrypt globalny z obiektem docelowym (StartScript z jawnym odwołaniem – MWScript.object, przypadek types_d)
    def _scpt(name: str, var: str, body: str):
        txt = "Begin %s\r\nshort %s\r\n%sEnd %s\r\n" % (name, var, body, name)
        return W.record("SCPT", [W.sub("SCHD", W.zs(name).ljust(32, b"\0")[:32] + struct.pack("<5i", 1, 0, 0, 0, len(var) + 1)),
                                 W.sub("SCVR", var.encode() + b"\0"), W.sub("SCTX", txt.encode("cp1252"))])
    recs.append(_scpt("mwg_cmp_starter", "done",
                      "if ( done == 0 )\r\nset done to 1\r\n\"mwg_cmp_door\"->StartScript mwg_cmp_target\r\nendif\r\n"))
    recs.append(_scpt("mwg_cmp_target", "y", "set y to 2\r\n"))
    recs.append(W.record("SSCR", [W.sub("DATA", b"987655"), W.sub("NAME", W.zs("mwg_cmp_starter"))]))
    recs += _luacmp_dialogue()
    # core.dialogue (blok D): wszystkie typy DIAL, pola filtrów INFO, warunki (funkcje, zmienne, FLTV), zadania
    recs += [
        W.dial("Zeta Topic", 0),
        W.info("zt1", "", "zt2", "Zeta first.", actor="mwg_cmp_npc", disposition=30, rank=1, gender=1, pcrank=0,
               race="Dark Elf", cls="Commoner", faction="Morag Tong", cell="Lua Test Hall", pcfaction="Morag Tong",
               conditions=[("01000", 1), ("11642", 50.5), ("22sX0MwgGlob", 3), ("33sX4ZetaLocal", 2),
                           ("44JX3synth_q", 30), ("55IX0Synth_Item", 1), ("66DX0mwg_cmp_crea", 0),
                           ("77XX1NotHere", 0), ("18XX0Morag Tong", 0), ("29XX0Commoner", 0),
                           ("8AXX0Dark Elf", 1), ("9BXX0Some Cell", 1), ("0CsX1MissingLoc", 0)],
               result="set x to 1", sound="Vo\\D\\m\\Hlo_DM001.mp3"),
        W.info("zt2", "zt1", "", "Zeta second.", faction="FFFF"),
        W.dial("alpha topic", 0),
        W.info("at1", "", "", "Alpha.", gender=0),
        W.dial("MWG Voice", 1),
        W.info("v1", "", "", "Voice line.", typ=1, sound="vo\\x.wav"),
        W.dial("MWG Greet", 2),
        W.info("g1", "", "", "Greeting.", typ=2, conditions=[("01380", 1)]),
        W.dial("MWG Persuade", 3),
        W.info("p1", "", "", "Persuasion.", typ=3),
        W.dial("MWG_Quest", 4),
        W.info("q0", "", "q1", "The Test Quest", typ=4, quest="name"),
        W.info("q1", "q0", "q2", "Started.", typ=4, disposition=10),
        W.info("q2", "q1", "q3", "Finished.", typ=4, disposition=100, quest="finished"),
        W.info("q3", "q2", "", "Restarted.", typ=4, disposition=5, quest="restart", result="journal x 1"),
    ]
    recs.append(W.cell(LUACMP_CELL, (0, 0), True, refs, water=-1000.0, ambient=(0x404040, 0x808080, 0x202020, 0.5)))
    # przypadek coreapi: obiekty w komórkach, których gra nie wczytała (GCell:getAll – CellStore::load)
    far = [W.ref_subs(len(LUA_REFS) + 5, "synth_chest", (10.0, 20.0, 30.0), (0, 0, 0.5), extra={"lock_level": 33}),
           W.ref_subs(len(LUA_REFS) + 6, "synth_sword", (40.0, 50.0, 60.0), (0, 0, 0), extra={"health": 7}),
           W.ref_subs(len(LUA_REFS) + 7, "misc_synth_spoon", (70.0, 80.0, 90.0), (0, 0, 0))]
    # konwersja wybranych komórek eksportuje tylko umieszczone obiekty – modele przypadku switches
    far += [W.ref_subs(len(LUA_REFS) + 9 + i, rid, (500.0 + 100.0 * i, 0.0, 0.0), (0, 0, 0))
            for i, rid in enumerate(("mwg_cmp_lamp", "mwg_cmp_plant", "mwg_cmp_plantbox"))]
    recs.append(W.cell(LUACMP_FIELD, LUACMP_FIELD_GRID, False,
                       [W.ref_subs(len(LUA_REFS) + 8, "misc_synth_spoon",
                                   (LUACMP_FIELD_GRID[0] * 8192.0 + 100.0, LUACMP_FIELD_GRID[1] * 8192.0 + 200.0, 5.0), (0, 0, 0))]))
    recs.append(W.cell(LUACMP_ANNEX, (0, 0), True, far, water=-1000.0, ambient=(0x404040, 0x808080, 0x202020, 0.5)))
    recs += _luacmp_assets(data_dir)
    esm = data_dir / "mwg_luacmp.esm"
    esm.write_bytes(W.header([], len(recs), desc="synthetic Lua comparison", is_master=True) + b"".join(recs))
    return esm


DLG_NPC = "mwg_cmp_talker"


def _luacmp_dialogue() -> list:
    """Etap 12 (przypadek dialogue): rozmówca z rozbudowanym zadaniem – powitania wg stanu zadania, pytania z wynikami
    skryptów (dziennik, przedmioty, frakcja, zmienne lokalne i globalne, tematy), odmowa z postawy i odmowa usługi."""
    from .synthetic_actor import _aidt
    n = DLG_NPC
    src = "Begin mwg_cmp_talker_s\r\nshort helped\r\nshort seen\r\nset seen to 1\r\nEnd mwg_cmp_talker_s\r\n"
    var = b"helped\0seen\0"
    recs = [W.record("GLOB", [W.sub("NAME", W.zs("mwg_dg")), W.sub("FNAM", b"s"), W.sub("FLTV", struct.pack("<f", 0.0))]),
            W.record("SCPT", [W.sub("SCHD", W.zs("mwg_cmp_talker_s").ljust(32, b"\0") + struct.pack("<5i", 2, 0, 0, 0, len(var))),
                              W.sub("SCVR", var), W.sub("SCTX", src.encode("cp1252"))]),
            _npc(n, False, START_INVENTORY, faction="Morag Tong", rank=3, script="mwg_cmp_talker_s",
                 ai=[_aidt(hello=0, fight=0, flee=0, alarm=0)], cls="mwg_cmp_trader"),
            # usługi NPC z automatycznymi statystykami pochodzą z klasy (handel ubraniami)
            W.record("CLAS", [W.sub("NAME", W.zs("mwg_cmp_trader")), W.sub("FNAM", W.zs("Trader")),
                              W.sub("CLDT", struct.pack("<15i", 0, 1, 0, *range(10), 0, 0x08))])]
    q = "mwg_dq"
    recs += [
        W.dial("Greeting 1", 2),
        W.info("dg1", "", "dg2", "All is done. We may speak of the epilogue.", typ=2, actor=n, conditions=[("04JX3" + q, 100)]),
        W.info("dg2", "dg1", "dg3", "You carry the letter, I see. Ask about the errand.", typ=2, actor=n,
               conditions=[("04JX3" + q, 20), ("15IX3misc_soulgem_synth", 1)]),
        W.info("dg3", "dg2", "dg4", "Hello again, member.", typ=2, actor=n, conditions=[("01630", 1)], pcfaction="Morag Tong", pcrank=0),
        W.info("dg4", "dg3", "dg5", "Hello again.", typ=2, actor=n, conditions=[("01630", 1)]),
        W.info("dg5", "dg4", "", "First meeting. There is an errand, a trust and a rumour.", typ=2, actor=n,
               result="Journal %s 1\nset mwg_dg to mwg_dg + 1" % q),
        W.dial("a rumour", 0),
        W.info("dr1", "", "dr2", "The global is set. The rumour is true.", actor=n, conditions=[("02sX3mwg_dg", 2)]),
        W.info("dr2", "dr1", "", "Nobody knows.", actor=n, result="set mwg_dg to 2"),
        W.dial("a trust", 0),
        W.info("dt1", "", "", "You have my trust.", actor=n, disposition=95),
        W.dial("Info Refusal", 0),
        W.info("dx1", "", "", "I will not speak of that.", actor=n),
        W.dial("an epilogue", 0),
        W.info("de1", "", "", "The end.", actor=n, conditions=[("04JX3" + q, 100)], result="Journal mwg_dq2 5\nGoodbye"),
        W.dial("errand", 0),
        W.info("dn1", "", "dn2", "Thank you for the errand. Speak of an epilogue.", actor=n,
               conditions=[("04JX3" + q, 20), ("15IX3misc_soulgem_synth", 1)],
               result="Journal %s 100\nPlayer->RemoveItem misc_soulgem_synth 1\nPlayer->AddItem gold_001 250\n"
                      "PCJoinFaction \"Morag Tong\"\nPCRaiseRank \"Morag Tong\"\nModPCFacRep 7 \"Morag Tong\"\nModDisposition 50\nset helped to 2" % q),
        W.info("dn2", "dn1", "dn3", "Good. Take it.", actor=n, conditions=[("01500", 1)],
               result="Journal %s 20\nPlayer->AddItem misc_soulgem_synth 1\nset helped to 1" % q),
        W.info("dn3", "dn2", "dn4", "A pity. Think again: yes or no?", actor=n, conditions=[("01500", 2)],
               result="Journal %s 10\nChoice \"Fine\" 1 \"Never\" 3" % q),
        W.info("dn4", "dn3", "dn5", "Then go away.", actor=n, conditions=[("01500", 3)], result="Journal %s 15\nGoodbye" % q),
        W.info("dn5", "dn4", "dn6", "We already spoke of it.", actor=n, conditions=[("03sX3helped", 1)]),
        W.info("dn6", "dn5", "", "Will you run it?", actor=n, result="Choice \"Yes\" 1 \"No\" 2"),
        W.dial("Service Refusal", 0),
        W.info("ds1", "", "", "No barter for you.", actor=n, disposition=0, conditions=[("01500", 1), ("14JX4" + q, 100)]),
        W.dial(q, 4),
        W.info("dq0", "", "dq1", "The Errand", typ=4, quest="name"),
        W.info("dq1", "dq0", "dq10", "Met.", typ=4, disposition=1),
        W.info("dq10", "dq1", "dq15", "Refused once.", typ=4, disposition=10),
        W.info("dq15", "dq10", "dq20", "Refused for good.", typ=4, disposition=15),
        W.info("dq20", "dq15", "dq100", "Took %PCName's letter.", typ=4, disposition=20),
        W.info("dq100", "dq20", "", "Finished.", typ=4, disposition=100, quest="finished"),
        W.dial("mwg_dq2", 4),
        W.info("d2n", "", "d2a", "The Epilogue", typ=4, quest="name"),
        W.info("d2a", "d2n", "", "It began.", typ=4, disposition=5),
    ]
    return recs


# Etap 11B: zasoby testowe porównań okien i dźwięku modów (PCP, mwui) – własne, generowane (bez plików gry).
LUACMP_SIDES = ("top", "bottom", "left", "right")
LUACMP_CORNERS = ("top_left", "top_right", "bottom_left", "bottom_right")
LUACMP_CLASSES = ("acrobat", "agent", "archer", "assassin", "barbarian", "bard", "battlemage", "crusader", "healer",
                  "knight", "mage", "monk", "nightblade", "pilgrim", "rogue", "scout", "sorcerer", "spellsword",
                  "thief", "warrior", "witchhunter")
LUACMP_ATTRS = ("strength", "intelligence", "willpower", "agility", "speed", "endurance", "personality", "luck")
LUACMP_SOUNDS = {"Menu Click": ("Fx\\menu click.wav", 1200.0, 0.12), "MWG Tone": ("Fx\\mwg_tone.wav", 440.0, 1.0)}
LUACMP_MUSIC = {"Music/Special/MW_Triumph.mp3": (660.0, 2.0), "Music/mwg/mwg_theme.mp3": (330.0, 3.0)}


def _dds(path: Path, size: tuple, color: tuple, mark: tuple | None = None) -> None:
    """Nieskompresowany RGBA DDS: wypełnienie, ramka 1 px i (opcjonalnie) przekątna – widać skalowanie i obrót."""
    from PIL import Image, ImageDraw
    im = Image.new("RGBA", size, color)
    if mark is not None:
        d = ImageDraw.Draw(im)
        d.rectangle([0, 0, size[0] - 1, size[1] - 1], outline=mark)
        d.line([0, 0, size[0] - 1, size[1] - 1], fill=mark)
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)


def _luacmp_assets(data_dir: Path) -> list:
    import hashlib
    from .synthetic_actor import _wav
    def col(name: str) -> tuple:
        h = hashlib.md5(name.encode()).digest()
        return (60 + h[0] % 180, 60 + h[1] % 180, 60 + h[2] % 180, 255)
    tex = data_dir / "textures"
    for th, px in (("thin", 2), ("thick", 4)):
        for k in LUACMP_SIDES:
            _dds(tex / f"menu_{th}_border_{k}.dds", (32, px) if k in ("top", "bottom") else (px, 32), col(th + k))
        for k in LUACMP_CORNERS:
            _dds(tex / f"menu_{th}_border_{k}_corner.dds", (px, px), col(th + k))
    for k in LUACMP_SIDES:
        _dds(tex / f"menu_button_frame_{k}.dds", (32, 4) if k in ("top", "bottom") else (4, 32), col("bf" + k))
    for k in LUACMP_CORNERS:
        _dds(tex / f"menu_button_frame_{k}_corner.dds", (4, 4), col("bf" + k))
    _dds(tex / "menu_bar_gray.dds", (32, 8), (200, 200, 200, 255), (90, 90, 90, 255))
    for c in LUACMP_CLASSES:
        _dds(tex / "levelup" / f"{c}.dds", (256, 128), col(c), (255, 255, 255, 255))
    icons = data_dir / "icons"
    for rel in ("default icon.dds", "menu_number_dec.dds", "menu_number_inc.dds", "tx_goldicon.dds"):
        _dds(icons / rel, (32, 32), col(rel), (20, 20, 20, 255))
    for a in LUACMP_ATTRS:
        _dds(icons / "k" / f"attribute_{a}.dds", (32, 32), col(a), (250, 250, 250, 255))
    # correctIconPath/correctTexturePath: ikona tylko jako .tga, ikona jako .dds (rekord: .tga), obraz znaku urodzenia
    from PIL import Image
    (icons / "m").mkdir(parents=True, exist_ok=True)
    Image.new("RGB", (32, 32), (90, 30, 30)).save(icons / "m" / "mwg_cmp_tga.tga")
    _dds(icons / "m" / "mwg_cmp_dds.dds", (32, 32), col("mwg_cmp_dds"))
    (tex / "birthsigns").mkdir(parents=True, exist_ok=True)
    Image.new("RGB", (64, 32), (20, 20, 80)).save(tex / "birthsigns" / "synth_star.tga")
    recs = [W.record("MISC", [W.sub("NAME", W.zs(rid)), W.sub("MODL", W.zs("mwg\\cmp_door.nif")), W.sub("FNAM", W.zs(rid)),
                              W.sub("MCDT", struct.pack("<fii", 1.0, 1, 0)), W.sub("ITEX", W.zs(icon))])
            for rid, icon in (("mwg_cmp_icon_tga", "m\\mwg_cmp_tga.tga"), ("mwg_cmp_icon_dds", "m\\mwg_cmp_dds.tga"),
                              ("mwg_cmp_icon_none", "m\\mwg_cmp_none.tga"))]
    for sid, (rel, freq, secs) in LUACMP_SOUNDS.items():
        _wav(data_dir / "Sound" / rel.replace("\\", "/"), freq, secs)
        recs.append(W.record("SOUN", [W.sub("NAME", W.zs(sid)), W.sub("FNAM", W.zs(rel)), W.sub("DATA", bytes([255, 0, 255]))]))
    # muzyka: MP3 przez ffmpeg (gdy jest); bez ffmpeg porównanie muzyki zgłasza brak pliku, nie atrapę
    import shutil, subprocess, tempfile
    if shutil.which("ffmpeg"):
        for rel, (freq, secs) in LUACMP_MUSIC.items():
            out = data_dir / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            if not out.is_file():
                with tempfile.TemporaryDirectory() as td:
                    w = Path(td) / "t.wav"
                    _wav(w, freq, secs)
                    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(w), "-codec:a", "libmp3lame",
                                    "-b:a", "128k", str(out)], check=True)
    return recs


def write_plugin_gmsts(src: Path, out: Path, master: str = "mwg_synthtown.esm", default_gmsts: Path | None = None) -> Path:
    """Etap 11B: GMST z wtyczki moda (np. PotentialCharacterProgression.omwaddon – masterem jest Morrowind.esm,
    którego świat syntetyczny nie ma) przepisane bez zmian do wtyczki na świecie syntetycznym. Rekordy kopiowane
    bajt w bajt z pliku moda (tylko odczyt); powstaje osobny plik w katalogu danych testu. default_gmsts
    (apps/opencs/model/world/defaultgmsts.cpp) – dodatkowo tekstowe GMST gry (tekst = nazwa, bez tekstów Bethesdy),
    z których korzystają okna modów; liczbowe zostają z danych świata."""
    data = Path(src).read_bytes()
    recs = []
    i = 0
    while i + 16 <= len(data):
        tag = data[i:i + 4]
        size = struct.unpack_from("<I", data, i + 4)[0]
        if tag == b"GMST":
            recs.append(data[i:i + 16 + size])
        i += 16 + size
    if default_gmsts is not None:
        have = {r[16 + 8:16 + 8 + struct.unpack_from("<I", r, 20)[0]].rstrip(b"\0").decode("latin-1").lower() for r in recs}
        for name, typ, val in _default_gmsts(default_gmsts):
            if typ == "s" and name.lower() not in have:
                recs.append(_gmst(name, typ, val))
    out = Path(out)
    out.write_bytes(W.header([(master, 0)], len(recs), desc="GMST stand-in: " + Path(src).name, is_master=False)
                    + b"".join(recs))
    return out


# --- etap 11B blok C: komórki zewnętrzne spoza danych (onNewExterior, cellhandlers.lua) -----------------------
EXTRA_RECORD_TYPES = {b"WEAP", b"APPA", b"LOCK", b"REPA", b"PROB", b"CONT", b"BOOK", b"ALCH", b"INGR", b"LIGH",
                      b"MISC", b"ACTI", b"BSGN", b"ENCH", b"SPEL", b"CREA"}


def _record_id(rec: bytes) -> bytes:
    """Pierwszy podrekord NAME rekordu ESM3 (identyfikator)."""
    p = 16
    while p + 8 <= len(rec):
        tag, size = rec[p:p + 4], struct.unpack_from("<I", rec, p + 4)[0]
        if tag == b"NAME":
            return rec[p + 8:p + 8 + size].split(b"\0", 1)[0].lower()
        p += 8 + size
    return b""


def _luacmp_extra_records(existing: list) -> list:
    from . import synthetic_actor as SA
    have = {(r[:4], _record_id(r)) for r in existing}
    out = []
    for fn in (SA._stage3_records, SA._stage4_records, SA._stage5_records, SA._stage7_records, SA._stage7d_records, SA._stage8_records, SA._stage9_records, SA._stage10_records,
               SA._stage11_records):
        for r in fn():
            key = (r[:4], _record_id(r))
            if r[:4] in EXTRA_RECORD_TYPES and key not in have:
                have.add(key)
                out.append(r)
    for r in (SA._weapon(), SA._creature(), SA._trader()):
        key = (r[:4], _record_id(r))
        if key not in have:
            have.add(key)
            out.append(r)
    return out


def _levc(name: str, items: list, flags: int = 0, chance_none: int = 0) -> bytes:
    subs = [W.sub("NAME", W.zs(name)), W.sub("DATA", struct.pack("<i", flags)), W.sub("NNAM", bytes([chance_none])),
            W.sub("INDX", struct.pack("<i", len(items)))]
    for cid, lvl in items:
        subs += [W.sub("CNAM", W.zs(cid)), W.sub("INTV", struct.pack("<h", lvl))]
    return W.record("LEVC", subs)


def write_cells_test(data_dir: Path) -> Path:
    """mwg_cells.esp: lista „h2o_all_lev-2” (nazwa używana przez scripts/omw/cellhandlers.lua) ze stworzeniem
    syntetycznym oraz listy do testu LevelledCreature (zagnieżdżona, AllLevels, szansa „brak”)."""
    data_dir = Path(data_dir)
    recs = [_levc("h2o_all_lev-2", [("synth_creature", 1)]),
            _levc("mwg_lev_nested", [("h2o_all_lev-2", 1), ("synth_creature", 5)], flags=1),
            _levc("mwg_lev_none", [("synth_creature", 1)], chance_none=100),
            _levc("mwg_lev_high", [("synth_creature", 1), ("mwg_missing_creature", 3)])]
    esp = data_dir / "mwg_cells.esp"
    esp.write_bytes(W.header([("mwg_synthtown.esm", 0), ("mwg_actors.esp", 0)], len(recs),
                             desc="synthetic cell handler test", is_master=False) + b"".join(recs))
    return esp
