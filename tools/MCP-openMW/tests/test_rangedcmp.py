"""rangedcmp: odczyt dziennika, podsumowanie strzałów, porównanie statystyczne."""
from openmw_mcp import rangedcmp


def _every(i, p):
    """Deterministyczny ciąg zdarzeń o częstości p (bez losowania – test nie zależy od ziarna)."""
    return int((i + 1) * p) > int(i * p)


def _shots(series, n, p_contact, p_succ, dmg, cond=1, ammo="iron arrow", store=0.25, seed=0):
    out, inv, k = [], 0, 0
    for i in range(n):
        hits = []
        if _every(i, p_contact):
            ok = _every(k, p_succ)
            k += 1
            hits = [{"successful": ok, "damage": dmg if ok else 0, "strength": 1.0, "hit_dz": 70}]
            if ok and _every(i, store):
                inv += 1
        out.append({"series": series, "n": i + 1, "hits": hits, "ammo": ammo, "cond_before": 500, "cond_after": 500 - cond,
                    "ammo_before": 20, "ammo_after": 19, "world_ammo_before": 0, "world_ammo_after": 0,
                    "victim": {"health_lost": dmg if hits and hits[0]["successful"] else 0, "ammo_in_inventory": inv}})
    return out


def test_parse_text():
    t = ('x\nRLF_RANGED meta {"victim":"guar"}\nRLF_RANGED shot {"series":"a","n":1,'
         '\n[17:41:04.705 *] "hits":[]}\nRLF_RANGED ERROR boom\nRLF_RANGED DONE\n')
    r = rangedcmp.parse_text(t)
    assert r["meta"]["victim"] == "guar" and r["shots"][0]["n"] == 1 and r["errors"] == ["boom"]


def test_request_defaults_and_lua():
    r = rangedcmp.request({"victim": "rat", "bogus": 1})
    assert r["victim"] == "rat" and "bogus" not in r and any(s["name"] == "unaware_m100" for s in r["series"])
    s = rangedcmp.request_lua({"victim": "guar", "pos": [1, 2, 3]})
    assert 'victim = "guar"' in s


def test_summarize_store_deltas():
    sh = _shots("a", 40, 1.0, 1.0, 10.0, store=1.0) + _shots("b", 5, 1.0, 1.0, 10.0, store=0.0, seed=2)
    for s in sh[40:]:
        s["victim"]["ammo_in_inventory"] = 40           # licznik skumulowany – druga seria nic nie dokłada
    sm = rangedcmp.summarize({"shots": sh})
    assert sm["a"]["victim_ammo_stored"] == 40 and sm["b"]["victim_ammo_stored"] == 0
    assert sm["a"]["contact_rate"] == 1.0 and sm["a"]["damage_mean"] == 10.0 and sm["a"]["cond_loss_per_shot"] == 1


def test_compare_statistics():
    a = {"shots": _shots("chance", 40, 1.0, 0.5, 12.0, seed=3) + _shots("aware_m100", 10, 1, 1, 10.0, seed=4)
         + _shots("unaware_m100", 10, 1, 1, 15.0, seed=5)}
    b = {"shots": _shots("chance", 40, 1.0, 0.55, 12.5, seed=6) + _shots("aware_m100", 10, 1, 1, 10.0, seed=7)
         + _shots("unaware_m100", 10, 1, 1, 15.0, seed=8)}
    rep = rangedcmp.compare(a, b)
    assert rep["summary"]["series_ok"] == 3 and rep["summary"]["crit_ok"]
    bad = {"shots": _shots("chance", 40, 0.3, 0.1, 30.0, seed=9) + _shots("aware_m100", 10, 1, 1, 10.0, seed=7)
           + _shots("unaware_m100", 10, 1, 1, 10.0, seed=8)}
    rep2 = rangedcmp.compare(a, bad)
    row = [r for r in rep2["rows"] if r["series"] == "chance"][0]
    assert not row["checks"]["contact"] and not row["checks"]["damage_mean"] and rep2["summary"]["crit_ok"] is False
