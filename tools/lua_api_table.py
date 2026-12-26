#!/usr/bin/env python3
"""Etap 11B: tabela zgodności publicznego API Lua OpenMW 0.52 z portem.

Źródło listy symboli: dokumentacja API w OpenMW (`files/lua_api/openmw/*.lua` – adnotacje LDoc: @module,
@type, @function [parent=#X], @field [parent=#X], pola @field w blokach @type). Stan portu:
`tools/lua_api_status.json` – {"wzorzec": {"status": …, "test": …, "note": …}}; wzorzec to pełna nazwa symbolu
(`world.createObject`, `types.Actor.equipment`, `core.GameObject.recordId`) albo z „*” na końcu (`util.*`).
Pierwsze dopasowanie wg najdłuższego wzorca. Brak wpisu = „brak”.

    python3 tools/lua_api_table.py --api gdextension_lua/third_party/openmw/files/lua_api/openmw \
        --status tools/lua_api_status.json --out docs/LUA-API-ZGODNOSC.md [--check]

Statusy: oryginał (kod OpenMW bez zmian), zgodne (port, test regresji + porównanie z OpenMW przez MCP),
zaimplementowane (port, test regresji, bez porównania), częściowe (opis w uwagach), brak, nie dotyczy.
--check: kod wyjścia 1, jeśli status wskazuje test, którego plik nie istnieje.
"""
import argparse
import json
import re
import sys
from collections import OrderedDict
from pathlib import Path

STATUSES = ["oryginał", "zgodne", "zaimplementowane", "częściowe", "brak", "nie dotyczy"]
TAG = re.compile(r"^--\s*@(module|type|function|field|context)\s*(.*)$")
PARENT = re.compile(r"^\[parent=#([A-Za-z0-9_]+)\]\s*(.*)$")


def parse(path: Path) -> tuple[str, str, list[dict]]:
    """→ (moduł, kontekst, [{name, kind, owner, desc}])"""
    module, context, cur_type = path.stem, "", None
    out, desc = [], []
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line == "---":
            desc = []
            continue
        m = TAG.match(line)
        if not m:
            if line.startswith("--") and not line.startswith("-- @"):
                desc.append(line[2:].strip())
            continue
        tag, rest = m.groups()
        if tag == "module":
            cur_type = None                      # nazwa modułu = nazwa pliku (debug.lua ma „@module Debug”)
        elif tag == "context":
            context = rest.strip()
        elif tag == "type":
            cur_type = rest.split()[0] if rest.split() else None
            if cur_type:
                out.append({"name": cur_type, "kind": "typ", "owner": None, "desc": " ".join(desc)[:140]})
        elif tag in ("function", "field"):
            pm = PARENT.match(rest)
            if pm:
                owner, rest2 = pm.groups()
                parts = rest2.split()
                name = parts[0] if tag == "function" else (parts[-1] if parts else "")
            else:
                owner = cur_type
                parts = rest.split()
                if not parts:
                    continue
                name = parts[0] if tag == "function" else (parts[1] if len(parts) > 1 else parts[0])
            if not name:
                continue
            ftype = None
            if tag == "field" and pm:
                tp = rest2.split()[0] if rest2.split() else ""
                if re.fullmatch(r"#[A-Za-z0-9_]+", tp):
                    ftype = tp[1:]
            out.append({"name": name, "kind": "funkcja" if tag == "function" else "pole", "owner": owner,
                        "desc": " ".join(desc)[:140], "ftype": ftype})
            desc = []
    return module, context, out


def full_name(module: str, e: dict) -> str:
    if e["kind"] == "typ":
        return f"{module}.{e['name']}"
    # moduł opisany typem o tej samej nazwie (debug.lua: „@module Debug”, pola [parent=#Debug]) – to te same symbole
    if e["owner"] is None or e["owner"].lower() == module.lower():
        return f"{module}.{e['name']}"
    return f"{module}.{e['owner']}.{e['name']}"


def lookup(status: dict, name: str) -> dict:
    best, blen = None, -1
    for pat, v in status.items():
        if pat.startswith("_"):
            continue
        if pat.endswith("*"):
            if name.startswith(pat[:-1]) and len(pat) > blen:
                best, blen = v, len(pat)
        elif pat == name and len(pat) + 1000 > blen:
            best, blen = v, len(pat) + 1000
    return best or {"status": "brak"}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--api", required=True)
    ap.add_argument("--status", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    root = Path(__file__).resolve().parent.parent
    status = json.loads(Path(a.status).read_text(encoding="utf-8"), object_pairs_hook=OrderedDict)
    rows, summary, missing_tests = [], OrderedDict(), []
    for p in sorted(Path(a.api).glob("*.lua")):
        module, context, entries = parse(p)
        mod_name = "openmw." + module if not module.startswith("openmw") else module
        short = mod_name.split(".", 1)[1]
        cnt = summary.setdefault(mod_name, OrderedDict((s, 0) for s in STATUSES))
        cnt["_context"] = context
        # typ dostępny przez pole (`@field [parent=#X] #T nazwa`): symbole `moduł.T.f` to w czasie działania
        # `moduł.X.nazwa.f` – ten sam obiekt, status dziedziczony z tej ścieżki (np. types.EQUIPMENT_SLOT.Helmet ↔
        # types.Actor.EQUIPMENT_SLOT.Helmet)
        alias = {}
        for e in entries:
            if e.get("ftype") and e["ftype"] not in alias and e["ftype"] != e["owner"]:
                alias[e["ftype"]] = full_name(short, e)
        def aliased(fn: str, depth: int = 0):
            parts = fn.split(".")
            if depth > 3 or len(parts) < 2 or parts[1] not in alias:
                return None
            tgt = alias[parts[1]]
            if tgt == fn or tgt.startswith(fn + "."):
                return None
            return ".".join([tgt] + parts[2:])
        seen = set()
        for e in entries:
            fn = full_name(short, e)
            if fn in seen:
                continue
            seen.add(fn)
            st = lookup(status, fn)
            cur_fn, depth = fn, 0
            while st.get("status", "brak") == "brak" and depth < 3:
                nxt = aliased(cur_fn, depth)
                if nxt is None:
                    break
                st2 = lookup(status, nxt)
                if st2.get("status", "brak") != "brak":
                    st = dict(st2)
                    st["note"] = (f"= `{nxt}`; " + st2.get("note", "")).rstrip("; ")
                    break
                cur_fn, depth = nxt, depth + 1
            s = st.get("status", "brak")
            if s not in STATUSES:
                raise SystemExit(f"nieznany status {s} dla {fn}")
            cnt[s] += 1
            test = st.get("test", "")
            for t in [x.strip() for x in test.split(",") if x.strip()]:
                if not (root / t.split("::")[0]).exists():
                    missing_tests.append((fn, t))
            rows.append((mod_name, fn, e["kind"], s, test, st.get("note", ""), e["desc"]))
    total = OrderedDict((s, sum(c[s] for c in summary.values())) for s in STATUSES)
    lines = ["# Zgodność API Lua OpenMW 0.52 – OpenMWGodot", "",
             "Plik generowany: `python3 tools/lua_api_table.py` (lista symboli z dokumentacji API OpenMW 0.52 – "
             "`files/lua_api/openmw/*.lua`, stan z `tools/lua_api_status.json`). Nie edytować ręcznie.", "",
             "Statusy: **oryginał** – kod OpenMW bez zmian (components/lua); **zgodne** – implementacja portu z testem "
             "regresji i porównaniem z OpenMW przez MCP; **zaimplementowane** – test regresji, bez porównania; "
             "**częściowe** – ograniczenia w uwagach; **brak**; **nie dotyczy**.", "",
             "## Podsumowanie", "", "| Moduł | Kontekst | " + " | ".join(STATUSES) + " | razem |",
             "|---|---|" + "---|" * (len(STATUSES) + 1)]
    for m, c in summary.items():
        lines.append(f"| `{m}` | {(c['_context'] or '—').replace('|', ', ')} | " + " | ".join(str(c[s]) for s in STATUSES)
                     + f" | {sum(c[s] for s in STATUSES)} |")
    lines.append("| **razem** | | " + " | ".join(f"**{total[s]}**" for s in STATUSES)
                 + f" | **{sum(total.values())}** |")
    cur = None
    for mod_name, fn, kind, s, test, note, desc in rows:
        if mod_name != cur:
            cur = mod_name
            lines += ["", f"## `{mod_name}`", "", "| Symbol | Rodzaj | Status | Test | Uwagi |", "|---|---|---|---|---|"]
        lines.append(f"| `{fn}` | {kind} | {s} | {test.replace('|', '/')} | {note.replace('|', '/')} |")
    Path(a.out).write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(json.dumps({"symbols": sum(total.values()), **total}, ensure_ascii=False))
    if a.check and missing_tests:
        print("brak plików testów:", missing_tests[:10])
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
