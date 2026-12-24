#!/usr/bin/env python3
"""Porównanie wielokrotnych przebiegów OpenMW i portu, gdy wynik zależy od losowania albo od podziału czasu na klatki.

Wejście: listy migawek JSON (po jednej na przebieg) z obu silników. Każde pole (liść) jest klasyfikowane:
  zgodne       – w obu silnikach zawsze ta sama, równa wartość (porównanie dokładne, z tolerancją)
  różne        – w obu silnikach stała wartość, ale inna
  losowe-ok    – wartość zmienia się między przebiegami, a rozkłady nie różnią się istotnie
  losowe-różne – rozkłady różnią się istotnie (test permutacyjny: średnia i odległość Kołmogorowa–Smirnowa dla
                 liczb, chi-kwadrat dla pozostałych; poziom istotności z poprawką Holma dla wszystkich pól)
  za-mało      – liczba przebiegów nie pozwala na wynik istotny nawet przy całkowicie rozłącznych próbach
„losowe-ok” nie jest dowodem równości: raport podaje najmniejszą różnicę średnich, którą test mógł wykryć (80 % mocy).
Powtarzalność: --same-a/--same-b – dwa przebiegi tego samego silnika z tym samym ziarnem; pola, które się w nich
różnią, zależą od czasu, nie od ziarna.
"""
from __future__ import annotations
import argparse, json, math, sys
from pathlib import Path


def leaves(v, path="", out=None):
    out = {} if out is None else out
    if isinstance(v, dict):
        for k in v:
            leaves(v[k], f"{path}.{k}", out)
    elif isinstance(v, list):
        for i, x in enumerate(v):
            leaves(x, f"{path}[{i}]", out)
    else:
        out[path] = v
    return out


def _num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def _key(v):
    return json.dumps(v, sort_keys=True)


def permutation_p(a, b, stat, n=4000, seed=1):
    """Dwustronny test permutacyjny (dokładny, gdy podziałów jest mało). Zwraca (p, najmniejsze możliwe p)."""
    import itertools, random
    pool, k = list(a) + list(b), len(a)
    obs = stat(a, b)
    total = math.comb(len(pool), k)
    eps = 1e-9 * (1 + abs(obs))
    floor = (2 if len(a) == len(b) else 1) / total
    if total <= 20000:
        hit = 0
        for idx in itertools.combinations(range(len(pool)), k):
            s = set(idx)
            hit += stat([pool[i] for i in idx], [pool[i] for i in range(len(pool)) if i not in s]) >= obs - eps
        return hit / total, floor
    r = random.Random(seed)
    hit = 0
    for _ in range(n):
        r.shuffle(pool)
        hit += stat(pool[:k], pool[k:]) >= obs - eps
    return (hit + 1) / (n + 1), max(floor, 1 / (n + 1))


def d_mean(a, b):
    return abs(sum(a) / len(a) - sum(b) / len(b))


def d_ks(a, b):
    xs = sorted(set(a) | set(b))
    return max(abs(sum(v <= x for v in a) / len(a) - sum(v <= x for v in b) / len(b)) for x in xs)


def d_chi(a, b):
    out, n = 0.0, len(a) + len(b)
    for c in set(a) | set(b):
        ca, cb = a.count(c), b.count(c)
        for o, m in ((ca, len(a)), (cb, len(b))):
            e = (ca + cb) * m / n
            out += (o - e) ** 2 / e
    return out


def analyse(runs_a, runs_b, tol=0.01, alpha=0.05, ignore=()):
    la, lb = [leaves(r) for r in runs_a], [leaves(r) for r in runs_b]
    keys = sorted(set().union(*la, *lb)) if la and lb else []
    rows, tests = {}, []
    for k in keys:
        if any(i in k for i in ignore):
            continue
        a, b = [x.get(k) for x in la], [x.get(k) for x in lb]
        ca, cb = {_key(v) for v in a}, {_key(v) for v in b}
        numeric = all(_num(v) for v in a + b)
        # duże wartości: OpenMW wypisuje float z 6 cyframi znaczącymi – tolerancja nie mniejsza niż pół ostatniej cyfry
        lim = max(tol, 5e-6 * max(map(abs, a + b))) if numeric else tol
        if numeric and max(a + b) - min(a + b) <= lim or (len(ca) == 1 and ca == cb):
            rows[k] = {"wynik": "zgodne", "wartość": a[0]}
            continue
        const = (numeric and max(a) - min(a) <= lim and max(b) - min(b) <= lim) or (len(ca) == 1 and len(cb) == 1)
        if const:
            rows[k] = {"wynik": "różne", "openmw": a[0], "openmwgodot": b[0]}
            continue
        if numeric:
            p1, f = permutation_p(a, b, d_mean)
            p2, _ = permutation_p(a, b, d_ks)
            p, f = min(1.0, 2 * min(p1, p2)), min(1.0, 2 * f)       # dwa testy tego samego pola
            ma, mb = sum(a) / len(a), sum(b) / len(b)
            va = sum((x - ma) ** 2 for x in a) / max(1, len(a) - 1)
            vb = sum((x - mb) ** 2 for x in b) / max(1, len(b) - 1)
            row = {"średnie": [round(ma, 4), round(mb, 4)], "odchylenia": [round(va ** .5, 4), round(vb ** .5, 4)],
                   "zakresy": [[min(a), max(a)], [min(b), max(b)]],
                   "wykrywalna_różnica": round(2.8 * math.sqrt(va / len(a) + vb / len(b)), 4)}
        else:
            sa, sb = [_key(v) for v in a], [_key(v) for v in b]
            p, f = permutation_p(sa, sb, d_chi)
            row = {"częstości": [{c: s.count(c) for c in sorted(set(s))} for s in (sa, sb)]}
        row["p"] = round(p, 5)
        rows[k] = row
        tests.append((p, f, k))
    # Holm: kolejne progi alpha / (m − i)
    tests.sort()
    m, stop = len(tests), False
    for i, (p, f, k) in enumerate(tests):
        thr = alpha / (m - i)
        stop = stop or p > thr
        rows[k]["próg"] = round(thr, 6)
        rows[k]["wynik"] = "losowe-różne" if not stop else ("za-mało" if f > alpha / m else "losowe-ok")
    cnt = {}
    for r in rows.values():
        cnt[r["wynik"]] = cnt.get(r["wynik"], 0) + 1
    bad = [k for k, r in rows.items() if r["wynik"] in ("różne", "losowe-różne")]
    return {"przebiegi": [len(runs_a), len(runs_b)], "pola": len(rows), "liczba": cnt, "alpha": alpha,
            "różnice": {k: rows[k] for k in bad}, "losowe": {k: r for k, r in rows.items() if "p" in r and k not in bad},
            "zgodność": not bad and not cnt.get("za-mało")}


def repeatability(x, y, tol=0.01):
    """Pola różne w dwóch przebiegach tego samego silnika z tym samym ziarnem."""
    a, b = leaves(x), leaves(y)
    return sorted(k for k in set(a) | set(b)
                  if a.get(k) != b.get(k) and not (_num(a.get(k)) and _num(b.get(k)) and abs(a[k] - b[k]) <= tol))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--a", nargs="+", required=True, help="przebiegi OpenMW (JSON)")
    ap.add_argument("--b", nargs="+", required=True, help="przebiegi portu (JSON)")
    ap.add_argument("--same-a", nargs=2)
    ap.add_argument("--same-b", nargs=2)
    ap.add_argument("--tol", type=float, default=0.01)
    ap.add_argument("--alpha", type=float, default=0.05)
    ap.add_argument("--ignore", nargs="*", default=[])
    ap.add_argument("--out")
    o = ap.parse_args(argv)
    rd = lambda fs: [json.loads(Path(f).read_text(encoding="utf-8")) for f in fs]
    rep = analyse(rd(o.a), rd(o.b), o.tol, o.alpha, o.ignore)
    for n, p in (("openmw", o.same_a), ("openmwgodot", o.same_b)):
        if p:
            rep.setdefault("niepowtarzalne_przy_tym_samym_ziarnie", {})[n] = repeatability(*rd(p), o.tol)
    txt = json.dumps(rep, indent=1, ensure_ascii=False)
    if o.out:
        Path(o.out).write_text(txt, encoding="utf-8")
    print(txt[:6000])
    return 0 if rep["zgodność"] else 1


if __name__ == "__main__":
    sys.exit(main())
