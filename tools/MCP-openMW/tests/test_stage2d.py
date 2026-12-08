"""Etap 2d portu (NPC): ujęcia NPC z przodu, zamrażanie aktorów w OpenMW, kolejka ujęć."""

from __future__ import annotations

import json
import math
from pathlib import Path

from openmw_mcp import capture


def test_npc_shot_faces_actor():
    ref = {"id": "fargoth", "pos": [100.0, 200.0, 50.0], "rotz": math.pi / 2, "cell": [0, 0]}   # patrzy w +X
    s = capture.npc_shot(ref, "npc-fargoth", distance=230.0, eye=105.0, look=85.0)
    assert abs(s.camera[0] - 330.0) < 0.2 and abs(s.camera[1] - 200.0) < 0.2 and s.camera[2] == 155.0
    assert abs(s.yaw - (-math.pi / 2)) < 1e-4                      # kamera patrzy w −X, na NPC
    assert 0.0 < s.pitch < 0.2 and s.player[0] > s.camera[0]       # gracz za kamerą
    assert s.actors == [{"id": "fargoth", "pos": [100.0, 200.0, 50.0], "rotz": math.pi / 2}]
    lua = capture.scenario_lua([s], capture.DEFAULT_TIMING)
    assert 'actors = { { id = "fargoth"' in lua and "fov = 55.0" in lua and "visibility" not in lua
    plain = capture.scenario_lua([capture.Shot("x", [0, 0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0], 0.0, 0.0)],
                                 capture.DEFAULT_TIMING)
    assert "actors" not in plain and "fov" not in plain


def test_capture_lua_freezes_actors():
    root = Path(capture.LUA_DIR)
    assert "CUSTOM: scripts/rlf_capture/actor.lua" in (root / "rlf_capture.omwscripts").read_text()
    g = (root / "scripts/rlf_capture/global.lua").read_text()
    assert "freezeActors" in g and "addScript('scripts/rlf_capture/actor.lua')" in g
    assert "removePackages" in (root / "scripts/rlf_capture/actor.lua").read_text()
    assert "math.rad(shot.fov)" in (root / "scripts/rlf_capture/player.lua").read_text()


def test_queue_replaces_shots(tmp_path):
    class E:
        cfg = {"profiles": {"ext": {"target": "external", "paths": {}, "command": ["true", "{shots}", "{out}"]}}}

        def p(self, rel):
            return Path(rel)

    zr = tmp_path / "zrzuty"
    run_dir = zr / "2026-01-01-porownanie"
    capture.prepare(E(), "ext", [capture.Shot("c0_0", [0, 0], [0.0] * 3, [0.0] * 3, 0.0, 0.0)], run_dir)
    s = capture.npc_shot({"id": "a", "pos": [0.0, 0.0, 0.0], "rotz": 0.0}, "npc-a")
    from dataclasses import asdict
    (zr / capture.QUEUE_NAME).write_text(json.dumps({"shots": [asdict(s)]}))
    q = capture.apply_queue(run_dir, E())
    assert q == {"shots": ["npc-a"], "profiles": ["ext"]}
    sj = json.loads((run_dir / "ext/shots.json").read_text())
    assert [x["id"] for x in sj["shots"]] == ["npc-a"] and sj["shots"][0]["actors"][0]["id"] == "a"
    assert not (zr / capture.QUEUE_NAME).exists() and (run_dir / capture.QUEUE_NAME).is_file()
    assert capture.apply_queue(run_dir, E()) is None


def test_queue_options_no_focus_and_resolution(tmp_path, monkeypatch):
    """Etap 10: kolejka ujęć z opcjami – 3440×1440, kursor nieprzechwytywany, zrzut bez aktywowania okna."""
    class E:
        cfg = {"profiles": {"ext": {"target": "external", "paths": {}, "command": ["true", "{shots}", "{out}"]}}}

        def p(self, rel):
            return Path(rel)

    zr = tmp_path / "zrzuty"
    run_dir = zr / "2026-01-01-porownanie"
    shot = capture.Shot("c0_0", [0, 0], [0.0] * 3, [0.0] * 3, 0.0, 0.0)
    capture.prepare(E(), "ext", [shot], run_dir)
    from dataclasses import asdict
    (zr / capture.QUEUE_NAME).write_text(json.dumps({"shots": [asdict(shot)],
                                                     "options": {"resolution": [3440, 1440], "no_focus": True,
                                                                 "port_settings": {"distant_terrain": True}}}))
    capture.apply_queue(run_dir, E())
    sj = json.loads((run_dir / "ext/shots.json").read_text())
    assert sj["shots"][0]["port_settings"] == {"resolution": "3440x1440", "distant_terrain": True}
    st = capture._options_settings({"resolution": [3440, 1440]})
    assert st["Video"]["resolution x"] == "3440" and st["Input"]["grab cursor"] == "false"
    assert capture.SETTINGS_OVERRIDES["Video"]["resolution x"] == "1920"          # domyślne bez zmian
    calls = []
    monkeypatch.setattr(capture, "_x", lambda cmd, timeout=10.0: calls.append(cmd) or
                        type("R", (), {"returncode": 1, "stdout": "", "stderr": ""})())
    sd = tmp_path / "shots"
    sd.mkdir()
    assert capture.grab("0x1", sd, tmp_path / "x.png", wait=0.3, no_focus=True) == "failed"
    assert not any("windowactivate" in c for c in calls)
    assert calls[0] == ["xdotool", "key", "--window", "0x1", "F12"]


def test_shot_settle_in_scenario():
    s = capture.Shot("w", [0, 0], [0.0] * 3, [0.0] * 3, 0.0, 0.0, weather="Rain", settle=75.0, timeScale=1.0)
    lua = capture.scenario_lua([s], capture.DEFAULT_TIMING)
    assert "settle = 75.0" in lua and "timeScale = 1.0" in lua
    assert "settle" not in capture.scenario_lua([capture.Shot("c", [0, 0], [0.0] * 3, [0.0] * 3, 0.0, 0.0)],
                                                capture.DEFAULT_TIMING).split("shots")[1]
    g = (Path(capture.LUA_DIR) / "scripts/rlf_capture/global.lua").read_text()
    assert "local first = S.shots[1]" in g
    assert "shot.settle or S.settleSeconds" in g and "shot.timeScale or S.fastTimeScale" in g


def test_fallback_lines(tmp_path):
    f = tmp_path / "fallbacks.json"
    f.write_text(json.dumps({"format": "mwgodot-fallbacks", "version": 1,
                             "values": {"Moons_Masser_Size": "94", "Weather_Ashstorm_Transition_Delta": ".035",
                                        "Empty": "", "Weather_Blizzard_Ambient_Loop_Sound_ID": " Blizzard"}}))
    lines = capture.fallback_lines(str(f)).splitlines()
    assert "fallback=Moons_Masser_Size,94" in lines and "fallback=Weather_Ashstorm_Transition_Delta,.035" in lines
    assert not any(l.startswith("fallback=Empty") for l in lines) and len(lines) == 3
    assert capture.fallback_lines(None) == ""
