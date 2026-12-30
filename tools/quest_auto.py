#!/usr/bin/env python3
"""Baza dla godot/tools/quest_solver.gd: co w grze przesuwa zadania i skąd wziąć to, czego żądają warunki.
quest_auto.py BAZA baza.json (BAZA – katalog danych portu z world/). Tylko identyfikatory, bez tekstów gry.
Same odpowiedzi i ich warunki sterownik czyta z danych gry; baza mówi tylko, które odpowiedzi mają skutki i kto może je dać."""
import collections
import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import quest_plan as qp  # noqa: E402  (czyta argumenty i zapisuje plan kroków, z którego są skrypty)

W, D, NPC, CREA = qp.W, qp.D, qp.NPC, qp.CREA
plan = json.load(open(sys.argv[2]))
PLACES, HOLDERS, LISTS = 14, 24, 6


def s_or_num(x):
    if x and x[0] in ("str", "id"):
        return str(x[1]).lower()
    return qp.num(x)


def effects(body, me, fac):
    """skutki wyniku rozmowy: dziennik, rzeczy dla gracza i od gracza, ranga, wydalenie, tematy, zmienne"""
    e = collections.defaultdict(list)

    def walk(st, sure):
        for s in st if isinstance(st, list) else []:
            if not isinstance(s, list) or not s:
                continue
            if s[0] == "if":
                for br in s[1]:
                    walk(br[1], False)
                if len(s) > 2 and s[2]:
                    walk(s[2], False)
            elif s[0] == "set" and isinstance(s[1], list):
                v = qp.num(s[2])
                name = s[1][-1] if isinstance(s[1][-1], str) else ""
                if v is None and isinstance(s[2], list) and s[2] and s[2][0] == "bin" and s[2][1] == "+":
                    v = "+"                       # licznik
                if v is not None:
                    e["v"].append([str(name).lower(), v])
            elif s[0] == "call" and isinstance(s[2], str):
                f, a, ref = s[2].lower(), s[3], str(s[1] or "").lower()
                if f in ("journal", "setjournalindex") and len(a) > 1 and qp.num(a[1]) is not None:
                    e["j" if sure else "jm"].append([a[0][1].lower(), qp.num(a[1])])
                elif f == "additem" and ref == "player" and a:
                    e["give"].append([s_or_num(a[0]), qp.num(a[1]) if len(a) > 1 and qp.num(a[1]) is not None else 1])
                elif f == "additem" and ref and a:
                    e["put"].append([ref, s_or_num(a[0])])      # rzecz pojawia się w pojemniku albo u kogoś
                elif f == "removeitem" and ref == "player" and a:
                    e["lose"].append([s_or_num(a[0]), qp.num(a[1]) if len(a) > 1 and qp.num(a[1]) is not None else 1])
                elif f in ("pcjoinfaction", "pcraiserank", "pcclearexpelled", "pcexpell"):
                    e[{"pcjoinfaction": "join", "pcraiserank": "raise", "pcclearexpelled": "clear", "pcexpell": "expel"}[f]].append(s_or_num(a[0]) if a else fac)
                elif f == "addtopic" and a:
                    e["topic"].append(s_or_num(a[0]))
                elif f in ("modpcfacrep", "modreputation") and a and (qp.num(a[0]) or 0) > 0:
                    e["rep" if f == "modpcfacrep" else "fame"].append([s_or_num(a[1]) if len(a) > 1 else fac, qp.num(a[0])])
                elif f == "startcombat":
                    e["fight"].append(ref or me)
                elif f in ("aifollow", "aifollowcell"):
                    e["follow"].append(ref or me)
                elif f in ("addspell", "removespell") and a:
                    e[f].append([ref or me, s_or_num(a[0])])
                elif f == "startscript" and a:
                    e["start"].append(s_or_num(a[0]))
                elif f in ("enable", "disable") and ref:
                    e[f].append(ref)
    walk(body or [], True)
    return dict(e)


def in_cells(ch, k):
    """łańcuch odpowiedzi związanych z komórką – tylko dla postaci, które w niej stoją; zwraca komórkę"""
    cs = {(x.get("cell") or "").lower() for x in ch} - {""}
    if cs and qp.refs.get(k) and not any(all(r[1].lower().startswith(c) for c in cs) for r in qp.refs[k]):
        return None
    return max(cs, key=len) if cs else ""


sets = []
for t, d in D.items():
    if d["type"] == "journal":
        continue
    for i in d["infos"]:
        me = (i.get("actor") or "").lower()
        e = effects(i.get("result_body"), me, (i.get("faction") or "").lower())
        if not any(k in e for k in ("j", "jm", "give", "join", "raise", "clear", "topic", "v", "follow", "enable", "start")):
            continue
        cand = [me] if me else sorted(k for k in NPC if qp.refs.get(k) and qp.fits(i, k))
        cell = (i.get("cell") or "").lower()
        opts = []
        for k in cand:
            if len(opts) >= 120 or not qp.fits(i, k):
                continue
            if cell and qp.refs.get(k) and not me and not any(r[1].lower().startswith(cell) for r in qp.refs[k]):
                continue
            for ch in qp.chains(t, i, k, 40):
                where_ = in_cells(ch, k)
                if where_ is None or sum(1 for o in opts if o[0] == k) >= (6 if me else 2):
                    continue
                opts.append([k, [[x["id"], qp.choice_of(x)] for x in ch], where_])
        if opts:
            sets.append({"t": t, "id": i["id"], "e": e, "o": opts, "cell": cell})

# --- miejsca i posiadacze rzeczy
REC = {}
for n in ("npc", "creature", "container", "activator", "door", "misc", "book", "weapon", "armor", "clothing", "potion", "ingredient", "apparatus", "probe",
          "lockpick", "repair", "light"):
    for k in qp.rec(n):
        REC.setdefault(k, n)
LEVI, LEVC = qp.rec("leveleditem"), qp.rec("leveledcreature")
CONT = qp.rec("container")


def ids_in(v):
    out = []
    for x in v if isinstance(v, list) else []:
        i = (x.get("item") or x.get("id") or x.get("creature") or "") if isinstance(x, dict) else next((y for y in x if isinstance(y, str)), "") if isinstance(x, list) else ""
        if i:
            out.append((i.lower(), int(x.get("count", 1)) if isinstance(x, dict) else 1))
    return out


def level(i, table, seen=()):
    if i not in table or i in seen:
        return [i]
    out = []
    for v in table[i].values():
        for k, _ in ids_in(v):
            out += level(k, table, seen + (i,))
    return out


# komórki, do których gracz może wejść (drzwi z zewnątrz, przeniesienia skryptów) – bez komórek testowych twórców gry
links, open_cells = collections.defaultdict(set), set()
for f in glob.glob(W + "cells/**/*.json", recursive=True):
    c = json.load(open(f, encoding="utf-8"))
    for r in c.get("refs", []):
        to = (r.get("extra") or {}).get("door_dest_cell")
        if to:
            (open_cells if c.get("grid") else links[c["key"]]).add("int:" + to.lower())
for body in [s["body"] for s in qp.S.values()] + [i.get("result_body") or [] for d in D.values() for i in d["infos"]]:
    for c in qp.calls(body, []):
        if c[2].lower() == "positioncell" and c[3] and c[3][-1][0] == "str":
            open_cells.add("int:" + c[3][-1][1].lower())
todo = list(open_cells)
while todo:
    for k in links.get(todo.pop(), ()):
        if k not in open_cells:
            open_cells.add(k)
            todo.append(k)
where = collections.defaultdict(list)
for f in sorted(glob.glob(W + "cells/**/*.json", recursive=True)):
    c = json.load(open(f, encoding="utf-8"))
    name = c.get("name") or c.get("region") or ""
    shut = not c.get("grid") and c["key"] not in open_cells
    for r in c.get("refs", []):
        b = r["base"].lower()
        x = r.get("extra") or {}
        if shut and REC.get(b) not in ("npc", "creature"):
            continue
        p = {"key": c["key"], "name": name, "pos": [round(v, 2) for v in r["godot"]["origin"]], "sid": r["sid"]}
        if x.get("owner") or x.get("faction_owner"):
            p["own"] = 1
        for y in set(level(b, LEVC)) if b in LEVC else [b]:
            if y not in REC:
                continue
            q = dict(p, lev=1) if b in LEVC else p
            if sum(1 for v in where[y] if ("lev" in v) == ("lev" in q)) < PLACES:
                where[y].append(q)
for v in where.values():                          # stałe miejsca przed losowanymi z list
    v.sort(key=lambda q: "lev" in q)
hold = collections.defaultdict(list)
for kind, table in (("container", CONT), ("creature", CREA), ("npc", NPC)):
    for k, v in table.items():
        if k not in where:
            continue
        for i, n in ids_in(v.get("inventory", v.get("items", []))):
            got = level(i, LEVI) if i in LEVI else [i]
            for y in set(got):
                if len(hold[y]) < HOLDERS or y == i and sum(1 for h in hold[y] if not h[3]) < HOLDERS:
                    hold[y].append([k, kind, n, int(i in LEVI)])
for v in hold.values():
    v.sort(key=lambda h: h[3])

# rzeczy i postacie, które tworzą skrypty: AddItem do pojemnika, PlaceAtPC po śmierci lub trafieniu właściciela
spawn = collections.defaultdict(list)
for n, sc in qp.S.items():
    for c in qp.calls(sc["body"], []):
        f, a, ref = c[2].lower(), c[3], str(c[1] or "").lower()
        if f == "additem" and ref != "player" and a and a[0][0] == "str":
            for k in [ref] if ref else [k for _, k in qp.owner.get(n, [])]:
                if k in where and len(hold[a[0][1].lower()]) < HOLDERS:
                    hold[a[0][1].lower()].append([k, REC[k], 1, 0])
        elif f in ("placeatpc", "placeatme") and a and a[0][0] == "str":
            for _, k in qp.owner.get(n, []):
                if k in where and k not in spawn[a[0][1].lower()]:
                    spawn[a[0][1].lower()].append(k)
for s in sets:
    for k, i in s["e"].get("put", []):
        if k in where and isinstance(i, str):
            hold[i].append([k, REC[k], 1, 0])

# --- zmienne, od których zależą rozmowy, ustawiane skryptami (rękawice, podłożony przedmiot, licznik…)
asked = {(c.get("name") or "").lower() for d in D.values() for i in d["infos"] for c in i.get("conditions", []) if c["func"] in ("global", "local", "notlocal")}
varset = []
GLOB = qp.rec("global")


def walk_var(body, conds, scr):
    conds = list(conds)
    for st in body if isinstance(body, list) else []:
        if not isinstance(st, list) or not st:
            continue
        if st[0] == "if":
            if len(st[1]) == 1 and st[1][0][1] and st[1][0][1][-1][0] == "return":
                walk_var(st[1][0][1], conds + [st[1][0][0]], scr)
                conds.append(["not", st[1][0][0]])
                continue
            neg = []
            for br in st[1]:
                walk_var(br[1], conds + neg + [br[0]], scr)
                neg = neg + [["not", br[0]]]
            if len(st) > 2 and st[2]:
                walk_var(st[2], conds + neg, scr)
        elif st[0] == "set" and isinstance(st[1], list) and qp.num(st[2]) is not None:
            name = str(st[1][-1]).lower()
            if name not in asked:
                continue
            ref = str(st[1][1]).lower() if st[1][0] == "ref" or len(st[1]) > 2 else ""
            own = [k for _, k in qp.owner.get(scr, []) if k in where or REC.get(k) not in (None, "npc", "creature", "container", "activator", "door")]
            if name in GLOB:
                names = ["g:" + name]
            else:
                names = ["l:%s:%s" % (k, name) for k in ([ref] if ref else own)]
            cs = []
            for c in conds:
                try:
                    cs.append(qp.atom(c))
                except (IndexError, TypeError, KeyError):
                    pass
            souls = [str(c["args"][0]).lower() for c in cs if c["name"] == "hassoulgem" and c["args"]]
            if any(x not in where for x in souls):
                continue                          # stworzenia o tej duszy nie ma w świecie
            for v in names:
                for k in own[:4] or [""]:
                    if not k and any(c["name"] == "hassoulgem" for c in cs) and any(x["var"] == v and x["kind"] == "soul" for x in varset):
                        continue                  # jedno stworzenie z listy dusz wystarczy
                    w = where.get(k) or []
                    varset.append({"script": scr, "var": v, "val": qp.num(st[2]), "conds": cs, "base": k, "kind": "soul" if not k and any(c["name"] == "hassoulgem" for c in cs) else ("item" if REC.get(k) not in ("npc", "creature", "container", "activator", "door") else "ref") if k else "global",
                                   "rec": REC.get(k, ""), "sid": w[0]["sid"] if w else "", "cell": {x: w[0][x] for x in ("key", "name", "pos")} if w else None})


for n, sc in qp.S.items():
    walk_var(sc["body"], [], n)


def set_conds(body, conds, name, val, out):
    """warunki, pod którymi skrypt ustawia swoją zmienną name na val (stan pytania o ofiarę w kapliczce)"""
    conds = list(conds)
    for st in body if isinstance(body, list) else []:
        if not isinstance(st, list) or not st:
            continue
        if st[0] == "if":
            if len(st[1]) == 1 and st[1][0][1] and st[1][0][1][-1][0] == "return":
                set_conds(st[1][0][1], conds + [st[1][0][0]], name, val, out)
                continue
            for br in st[1]:
                set_conds(br[1], conds + [br[0]], name, val, out)
            if len(st) > 2 and st[2]:
                set_conds(st[2], conds, name, val, out)
        elif st[0] == "set" and isinstance(st[1], list) and str(st[1][-1]).lower() == name and qp.num(st[2]) == val:
            cs = []
            for c in conds:
                try:
                    cs.append(qp.atom(c))
                except (IndexError, TypeError, KeyError):
                    pass
            out.append(cs)


nq = 0
for s in plan["scripts"]:
    if s["script"] not in qp.S or any(c["name"] == "getitemcount" and c.get("ref") == "player" for c in s["conds"]):
        continue
    for c in list(s["conds"]):
        if c["k"] == "var" and c["op"] == "==" and c["v"] >= 1:
            out = []
            set_conds(qp.S[s["script"]]["body"], [], c["name"], c["v"], out)
            it = [[x for x in o if x["name"] == "getitemcount" and x.get("ref") == "player" and x["op"] in (">", ">=")] for o in out]
            if it and all(it):
                s["conds"] = s["conds"] + it[0]
                nq += 1
                break
print("skrypty z ofiarą", nq)
for s in plan["scripts"]:
    tp = sorted({str(c[3][0][1]).lower() for c in qp.calls(qp.S.get(s["script"], {}).get("body", []), []) if c[2].lower() == "addtopic" and c[3]})
    if tp and len(tp) < 12:
        s["topics"] = tp
boot = sorted(qp.started & {str(v.get("script", k)).lower() if isinstance(v, dict) else str(v).lower() for k, v in qp.rec("startscript").items()} | {"main"})
sstart = collections.defaultdict(list)            # skrypt globalny → skrypty, które go uruchamiają
for n, sc in qp.S.items():
    for c in qp.calls(sc["body"], []):
        if c[2].lower() == "startscript" and c[3]:
            sstart[str(c[3][0][1]).lower()].append(n)
print("komórki dostępne", len(open_cells))
print("zmienne ze skryptów", len(varset))

# --- skąd gracz zna temat: odpowiedzi, które go wymieniają
want = {t for t, d in D.items() if d["type"] == "topic"}
pat = {t: re.compile(r"(?<!\w)" + re.escape(t)) for t in want}
src = collections.defaultdict(list)
has = {}


def answers(t, k):                                # temat staje się znany tylko wtedy, gdy rozmówca sam ma na niego odpowiedź
    if (t, k) not in has:
        has[(t, k)] = any(qp.fits(i, k) and (not i.get("cell") or any(r[1].lower().startswith(i["cell"].lower()) for r in qp.refs.get(k, []))) for i in D[t]["infos"])
    return has[(t, k)]


for t2, d in D.items():
    if d["type"] not in ("topic", "greeting"):
        continue
    for i in d["infos"]:
        text = (i.get("text") or "").lower()
        hit = [t for t in want if t != t2 and t in text and pat[t].search(text)]
        if not hit:
            continue
        me = (i.get("actor") or "").lower()
        cell = (i.get("cell") or "").lower()
        cand = ([me] if me in NPC or me in CREA else []) if me else []
        if not me:
            for k in NPC:
                if qp.refs.get(k) and qp.fits(i, k) and (not cell or any(r[1].lower().startswith(cell) for r in qp.refs[k])):
                    cand.append(k)
        per = collections.Counter()
        for k in cand:
            ok = [t for t in hit if per[t] < 3 and answers(t, k)]
            if not ok:
                continue
            for ch in [c for c in qp.chains(t2, i, k, 12) if in_cells(c, k) is not None][:1]:
                for t in ok:
                    per[t] += 1
                    if len(src[t]) < 60 or me:
                        src[t].append([t2, i["id"], k, [[x["id"], qp.choice_of(x)] for x in ch]])
own = {t: {(i.get("actor") or "").lower() for i in D[t]["infos"]} - {""} for t in want}
for t, v in src.items():                          # najpierw ci, o których temat jest napisany
    v.sort(key=lambda s: (s[2] not in own[t], len(D[s[0]]["infos"]) > 200, len(s[3])))
    del v[60:]

# --- co ujawnia ukryte postacie i rzeczy: Enable w skryptach (z warunkami dziennika) – rozmowy mają to w skutkach
enab = collections.defaultdict(list)


def walk_en(body, conds, scr):
    for st in body if isinstance(body, list) else []:
        if not isinstance(st, list) or not st:
            continue
        if st[0] == "if":
            neg = []
            for br in st[1]:
                walk_en(br[1], conds + neg + [br[0]], scr)
                neg = neg + [["not", br[0]]]
            if len(st) > 2 and st[2]:
                walk_en(st[2], conds + neg, scr)
        elif st[0] == "while":
            walk_en(st[2], conds + [st[1]], scr)
        elif st[0] == "call" and str(st[2]).lower() == "enable":
            who = [str(st[1]).lower()] if st[1] else [k for _, k in qp.owner.get(scr, [])]
            cs = []
            for c in conds:
                try:
                    a = qp.atom(c)
                except (IndexError, TypeError, KeyError):
                    continue
                if a["name"] in ("getjournalindex", "getdeadcount", "getitemcount") and a["args"]:
                    cs.append(a)
                elif a["k"] == "var" and a["name"] in ("stronghold", "colonystate", "pcvampire", "pcwerewolf"):
                    cs.append(a)
            for k in who:
                if cs and len(enab[k]) < 8:
                    enab[k].append(cs)


for n, sc in qp.S.items():
    walk_en(sc["body"], [], n)

quests = {}
for t, d in D.items():
    if d["type"] == "journal":
        fin = sorted({int(i["disposition"]) for i in d["infos"] if i.get("quest") == "finished"})
        quests[t] = {"fin": fin, "all": sorted({int(i["disposition"]) for i in d["infos"] if i.get("quest") != "name"})}
need = {x for v in hold.values() for h in v for x in [h[0]]}
# odmowy: wpis końcowy z jednej odpowiedzi do wyboru, gdy inna odpowiedź ciągnie zadanie dalej do późniejszego zakończenia
jset = collections.defaultdict(list)
JRE = re.compile(r'journal,?\s*"?([a-z0-9_\-]+)"?[ ,]+(\d+)')
for t, d in D.items():
    for i in d["infos"]:
        ch = [c.get("value") for c in i.get("conditions", []) if c["func"] == "choice"]
        for q, n in JRE.findall(re.sub(r";[^\n]*", "", str(i.get("result", "") or "").lower())):
            jset[q].append((int(n), t, (i.get("actor") or "").lower(), ch[0] if ch else None))
odm = {}
for q, l in jset.items():
    fin = {int(x) for x in quests[q]["fin"]} if q in quests else set()
    r = [n for n in fin if [x for x in l if x[0] == n] and all(
        x[3] is not None and any(y[1:3] == x[1:3] and y[3] not in (None, x[3]) and y[0] not in fin for y in l) for x in l if x[0] == n)]
    r = [n for n in r if any(m > n and m not in r for m in fin)]
    if r:
        odm[q] = r
# zakończenia będące porażką, których nie widać po odpowiedziach do wyboru (wykryty śledzący, zabity podopieczny, spóźniony raport)
for q, l in {"co_5": [200, 210], "co_6": [100, 200], "co_8": [100, 150], "co_9": [100, 110], "co_12": [200], "co_12a": [150],
             "bm_meadhall": [110, 120], "bm_ingmar": [35], "ms_lookout": [30], "ms_warlords": [200, 210]}.items():
    odm[q] = sorted(set(odm.get(q, []) + l))
print("odmowy", len(odm))
json.dump({"odm": odm, "sets": sets, "scripts": plan["scripts"], "where": where, "hold": hold, "src": src, "enab": enab, "boot": boot, "sstart": sstart, "spawn": spawn, "varset": varset, "quests": quests, "kind": {k: REC[k] for k in where}}, open(sys.argv[2], "w"))
print("odpowiedzi ze skutkami", len(sets), "skrypty", len(plan["scripts"]), "miejsca", len(where), "posiadacze", len(hold), "źródła tematów", len(src), "zadania", len(quests),
      "bez zakończenia", sum(not q["fin"] for q in quests.values()))
