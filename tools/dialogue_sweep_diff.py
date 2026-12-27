#!/usr/bin/env python3
"""Porównanie wyników tools/dialogue_sweep.gd (Lua włączone / wyłączone): kod 1 – różnice."""
import json
import sys

a, b = (json.load(open(p, encoding="utf-8")) for p in sys.argv[1:3])
diff, talks, steps, choices = [], 0, 0, 0
for place in sorted(set(a["places"]) | set(b["places"])):
    x, y = a["places"].get(place, {}), b["places"].get(place, {})
    for sid in sorted(set(x) | set(y)):
        u, v = x.get(sid), y.get(sid)
        if not (u or {}).get("greeting") and not (v or {}).get("greeting"):
            continue                        # bez rozmowy: stworzenia z list poziomowanych (losowe, inne w każdym przebiegu)
        talks += 1
        steps += len((u or {}).get("steps", []))
        choices += sum(s.startswith("=") for s in (u or {}).get("steps", []))
        if u != v:
            first = next((i for i, (s, t) in enumerate(zip((u or {}).get("steps", []), (v or {}).get("steps", []))) if s != t), None)
            diff.append({"place": place, "sid": sid, "base": (u or v)["base"], "missing": u is None or v is None, "first_step": first,
                         "keys": [k for k in (u or {}) if v and u.get(k) != v.get(k)]})
state = [k for k in ("journal", "quests", "known", "factions", "inventory", "script_errors") if a[k] != b[k]]
print(json.dumps({"talks": talks, "steps": steps, "choices": choices, "quests": len(a["quests"]), "topics": len(a["known"]), "lua": [a["lua"], b["lua"]],
                  "script_errors": len(a["script_errors"]), "state_diff": state, "diff": len(diff), "first": diff[:8]}, ensure_ascii=False, indent=1))
sys.exit(1 if diff or state else 0)
