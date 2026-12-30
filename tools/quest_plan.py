#!/usr/bin/env python3
"""Plan sprawdzenia zadań dla godot/tools/quest_steps.gd: każda odpowiedź w rozmowie zapisująca dziennik – rozmówca, komórka,
łańcuch pytań. quest_plan.py BAZA plan.json (BAZA – katalog danych portu z world/). Plan zawiera tylko identyfikatory."""
import collections
import glob
import json
import os
import sys

W = sys.argv[1] + "/world/"
REC = W + "records/"


def rec(n):
    return {k.lower(): v for k, v in json.load(open(REC + n + ".json", encoding="utf-8")).items()}


raw = json.load(open(REC + "dialogue.json", encoding="utf-8"))["dialogues"]
D = {k.lower(): v for k, v in (raw.items() if isinstance(raw, dict) else ((x["id"], x) for x in raw))}
NPC, CREA = rec("npc"), rec("creature")
refs = collections.defaultdict(list)            # baza → [(klucz komórki, nazwa, sid, pozycja)]
cellpos = {}
extname = {}                                     # (x, y) → nazwa komórki albo regionu
for f in glob.glob(W + "cells/**/*.json", recursive=True):
    c = json.load(open(f, encoding="utf-8"))
    name = c.get("name") or c.get("region") or ""
    if c.get("grid"):
        extname[tuple(c["grid"])] = name
    for r in c.get("refs", []):
        k = r["base"].lower()
        if k in NPC or k in CREA:
            refs[k].append((c["key"], name, r["sid"], r["godot"]["origin"]))
            cellpos.setdefault(name.lower(), (c["key"], name, r["godot"]["origin"]))
    if c.get("refs"):
        cellpos.setdefault(name.lower(), (c["key"], name, c["refs"][0]["godot"]["origin"]))


def calls(n, out):
    if isinstance(n, list):
        if len(n) >= 4 and n[0] == "call" and isinstance(n[2], str):
            out.append(n)
        for x in n:
            calls(x, out)
    return out


def num(e):
    if isinstance(e, list) and len(e) == 2 and e[0] in ("neg", "-") and isinstance(e[1], list):
        return -num(e[1])
    return int(e[1]) if isinstance(e, list) and e and e[0] == "num" else None


def neg_ok(info, k):
    """warunki „nie” – cechy rozmówcy"""
    n = NPC.get(k)
    for c in info.get("conditions", []):
        v = (c.get("name") or "").lower()
        f = c["func"]
        if f == "notid" and k == v:
            return False
        if n and ((f == "notfaction" and (n.get("faction") or "").lower() == v) or (f == "notclass" and (n.get("class") or "").lower() == v)
                  or (f == "notrace" and (n.get("race") or "").lower() == v)):
            return False
        if f in ("local",) and not (n or CREA.get(k) or {}).get("script"):
            return False
        if f in ("samefaction", "pcexpelled", "rankrequirement") and not (n or {}).get("faction"):
            return False
    return True


def fits(i, k):
    n = NPC.get(k)
    if i.get("actor"):
        return i["actor"].lower() == k and neg_ok(i, k)
    if not n:
        return False
    for f in ("race", "class"):
        if i.get(f) and i[f].lower() != (n.get(f) or "").lower():
            return False
    fac = (n.get("faction") or "").lower()
    if i.get("factionless"):
        if fac:
            return False
    elif i.get("faction"):
        if fac != i["faction"].lower() or n.get("rank", 0) < i.get("rank", -1):
            return False
    elif i.get("rank", -1) != -1 and (not fac or n.get("rank", 0) < i["rank"]):
        return False
    if i.get("pcrank", -1) != -1 and not i.get("pcfaction") and not fac:
        return False
    if i.get("gender", -1) == (0 if n.get("female") else 1):
        return False
    return neg_ok(i, k)


def choice_of(i):
    for c in i.get("conditions", []):
        if c["func"] == "choice":
            return int(c["value"])
    return None


def offers(i):
    out = set()
    for c in calls(i.get("result_body") or [], []):
        if c[2].lower() == "choice":
            out |= {num(x) for x in c[3] if num(x) is not None}
    return out


def chains(t, info, k, limit=30):
    """najkrótsze łańcuchy pytań kończące się na info, dla rozmówcy k"""
    infos, out = D[t]["infos"], []
    q = collections.deque([[info]])
    steps = 0
    while q and len(out) < limit and steps < 3000:
        ch = q.popleft()
        steps += 1
        n = choice_of(ch[0])
        if n is None:
            out.append(ch)
            continue
        if len(ch) > 8:
            continue
        at = next(j for j, x in enumerate(infos) if x["id"] == ch[0]["id"])
        ps = [(j < at, abs(j - at), p) for j, p in enumerate(infos)            # pytanie stoi zwykle tuż za swoimi odpowiedziami
              if n in offers(p) and fits(p, k) and all(p["id"] != x["id"] for x in ch)]
        for _, _, p in sorted(ps, key=lambda x: x[:2]):
            q.append([p] + ch)
    return out


groups, skipped = collections.OrderedDict(), []
total = 0
for t, d in D.items():
    if d["type"] == "journal":
        continue
    for i in d["infos"]:
        sets = [[c[3][0][1].lower(), num(c[3][1])] for c in (i.get("result_body") or [])
                if isinstance(c, list) and c and c[0] == "call" and c[2].lower() in ("journal", "setjournalindex") and len(c[3]) > 1 and num(c[3][1]) is not None]
        if not any(c[2].lower() in ("journal", "setjournalindex") for c in calls(i.get("result_body") or [], [])):
            continue
        total += 1
        cond = not sets                          # wpis tylko wewnątrz if – wykonanie bez sprawdzania indeksu
        last = {}
        for q, n in sets:
            last[q] = max(n, last.get(q, 0)) if "setjournalindex" not in str(i.get("result_functions")).lower() else n
        cand = [i["actor"].lower()] if i.get("actor") else sorted((k for k in NPC if refs.get(k) and fits(i, k)), key=lambda k: k)
        cell = (i.get("cell") or "").lower()
        opts = []
        for k in cand:
            if len(opts) >= 30 or not fits(i, k):
                continue
            rs = [r for r in refs.get(k, []) if not cell or r[1].lower().startswith(cell)]
            chs = chains(t, i, k, 30 if i.get("actor") else 3)
            for ch in chs:                       # bez miejsca w tej komórce – rozmówca przychodzi skryptem
                opts.append((k, rs[0] if rs else None, ch))
        opts.sort(key=lambda o: o[1] is None)
        if not opts:
            skipped.append({"t": t, "id": i["id"], "sets": sets, "why": "brak rozmówcy" if not any(fits(i, k) for k in cand) else "brak pytania z tą odpowiedzią",
                            "actor": i.get("actor", ""), "choice": choice_of(i)})
            continue
        r = opts[0][1]
        if r is None:
            loc = next((v for n, v in cellpos.items() if cell and n.startswith(cell)), None) or cellpos["balmora, caius cosades' house"]
            r = (loc[0], loc[1], "", loc[2])
        g = groups.setdefault((r[0], tuple(int(x / 40) for x in r[3]) if not r[0].startswith("int:") else 0),
                              {"key": r[0], "name": r[1], "pos": r[3], "steps": []})
        g["steps"].append({"t": t, "sets": [[q, n] for q, n in last.items()], "cond": cond,
                           "options": [{"base": k, "sid": rr[2] if rr else "", "chain": [x["id"] for x in ch], "choices": [choice_of(x) for x in ch]} for k, rr, ch in opts]})

# --- skrypty zapisujące dziennik: ścieżka warunków do każdego Journal
S = rec("script")
owner = {}                                       # skrypt → [(rodzaj, id)]
for n in ("npc", "creature", "activator", "door", "container", "misc", "book", "weapon", "armor", "clothing", "light", "potion", "ingredient",
          "apparatus", "probe", "lockpick", "repair"):
    if os.path.exists(REC + n + ".json"):
        for k, v in rec(n).items():
            if v.get("script"):
                owner.setdefault(v["script"].lower(), []).append((n, k))
want = {k for v in owner.values() for _, k in v}
where = collections.defaultdict(list)
bases = collections.defaultdict(set)
first = {}                                       # baza → pierwsze miejsce (komórka obiektu, którego dotyczy warunek)
for f in glob.glob(W + "cells/**/*.json", recursive=True):
    c = json.load(open(f, encoding="utf-8"))
    name = c.get("name") or c.get("region") or ""
    for r in c.get("refs", []):
        bases[c["key"]].add(r["base"].lower())
        first.setdefault(r["base"].lower(), {"key": c["key"], "name": name, "pos": r["godot"]["origin"]})
        if r["base"].lower() in want:
            where[r["base"].lower()].append({"key": c["key"], "name": name, "pos": r["godot"]["origin"], "sid": r["sid"]})
FLIP = {"==": "!=", "!=": "==", ">": "<=", "<=": ">", "<": ">=", ">=": "<"}


def atom(e):
    neg = False
    while e[0] == "not":
        neg, e = not neg, e[1]
    ref = ""
    if e[0] == "ref" and len(e) > 2:             # składnia „obiekt->funkcja == liczba”
        ref, e = str(e[1]).lower(), e[2]
    if e[0] != "bin" or e[1] not in FLIP:
        e = ["bin", "!=", e, ["num", 0.0]]
    op, a, v = e[1], e[2], e[3]
    op = FLIP[op] if neg else op
    if v[0] != "num":
        return {"k": "other", "ref": "", "name": "wyrażenie", "args": [], "op": op, "v": 0}
    if a[0] == "call":
        return {"k": "call", "ref": (a[1] or ref or "").lower() if isinstance(a[1] or ref, str) else ref, "name": a[2].lower(),
                "args": [x[1] for x in a[3] if x[0] in ("str", "num", "id")], "op": op, "v": v[1]}
    if a[0] == "id":
        return {"k": "var", "ref": "", "name": str(a[1]).lower(), "args": [], "op": op, "v": v[1]}
    return {"k": "other", "ref": "", "name": "wyrażenie", "args": [], "op": op, "v": 0}


scripts = []
# cel towarzyszenia: AiFollow/AiFollowCell/AiTravel z miejscem, uruchamiane w rozmowie z danym aktorem
goto = {}
for t, d in D.items():
    for i in d["infos"]:
        for c in calls(i.get("result_body") or [], []):
            who = (c[1] or i.get("actor") or "") if isinstance(c[1] or i.get("actor") or "", str) else ""
            f, a = c[2].lower(), c[3]
            n = [num(x) for x in a]
            if f == "aifollow" and len(a) >= 5 and None not in n[2:5] and any(n[2:5]):
                goto.setdefault(who.lower(), {"call": c[:1] + [None] + c[2:], "pos": n[2:5], "cell": ""})
            elif f == "aifollowcell" and len(a) >= 6 and None not in n[3:6]:
                goto.setdefault(who.lower(), {"call": c[:1] + [None] + c[2:], "pos": n[3:6], "cell": str(a[1][1]).lower()})


def walk(body, conds, scr):
    conds = list(conds)
    for st in body:
        if st[0] == "if":
            if len(st[1]) == 1 and st[1][0][1] and st[1][0][1][-1][0] == "return":      # wcześniejsze „if … return”
                walk(st[1][0][1], conds + [st[1][0][0]], scr)
                conds.append(["not", st[1][0][0]])
                continue
            neg = []
            for br in st[1]:
                walk(br[1], conds + neg + [br[0]], scr)
                neg = neg + [["not", br[0]]]
            if len(st) > 2 and st[2]:
                walk(st[2], conds + neg, scr)
        elif st[0] == "while":
            walk(st[2], conds + [st[1]], scr)
        elif st[0] == "call" and st[2].lower() in ("journal", "setjournalindex") and len(st[3]) > 1 and num(st[3][1]) is not None:
            cs = [atom(c) for c in conds]
            pc = next((str(c["args"][0]).lower() for c in cs if c["name"] == "getpccell" and c["args"] and ((c["op"] == "==") == (c["v"] == 1))), "")
            own = owner.get(scr, [])
            here = [(kind, k, r) for kind, k in own for r in where.get(k, [])]
            named = {str(c["args"][0]).lower() for c in cs if c["name"] == "getdistance" and c["args"]} | {c["ref"] for c in cs}
            named = {x for x in named if x not in ("", "player")}
            here.sort(key=lambda x: (-len(named & bases[x[2]["key"]]), not (pc and x[2]["name"].lower().startswith(pc))))
            s = {"script": scr, "q": st[3][0][1].lower(), "n": num(st[3][1]), "conds": cs}
            if here:
                kind, k, r = here[0]
                s.update(kind="ref", base=k, sid=r["sid"], cell={x: r[x] for x in ("key", "name", "pos")})
            else:
                loc = next((v for n, v in cellpos.items() if pc and n.startswith(pc)), None) or next(
                    ((first[x]["key"], first[x]["name"], first[x]["pos"]) for x in sorted(named) if x in first), None) or cellpos["balmora, caius cosades' house"]
                item = next((k for kind, k in own if kind not in ("npc", "creature", "activator", "door", "container")), None)
                actor = next((k for kind, k in own), "")
                s.update(kind="item" if item else "spawn" if own else "global", base=item or actor, sid="",
                         cell={"key": loc[0], "name": loc[1], "pos": loc[2]})
            # miejsce, do którego trzeba dojść (z towarzyszem): komórka z warunku albo obiekt, od którego liczona jest odległość
            far = next((first[x] for x in sorted(named) if x in first and x not in bases[s["cell"]["key"]]), None)
            no = [str(c["args"][0]).lower() for c in cs if c["name"] == "getpccell" and c["args"] and (c["op"] == "==") == (c["v"] == 0)]
            fit = sorted((n for n in cellpos if pc and n.startswith(pc) and not any(n.startswith(x) for x in no)), key=lambda n: (n != pc, len(n)))
            if pc and not s["cell"]["name"].lower() in fit:
                v = cellpos[fit[0]] if fit else None
                far = {"key": v[0], "name": v[1], "pos": v[2]} if v else far
            leave = [str(c["args"][0]).lower() for c in cs if c["name"] == "getpccell" and c["args"] and (c["op"] == "==") == (c["v"] == 0)]
            if not far and any(s["cell"]["name"].lower().startswith(x) for x in leave):
                far = {"key": "", "name": "Seyda Neen", "mw": [-11200, -71000, 300], "pos": None}      # wyjść z tej komórki
            if far:
                s["dest"] = far
            if pc:                               # wszystkie komórki o tej nazwie (pojedynek na dnie areny, nie na jej tarasie)
                s["cells"] = [{"key": v[0], "name": v[1], "pos": v[2]} for v in (cellpos[n] for n in fit)][:10]
            if scr == "sleepers":                # sny: miasto zależy od zmiennej dream
                city = {1: "balmora, caius cosades' house", 2: "ald-ruhn, ald skar inn", 3: "vivec, black shalk cornerclub"}
                v = cellpos[city[next((int(c["v"]) for c in cs if c["name"] == "dream" and c["op"] == "=="), 1)]]
                s["cell"] = {"key": v[0], "name": v[1], "pos": v[2]}
            if any(c["name"] == "getaipackagedone" and not c["ref"] for c in cs) and s["base"] in goto:
                g = goto[s["base"]]
                v = next((v for n, v in cellpos.items() if g["cell"] and n.startswith(g["cell"])), None)
                s["follow"], s["dest"] = g["call"], {"key": v[0] if v else "", "name": v[1] if v else extname.get((int(g["pos"][0] // 8192), int(g["pos"][1] // 8192)), ""), "mw": g["pos"], "pos": None}
            scripts.append(s)


started = {str(v.get("script", k)).lower() if isinstance(v, dict) else str(v).lower() for k, v in rec("startscript").items()}
for body in [s["body"] for s in S.values()] + [i.get("result_body") or [] for d in D.values() for i in d["infos"]]:
    started |= {str(c[3][0][1]).lower() for c in calls(body, []) if c[2].lower() == "startscript" and c[3]}
unused = []
for n, s in S.items():
    if n in owner or n in started:
        walk(s["body"], [], n)
    elif any(c[2].lower() in ("journal", "setjournalindex") for c in calls(s["body"], [])):
        unused.append(n)                         # nikt go nie uruchamia – pozostałość w danych gry
print("skrypty z dziennikiem, których nic nie uruchamia", len(unused))
print("wpisy dziennika w skryptach", len(scripts), collections.Counter(s["kind"] for s in scripts))
json.dump({"groups": list(groups.values()), "skipped": skipped, "scripts": scripts, "unused": unused}, open(sys.argv[2], "w"))
print("odpowiedzi z dziennikiem", total, "miejsc", len(groups), "kroków", sum(len(g["steps"]) for g in groups.values()), "pominięte", len(skipped),
      collections.Counter(s["why"] for s in skipped))
