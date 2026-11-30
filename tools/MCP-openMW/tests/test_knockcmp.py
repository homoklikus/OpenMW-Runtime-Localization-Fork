"""knockcmp: odczyt dziennika, podsumowanie próbek nokautu, porównanie."""
from openmw_mcp import knockcmp


def _samples(t_ko, t_up, regen, f0=-20.0, step=0.1, total=10.0):
    rows, t = [], 0.0
    while t <= total:
        g = "knockout" if t_ko <= t < t_up else "idle"
        rows.append([round(t, 2), g, g, f0 + regen * t, g == "knockout", False, -1])
        t += step
    return [{"kind": "samples", "id": "x", "data": {"samples": rows}}]


def test_parse_log(tmp_path):
    log = tmp_path / "openmw.log"
    log.write_text('a\nRLF_KNOCK meta "victim" {"recordId":"fargoth"}\nRLF_KNOCK samples "fargoth" {"samples":[[0,"idle","",-5,false,false,-1],'
                   '\n[17:41:04.705 *] [1,"idle","",-4,false,false,-1]]}\nRLF_KNOCK DONE\n')
    r = knockcmp.parse_log(log)
    assert [x["kind"] for x in r] == ["meta", "samples"]
    assert r[1]["data"]["samples"][0][1] == "idle" and len(r[1]["data"]["samples"]) == 2   # wiersz podzielony


def test_request_lua():
    s = knockcmp.request_lua({"pos": [1, 2, 3], "victim": "fargoth", "fatigue": -20})
    assert "victim = \"fargoth\"" in s and "fatigue = -20" in s


def test_summarize_and_compare():
    a = knockcmp.summarize(_samples(0.2, 5.0, 4.0))
    assert a["knockout"] and abs(a["t_start"] - 0.2) < 0.01 and abs(a["duration"] - 4.8) < 0.11
    assert abs(a["regen_per_s"] - 4.0) < 0.01
    rep = knockcmp.compare(_samples(0.2, 5.0, 4.0), _samples(0.2, 5.2, 4.1))
    assert rep["summary"]["ok"] and rep["checks"]["duration_ok"] and rep["checks"]["regen_ok"]
    bad = knockcmp.compare(_samples(0.2, 5.0, 4.0), _samples(0.2, 9.0, 2.0))
    assert not bad["summary"]["ok"]
    none = knockcmp.compare(_samples(0.2, 5.0, 4.0), _samples(99, 99, 4.0))
    assert not none["checks"]["knockout"]
