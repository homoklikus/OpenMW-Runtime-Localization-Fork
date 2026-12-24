"""Porównanie tras przypadku det_routes (nearby.findPath na węzłach PGRD i przejazdy NPC) z dwóch dzienników.

python3 tools/compare_routes.py PRACA/det_routes.omw.log PRACA/det_routes.godot.log [--json wynik.json]
Zgodność osiągalności (status), stosunek długości tras i wyniki przejazdów (dotarcie, czas, droga) na miejsce.
"""
import argparse
import json
import re
import statistics as st
import sys
from pathlib import Path


def read(p):
    nav, trips = {}, {}
    for ln in Path(p).read_text(encoding="utf-8", errors="replace").splitlines():
        m = re.search(r"RLF_LUA (n|t)_(\w+?)_(\d+) (\{.*\})", ln)
        if not m:
            continue
        d = json.loads(m[4])
        if m[1] == "n":
            nav.setdefault(m[2], {})[int(m[3])] = d
        else:
            trips.setdefault(m[2], {})[int(m[3])] = d
    return {k: [x for i in sorted(v) for x in v[i]["path"]] for k, v in nav.items()}, trips, {k: v[0].get("on") for k, v in nav.items() if 0 in v}


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("omw")
    ap.add_argument("port")
    ap.add_argument("--json")
    a = ap.parse_args(argv)
    (na, ta, oa), (nb, tb, ob) = read(a.omw), read(a.port)
    rep = {}
    ok = lambda s: s.startswith("0:")
    for k in na:
        if k not in nb:
            rep[k] = {"brak": True}
            continue
        pairs = list(zip(na[k], nb[k]))
        same = sum(ok(x) == ok(y) for x, y in pairs)
        ratio = [float(y.split(":")[1]) / float(x.split(":")[1]) for x, y in pairs if ok(x) and ok(y) and float(x.split(":")[1]) > 100]
        r = {"węzły_na_siatce": [oa.get(k), ob.get(k)], "trasy": len(pairs), "osiągalność_zgodna": same,
             "osiągalne": [sum(ok(x) for x, _ in pairs), sum(ok(y) for _, y in pairs)]}
        if ratio:
            r["długość_mediana"] = round(st.median(ratio), 3)
            r["długość_ponad_15%"] = sum(abs(v - 1) > 0.15 for v in ratio)
        t = sorted(set(ta.get(k, {})) | set(tb.get(k, {})))
        both = [(ta[k][i], tb[k][i]) for i in t if i in ta.get(k, {}) and i in tb.get(k, {})]
        r["przejazdy"] = {"liczba": [len(ta.get(k, {})), len(tb.get(k, {}))], "dotarcie": [sum(x["ok"] for x, _ in both), sum(y["ok"] for _, y in both)],
                          "inny_wynik": [i for i in t if i in ta.get(k, {}) and i in tb.get(k, {}) and ta[k][i]["ok"] != tb[k][i]["ok"]]}
        dt = [y["t"] / x["t"] for x, y in both if x["ok"] and y["ok"] and x["t"] > 0]
        if dt:
            r["przejazdy"]["czas_mediana"] = round(st.median(dt), 3)
        rep[k] = r
        print(k, json.dumps(r, ensure_ascii=False))
    if a.json:
        Path(a.json).write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
