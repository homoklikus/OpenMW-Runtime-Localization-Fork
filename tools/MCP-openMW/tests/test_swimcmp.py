"""Porównanie pływania (swimcmp): żądanie, Lua, podsumowanie faz i różnice."""
import json

from openmw_mcp import swimcmp


def _s(t, phase, z, group, speed=1.0, swimming=True, yaw=0.0):
    g = {"group": group, "time": 0.0, "speed": speed}
    return {"t": t, "phase": phase, "pos": [0.0, t * 100.0, z], "yaw": yaw, "pitch": 0.0, "swimming": swimming,
            "water": 0.0, "hspeed": 100.0, "groups": {"lower": g, "torso": g, "larm": g, "rarm": g}}


def test_request_defaults_and_lua():
    r = swimcmp.request({"pos": [1, 2, 3], "unknown": 1})
    assert r["pos"] == [1, 2, 3] and "unknown" not in r and r["phases"][0]["name"] == "idle"
    lua = swimcmp.request_lua(r)
    assert lua.startswith("-- Wygenerowano") and "phases = {" in lua and "run = true" in lua


def test_summarize_and_compare():
    eng = [_s(i * 0.1, "walk", -90.0, "swimwalkforward") for i in range(10)]
    ours = [_s(i * 0.1, "walk", -90.0, "SwimWalkForward") for i in range(10)]
    rep = swimcmp.compare(eng, ours)
    assert rep["summary"]["phases_with_diff"] == 0
    ours2 = [_s(i * 0.1, "walk", -40.0, "idleswim", speed=2.0) for i in range(10)]
    rep2 = swimcmp.compare(eng, ours2)
    d = rep2["rows"][0]["diff"]
    assert d["lower"] == ["swimwalkforward", "idleswim"] and "z_water" in d


def test_pending_request(tmp_path):
    run = tmp_path / "Raporty/mcp/records/2026"
    run.mkdir(parents=True)
    assert swimcmp.pending_request(run) is None
    p = tmp_path / "Raporty/mcp/swim/pending"
    p.mkdir(parents=True)
    (p / "request.json").write_text("{}")
    assert swimcmp.pending_request(run) == {}
    assert (run / "swim_pending_used.json").is_file() and not (p / "request.json").exists()


def test_parse_actor():
    a = swimcmp.parse_log_actor('x\n[1 I] L: RLF_SWIM actor {"race":"dark elf","male":true,"height":1}\n')
    assert a["race"] == "dark elf" and a["male"] is True
    assert swimcmp.parse_log_actor("nic") == {}
