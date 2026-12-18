"""Porównanie zachowań AI (etap 8): parsowanie logu, dopasowanie aktorów, ocena zgodności."""
import json

from openmw_mcp import aicmp


def _actor(i, rec, start, samples, pkg, types=None):
    return {"kind": "actor", "id": i, "data": {"recordId": rec, "start": start, "samples": samples,
                                              "package": pkg, "packages": types or [pkg["type"]] * len(samples)}}


def test_parse_log(tmp_path):
    log = tmp_path / "openmw.log"
    log.write_text('x\n[Lua] RLF_AI actor "0x1" {"recordId":"fargoth","samples":[[0,0,0]]}\nRLF_AI DONE\n', encoding="utf-8")
    r = aicmp.parse_log(log)
    assert r == [{"kind": "actor", "id": "0x1", "data": {"recordId": "fargoth", "samples": [[0, 0, 0]]}}]


def test_request_lua():
    s = aicmp.request_lua({"pos": [1, 2, 3], "crime": {"victim": "a"}})
    assert s.startswith("--") and "pos = { 1, 2, 3 }" in s and 'victim = "a"' in s


def test_compare_agree_and_differ():
    eng = [_actor("e1", "Fargoth", [100, 100, 0], [[100, 100, 0], [400, 100, 0]], {"type": "Wander", "distance": 512}),
           _actor("e2", "guard", [-9000, -70000, 0], [[-9000, -70000, 0]], {"type": "Wander", "distance": 0}),
           _actor("e3", "far", [20000, 20000, 0], [[20000, 20000, 0]], {"type": "Wander", "distance": 0}),
           {"kind": "crime", "id": "assault", "data": {"seen": True, "bounty": 40, "guard_pursue": True, "victim_combat": True}}]
    ours = [{"kind": "meta", "id": "cells", "data": {"grids": [[0, 0], [-2, -9]]}},
            _actor("m#1", "fargoth", [110, 90, 0], [[110, 90, 0], [300, 300, 0]], {"type": "wander", "distance": 512}),
            _actor("m#2", "guard", [-9000, -70010, 0], [[-9000, -70010, 0]], {"type": "wander", "distance": 0}),
            {"kind": "crime", "id": "assault", "data": {"seen": True, "bounty": 40, "guard_pursue": True, "victim_combat": True}}]
    rep = aicmp.compare(eng, ours)
    assert rep["actors"]["matched"] == 2 and rep["actors"]["missing_in_ours"] == []   # „far” – poza komórkami
    assert rep["summary"]["ok"] and rep["summary"]["crime_agree"]
    ours[1]["data"]["package"]["distance"] = 256
    rep2 = aicmp.compare(eng, ours)
    assert not rep2["summary"]["ok"] and rep2["checks"]["wander_distance"] == {"agree": 1, "of": 2}
    json.dumps(rep2)


def test_leveled_spawn_not_missing():
    eng = [_actor("e1", "slaughterfish_small", [-8750, -81465, -182], [[-8750, -81465, -182]], {"type": "Wander", "distance": 1000})]
    ours = [{"kind": "meta", "id": "cells", "data": {"grids": [[-2, -10]], "spawn_points": [[-8750, -81460]]}}]
    rep = aicmp.compare(eng, ours)
    assert rep["actors"]["missing_in_ours"] == [] and rep["actors"]["leveled_spawn_differs"]["openmw_only"] == ["slaughterfish_small"]


def test_parse_log_joins_chunks(tmp_path):
    """Długie rekordy (dziennik OpenMW dzieli > 4 KB i gubi znak) – kawałki RLF_AIC składane w jeden rekord."""
    from openmw_mcp import aicmp
    import json as _json
    body = _json.dumps({"recordId": "teleri helvi", "idles": [""] * 900})
    s = 'actor "0x1" ' + body
    lines = [f"[00:00:00.000 I] Global[scripts/rlf_ai/global.lua]:\tRLF_AIC 1 {i + 1} {(len(s) + 2999) // 3000} {s[i * 3000:(i + 1) * 3000]}"
             for i in range((len(s) + 2999) // 3000)]
    lines.insert(1, '[00:00:00.000 I] Global[scripts/rlf_ai/global.lua]:\tRLF_AI actor "0x2" {"recordId": "rat"}')
    log = tmp_path / "openmw.log"
    log.write_text("\n".join(lines) + "\n", encoding="utf-8")
    res = aicmp.parse_log(log)
    ids = sorted(r["data"]["recordId"] for r in res)
    assert ids == ["rat", "teleri helvi"]
    assert len(next(r for r in res if r["id"] == "0x1")["data"]["idles"]) == 900


def test_run_godot_port_leg(tmp_path):
    """Strona portu z profilu (godot_profile): ai_compare.tscn bez okna, pozycja i żądanie jak OpenMW."""
    import json
    from types import SimpleNamespace
    env = SimpleNamespace(cfg={"profiles": {"openmwgodot": {"paths": {"godot": "/g", "project": "/p", "data": "/d"}}}},
                          p=lambda v: v)
    seen = {}

    def fake_run(cmd, **kw):
        seen["cmd"] = cmd
        out = next(a for a in cmd if a.startswith("--out=")).split("=", 1)[1]
        open(out, "w").write(json.dumps({"results": [{"kind": "actor", "id": "a", "data": {}}]}))
        return SimpleNamespace(returncode=0)
    r = aicmp.run_godot(env, {"godot_profile": "openmwgodot", "pos": [1.5, 2, 3]}, tmp_path, run=fake_run)
    assert r["status"] == "done" and len(r["results"]) == 1
    assert seen["cmd"][:5] == ["/g", "--headless", "--path", "/p", "res://tools/ai_compare.tscn"]
    assert "--pos=1.5,2,3" in seen["cmd"] and "--data=/d" in seen["cmd"]


def test_run_godot_uses_openmw_profile_settings(tmp_path, monkeypatch):
    """Etap 10 § 20: strona portu z ustawieniami profilu OpenMW przebiegu (trudność, zasięg aktorów, przejścia)."""
    import json
    from types import SimpleNamespace
    from openmw_mcp import profiles
    env = SimpleNamespace(cfg={"profiles": {"openmwgodot": {"paths": {"godot": "/g", "project": "/p", "data": "/d"}}}},
                          p=lambda v: v)
    asked = []

    def fake_settings(e, ref="official-ref", overrides=None):
        asked.append(ref)
        return {"smooth_animation_transitions": True, "difficulty": 25, "actors_processing_range": 5000}
    monkeypatch.setattr(profiles, "port_render_settings", fake_settings)
    seen = {}

    def fake_run(cmd, **kw):
        seen["cmd"] = cmd
        out = next(a for a in cmd if a.startswith("--out=")).split("=", 1)[1]
        open(out, "w").write(json.dumps({"results": []}))
        return SimpleNamespace(returncode=0)
    aicmp.run_godot(env, {"godot_profile": "openmwgodot", "ref_profile": "official-ref-ini"}, tmp_path, run=fake_run)
    sf = next(a for a in seen["cmd"] if a.startswith("--settings=")).split("=", 1)[1]
    sets = json.loads(open(sf).read())
    assert asked == ["official-ref-ini"]
    assert sets["difficulty"] == 25 and sets["actors_processing_range"] == 5000 and sets["smooth_animation_transitions"]


def test_game_keys_from_profile():
    from openmw_mcp import profiles
    out = profiles.port_render_settings_from({"Game": {"difficulty": "-30", "actors processing range": "4000"}})
    assert out["difficulty"] == -30 and out["actors_processing_range"] == 4000
