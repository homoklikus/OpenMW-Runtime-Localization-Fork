#!/usr/bin/env python3
"""Raport losowych sytuacji (przypadki random_*): różnice portu wobec OpenMW w polach, które w co najmniej dwóch przebiegach
OpenMW (różne ziarna silnika) mają tę samą wartość. random_report.py omw_a.json omw_b.json … godot.json [--max N]"""
import collections
import json
import re
import sys

NUM = re.compile(r"-?\d+\.\d")


def leaves(v, p=""):
    if isinstance(v, dict):
        for k, x in v.items():
            yield from leaves(x, f"{p}.{k}" if p else k)
    else:
        yield p, v


def load(p):
    d = json.load(open(p, encoding="utf-8"))
    return {r["kind"]: dict(leaves(r["data"])) for r in d["records"]}, d["status"]


def near(a, b, tol):
    if isinstance(a, str) and isinstance(b, str) and a != b and "|" in a:      # opis obiektu: współrzędne z zaokrągleniem do 0,1
        x, y = NUM.split(a), NUM.split(b)
        return x == y and all(abs(float(i) - float(j)) < 0.11 for i, j in zip(NUM.findall(a), NUM.findall(b)))
    return a == b or (isinstance(a, (int, float)) and isinstance(b, (int, float)) and abs(a - b) <= max(tol, 3e-4 * abs(a)))


args = [a for a in sys.argv[1:] if not a.startswith("--")]
top = int(next((a.split("=")[1] for a in sys.argv if a.startswith("--max=")), 40))
tol = float(next((a.split("=")[1] for a in sys.argv if a.startswith("--tol=")), 0.02))
*omw, (g, sg) = (load(p) for p in args)
(a, sa), sb = omw[0], [s for _, s in omw[1:]]
out, noisy, same = [], 0, 0
for k in sorted(set(a) | set(g)):
    x, y, z = a.get(k), [o.get(k) for o, _ in omw[1:]], g.get(k)
    if x is None or z is None:
        out.append((k, "(cały wpis)", "jest" if x else "brak", "jest" if z else "brak"))
        continue
    if any(o is None for o in y):
        continue
    # świat w pauzie: OpenMW przelicza czary i statystyki dopiero przy otwartym ekwipunku albo po pauzie, port od razu
    halted = x.get("paused") is True and z.get("paused") is True
    for f in sorted(set(x) | set(z)):
        if halted and f.split(".")[0] not in ("eq", "used", "left", "said", "dead", "paused", "spell", "on"):
            continue
        u, w = x.get(f), z.get(f)
        if w is None and isinstance(u, float) and abs(u) <= 0.02:        # resztka po odejmowaniu liczb zmiennoprzecinkowych
            w = u
        if k.startswith("m") and isinstance(u, (int, float)):       # random_move: położenie i zdrowie – rozrzut OpenMW + jedna klatka ruchu
            v = [u] + [o.get(f) for o in y]
            spread = max(v) - min(v)
            if spread > 40:
                noisy += 1
            elif isinstance(w, (int, float)) and min(v) - spread - 20 <= w <= max(v) + spread + 20:
                same += 1
            else:
                out.append((k, f, v, w))
            continue
        if k.startswith("n"):                                       # random_ai: przebiegi losowe – zakres albo zbiór wartości OpenMW
            v = [u] + [o.get(f) for o in y]
            if isinstance(w, (int, float)) and all(isinstance(q, (int, float)) for q in v):
                m = max(max(v) - min(v), 0.15 * max(abs(q) for q in v), 30)
                ok = min(v) - m <= w <= max(v) + m
            else:
                ok = w in v
            if ok:
                same += 1
            elif len(set(map(str, v))) == len(v) and not isinstance(w, (int, float)):
                noisy += 1
            else:
                out.append((k, f, v, w))
            continue
        if any(not near(u, o.get(f), tol) for o in y):
            noisy += 1
        elif near(u, w, tol):
            same += 1
        else:
            out.append((k, f, u, w))
cnt = collections.Counter((k.split("_", 1)[-1].rstrip("0123456789"), f.split(".")[0]) for k, f, _, _ in out)
print(json.dumps({"status": [sa, sb, sg], "zgodne": same, "losowe_w_openmw": noisy, "rozne": len(out), "rodzaje": {f"{k}.{f}": n for (k, f), n in cnt.most_common(25)}}, ensure_ascii=False))
for k, f, u, w in out[:top]:
    print(f"{k} {f}: OpenMW={u} port={w}")
sys.exit(1 if out else 0)
