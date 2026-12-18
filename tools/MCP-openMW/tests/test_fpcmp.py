"""Etap 10: porównanie broni i czarów w pierwszej osobie (fpcmp.py) – parsowanie dzienników i ocena zdarzeń."""
import json
from pathlib import Path

from openmw_mcp import fpcmp, placement

ENGINE_LOG = """[20:00:01.000 I] RLF_FP KEY {"sc":"1h","t":0.700,"group":"weapononehand","key":"equip stop","time":0.733}
[20:00:01.100 I] RLF_FP STATE {"ev":"s","sc":"1h","t":0.800,"stance":1,"group":"weapononehand","time":0.8,"use":0,"step":"ready"}
[20:00:02.000 I] RLF_FP KEY {"sc":"1h","t":1.900,"group":"weapononehand","key":"chop max attack","time":2.100}
[20:00:02.500 I] RLF_FP KEY {"sc":"1h","t":2.400,"group":"weapononehand","key":"chop hit","time":2.300}
"""
GODOT_LOG = """MWGODOT_FP KEY {"group":"WeaponOneHand","key":"equip stop","sc":"1h","t":0.69,"time":0.733}
MWGODOT_FP KEY {"group":"WeaponOneHand","key":"chop max attack","sc":"1h","t":1.95,"time":2.1}
MWGODOT_FP KEY {"group":"WeaponOneHand","key":"chop small follow start","sc":"1h","t":2.5,"time":2.4}
MWGODOT_FP READY 1h-hit
"""
REQ = {"scenarios": [{"id": "1h", "kind": "weapon", "weapon": "iron dagger",
                      "shots": [{"id": "drawn", "key": "equip stop"}, {"id": "hit", "key": "chop hit"}]}]}


def test_parse_engine_and_godot():
    e = fpcmp.parse_text(ENGINE_LOG)
    assert [k["key"] for k in e["keys"]] == ["equip stop", "chop max attack", "chop hit"]
    assert e["states"][0]["step"] == "ready"
    g = fpcmp.parse_text(GODOT_LOG, "MWGODOT_FP")
    assert len(g["keys"]) == 3


def test_compare_reports_missing_and_timing():
    e = fpcmp.parse_text(ENGINE_LOG)
    e["shots"] = [{"id": "1h-drawn", "file": "a"}, {"id": "1h-hit", "file": "b"}]
    g = fpcmp.parse_text(GODOT_LOG, "MWGODOT_FP")
    g["shots"] = [{"id": "1h-hit", "file": "c"}]
    rep = fpcmp.compare(REQ, e, g)["scenarios"][0]
    s = rep["summary"]
    assert s["keys_both"] == 2
    assert s["only_openmw"] == ["chop hit"]               # klucz trafienia nie wystąpił w porcie – niezgodność
    assert s["only_ours"] == ["chop small follow start"]
    assert s["max_abs_anim_dt"] == 0.0
    assert all(k["same_group"] for k in rep["keys"] if k["openmw"] and k["ours"])
    assert s["shots_both"] == 1


def test_fp_position_is_gated():
    pts, errors = placement.request_points("fp", {"pos": [1, 2, 3]})
    assert [p["id"] for p in pts] == ["gracz"] and not errors


def test_request_lua(tmp_path):
    plan = {"run_dir": str(tmp_path), "cmd": ["openmw", "--start=Balmora"]}
    (tmp_path / "data").mkdir()
    (tmp_path / "cfg").mkdir()
    req = dict(REQ, pos=[1, 2, 3], yaw=0.5, start_cell="Seyda Neen", resolution=[800, 600])
    p = fpcmp.prepare_from_plan(plan, req)
    lua = (tmp_path / "data/scripts/rlf_fp/request.lua").read_text(encoding="utf-8")
    assert lua.startswith("return {") and "resolution" not in lua and "iron dagger" in lua
    assert "--start=Seyda Neen" in p["cmd"]
    cfg = (tmp_path / "cfg/settings.cfg").read_text(encoding="utf-8")
    assert "resolution x = 800" in cfg and "grab cursor = false" in cfg


def test_travel_parse_and_summary():
    from openmw_mcp import travelcmp
    text = """[10:00:00.000 I] RLF_TRAVEL DOORS 5
[10:00:01.000 I] RLF_TRAVEL S {"trial":1,"t":0.25,"pos":[0,0,0],"dist":900.0,"pkg":"Travel","doors":[{"pos":[1,2,3],"state":"0","rotz":0}]}
[10:00:02.000 I] RLF_TRAVEL S {"trial":1,"t":3.50,"pos":[0,0,0],"dist":400.0,"pkg":"Travel","doors":[{"pos":[1,2,3],"state":"1","rotz":0.5}]}
[10:00:05.000 I] RLF_TRAVEL END {"trial":1,"t":9.00,"reached":true}
"""
    rows = travelcmp.parse_text(text, "RLF_TRAVEL")
    s = travelcmp.summarize(rows)
    assert s[0]["reached"] is True and s[0]["door_open_t"] == 3.5 and s[0]["closest"] == 400.0
    pts, err = placement.request_points("travel", {"pos": [1, 1, 1], "actor_pos": [2, 2, 2], "dest": [3, 3, 3],
                                                    "cell": "X"})
    assert len(pts) == 3 and all(p["interior"] == "X" for p in pts)


def test_foreign_key_events_skipped():
    """Klucz wieloliniowy KF: „spellcast: equip stop” wywołany startem idlespell (czas grupy przed kluczem)
    nie jest końcem dobycia – liczy się zdarzenie z czasem grupy ≥ czasu klucza."""
    rows = [
        {"sc": "t", "t": 0.507, "group": "spellcast", "key": "equip start", "time": 191.34, "foreign": 0},
        {"sc": "t", "t": 0.507, "group": "spellcast", "key": "equip stop", "time": 191.34, "foreign": 1},
        {"sc": "t", "t": 0.701, "group": "spellcast", "key": "equip stop", "time": 191.533, "foreign": 0},
    ]
    rows += [
        {"sc": "t", "t": 2.267, "group": "spellcast", "key": "unequip start", "time": 196.661, "ktime": 193.133},
        {"sc": "t", "t": 4.542, "group": "spellcast", "key": "unequip start", "time": 193.140, "ktime": 193.133},
    ]
    ev = fpcmp._events(rows, "t")
    assert ev["unequip start"]["t"] == 4.542
    assert ev["equip stop"]["t"] == 0.701
    assert ev["equip start"]["t"] == 0.507


def test_port_render_settings_follow_reference_profile():
    """Port dostaje ustawienia renderowania profilu OpenMW (match sunlight to sun, mgła) + nadpisania przebiegu."""
    from openmw_mcp import profiles
    merged = {"Shaders": {"match sunlight to sun": "true"},
              "Fog": {"exponential fog": "false", "radial fog": "true", "sky blending start": "0.7"}}
    got = profiles.port_render_settings_from(merged)
    assert got == {"match_sunlight_to_sun": True, "fog_exponential": False, "fog_radial": True,
                   "fog_sky_blending_start": 0.7}
    full = {**merged, "Shadows": {"enable shadows": "false"},
            "Water": {"refraction": "true", "sunlight scattering": "true", "wobbly shores": "false",
                      "reflection detail": "2"}}
    got = profiles.port_render_settings_from(full)
    assert got["shadows"] == "off" and got["water_refraction"] is True and got["sunlight_scattering"] is True
    assert got["wobbly_shores"] is False and got["water_reflection_detail"] == 2
    assert profiles.port_render_settings_from({"Shadows": {"enable shadows": "true"}})["shadows"] == "medium"
    got = profiles.port_render_settings_from(merged, {"Fog": {"exponential fog": "true"}})
    assert got["fog_exponential"] is True and got["match_sunlight_to_sun"] is True
    assert profiles.port_render_settings_from({}) == {}


def test_run_godot_uses_x11_environment(tmp_path, monkeypatch):
    """Port w pierwszej osobie startuje ze środowiskiem X11 zrzutów (bez niego – Wayland: fokus, zawieszenie)."""
    from types import SimpleNamespace
    from openmw_mcp import capture, profiles
    env = SimpleNamespace(cfg={"profiles": {"openmwgodot": {"paths": {"godot": "g", "project": "p", "data": "d"}}}},
                          p=lambda v: v)
    monkeypatch.setattr(profiles, "port_render_settings", lambda e, ref: {})
    monkeypatch.setattr(capture, "x11_env", lambda: {"XAUTHORITY": "/run/user/1000/xauth_test", "DISPLAY": ":1"})
    seen = {}

    def fake_run(cmd, **kw):
        seen.update(kw.get("env") or {})
        return SimpleNamespace(returncode=0)
    monkeypatch.setattr(fpcmp.subprocess, "run", fake_run)
    fpcmp.run_godot(env, {"scenarios": []}, tmp_path)
    assert seen.get("XAUTHORITY") == "/run/user/1000/xauth_test" and seen.get("DISPLAY") == ":1"


def test_port_settings_cover_game_camera_groundcover():
    """Etap 10 § 20: przejścia animacji, zasięg widzenia i trawy (j. → m), daleki teren, woda – z profilu
    odniesienia (openmw-ref: viewing distance 32768, Groundcover rendering distance 4000), nie stałe narzędzia."""
    from openmw_mcp import profiles
    got = profiles.port_render_settings_from({
        "Game": {"smooth animation transitions": "true"}, "Terrain": {"distant terrain": "true"},
        "Camera": {"viewing distance": "32768", "small feature culling": "true"},
        "Groundcover": {"enabled": "true", "density": "1", "rendering distance": "4000"},
        "General": {"anisotropy": "16"}, "Water": {"shader": "true", "rtt size": "2048", "rain ripple detail": "2"}})
    assert got["smooth_animation_transitions"] is True and got["distant_terrain"] is True
    assert abs(got["view_distance"] - 468.177) < 0.01 and abs(got["grass_distance"] - 57.15) < 0.01
    assert got["grass"] is True and got["grass_density"] == 1.0 and got["anisotropy"] == 16
    assert got["water_shader"] is True and got["water_rtt_size"] == 2048 and got["rain_ripple_detail"] == 2
    assert got["small_feature_culling"] is True


def test_capture_port_settings_from_compared_profile():
    """Ustawienia portu z profilu OpenMW porównywanego w przebiegu (np. official-ref-ini), nie zawsze official-ref."""
    from openmw_mcp import capture

    class E:
        cfg = {"profiles": {"official-ref": {"target": "official"}, "official-ref-ini": {"target": "official"},
                            "openmwgodot": {"target": "external"}}}
    assert capture._official_profile(E(), {"profiles": ["official-ref-ini", "openmwgodot"]}) == "official-ref-ini"
    assert capture._official_profile(E(), {"profiles": ["openmwgodot"]}) == "official-ref"
    assert capture._official_profile(E(), None) == "official-ref"
