#!/usr/bin/env python3
"""Etap 11B: jakie elementy API Lua OpenMW wykorzystuje mod i w jakim stanie są w porcie.

Analiza statyczna skryptów .lua moda (wskazanych przez jego .omwscripts – także MENU/PLAYER/…):
  * pakiety: require('openmw.<x>') przypisane do zmiennych lokalnych → użycia <zmienna>.<nazwa>[.<nazwa>],
  * interfejsy: require('openmw.interfaces') → I.<Interfejs>.<funkcja>,
  * handlery silnika: engineHandlers = { onX = … }.
Stan z tools/lua_api_status.json (jak tools/lua_api_table.py). Mod może zostać odblokowany tylko wtedy, gdy każdy
użyty element ma status „zgodne” albo „oryginał” (i są testy z modem) – brak atrap API.

  python3 tools/lua_mod_api_usage.py MOD_DIR [--json]
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from lua_api_table import lookup  # noqa: E402

REQ = re.compile(r"local\s+(\w+)\s*=\s*require\s*\(?\s*['\"](openmw\.\w+|openmw_aux\.\w+)['\"]\s*\)?((?:\.\w+)*)")
HANDLERS = {"global": {"onNewGame", "onPlayerAdded", "onObjectActive", "onActorActive", "onItemActive", "onActivate",
                       "onNewExterior"},
            "local": {"onActive", "onInactive", "onTeleported", "onActivated", "onConsume"},
            "any": {"onInit", "onUpdate", "onSave", "onLoad", "onInterfaceOverride"},
            "player": {"onFrame", "onKeyPress", "onKeyRelease", "onQuestUpdate", "onConsoleCommand", "onInputAction",
                       "onControllerButtonPress", "onControllerButtonRelease", "onMouseButtonPress",
                       "onMouseButtonRelease", "onMouseWheel", "onTouchPress", "onTouchRelease", "onTouchMove"},
            "menu": {"onStateChanged"}}
IMPLEMENTED_HANDLERS = {"onNewGame", "onPlayerAdded", "onObjectActive", "onActorActive", "onItemActive", "onActivate",
                        "onActive", "onInactive", "onTeleported", "onActivated", "onConsume", "onInit", "onUpdate",
                        "onSave", "onLoad", "onInterfaceOverride", "onFrame", "onQuestUpdate",
                        # 11B: InputProcessor (wejście Godota → zdarzenia SDL), skrypty MENU, konsola
                        "onKeyPress", "onKeyRelease", "onControllerButtonPress", "onControllerButtonRelease",
                        "onMouseButtonPress", "onMouseButtonRelease", "onMouseWheel", "onConsoleCommand",
                        "onStateChanged"}


def builtin_interfaces() -> set:
    """Interfejsy dostarczane przez włączone wbudowane skrypty OpenMW (godot/mwlua/builtin_scripts.json)."""
    p = ROOT / "godot" / "mwlua" / "builtin_scripts.json"
    names = set()
    try:
        cfg = json.loads(p.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return names
    omw = ROOT / "gdextension_lua" / "third_party" / "openmw" / "files"
    for rel in cfg.get("enabled", []):
        path = rel if isinstance(rel, str) else rel.get("script", "")
        for base in (omw / "data", omw / "data-mw"):
            f = base / path
            if f.is_file():
                m = re.search(r"interfaceName\s*=\s*['\"](\w+)['\"]", f.read_text(encoding="utf-8", errors="replace"))
                if m:
                    names.add(m.group(1))
    return names


def scripts_of(mod: Path) -> dict:
    out = {}
    for cfg in mod.rglob("*.omwscripts"):
        base = cfg.parent
        for line in cfg.read_text(encoding="utf-8", errors="replace").splitlines():
            line = line.split("#", 1)[0].strip()
            if ":" not in line:
                continue
            tags, path = line.split(":", 1)
            p = base / path.strip()
            if p.is_file():
                out[str(p.relative_to(mod))] = [t.strip() for t in tags.split(",")]
    for p in mod.rglob("*.lua"):           # biblioteki dołączane przez require z katalogu scripts/
        out.setdefault(str(p.relative_to(mod)), ["LIB"])
    return out


def strip_comments(text: str) -> str:
    """Bez komentarzy Lua (napisy zostają: „--” w cudzysłowie nie jest komentarzem)."""
    return re.sub(r"--\[(=*)\[.*?\]\1\]|--[^\n]*|(\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*')",
                  lambda m: m.group(2) or "", text, flags=re.S)


def analyze(mod: Path) -> dict:
    status = json.loads((ROOT / "tools" / "lua_api_status.json").read_text(encoding="utf-8"))
    used: dict[str, set] = {}
    handlers: set = set()
    interfaces: set = set()
    for rel, tags in scripts_of(mod).items():
        text = strip_comments((mod / rel).read_text(encoding="utf-8", errors="replace"))
        vars_ = {m.group(1): m.group(2).split(".", 1)[1] for m in REQ.finditer(text) if not m.group(3)}
        # „local T = require('openmw.interfaces').MWUI.templates”: zmienna to pole, nie cały pakiet
        for m in REQ.finditer(text):
            if m.group(3):
                path, module = m.group(3)[1:].split("."), m.group(2).split(".", 1)[1]
                if module == "interfaces":
                    interfaces.add(".".join(path[:2]))
                else:
                    used.setdefault(".".join([module] + path[:2 if path[0][:1].isupper() else 1]), set()).add(rel)
        for var, module in vars_.items():
            if module == "interfaces":
                for m in re.finditer(r"(?<![\w.])%s\.(\w+)(?:\.(\w+))?" % re.escape(var), text):
                    interfaces.add(m.group(1) + ("." + m.group(2) if m.group(2) else ""))
                continue
            # aliasy typów: „local Player = types.Player” → Player.stats = types.Player.stats (sama tabela typu
            # to tylko przestrzeń nazw – nie jest osobnym symbolem)
            aliases = {m.group(1): m.group(2) for m in
                       re.finditer(r"\blocal\s+(\w+)\s*=\s*%s\.([A-Z]\w*)\s*(?:\n|;|--)" % re.escape(var), text)}
            for m in re.finditer(r"(?<![\w.])%s\.(\w+)(?:\.(\w+))?" % re.escape(var), text):
                name = f"{module}.{m.group(1)}"
                if m.group(1) in aliases.values() and not m.group(2):
                    continue
                full = f"{name}.{m.group(2)}" if m.group(2) and m.group(1)[:1].isupper() else name
                used.setdefault(full, set()).add(rel)
            for alias, tname in aliases.items():
                for m in re.finditer(r"(?<![\w.])%s\.(\w+)" % re.escape(alias), text):
                    used.setdefault(f"{module}.{tname}.{m.group(1)}", set()).add(rel)
        for m in re.finditer(r"\b(on[A-Z]\w+)\s*=", text):
            if any(m.group(1) in s for s in HANDLERS.values()):
                handlers.add(m.group(1))
    rows = []
    for name in sorted(used):
        st = lookup(status, name)
        # dziedziczenie typów (types.Player → NPC → Actor; Creature → Actor) jak w typesbindings
        chain = {"types.Player.": ["types.NPC.", "types.Actor."], "types.NPC.": ["types.Actor."],
                 "types.Creature.": ["types.Actor."]}
        for pre, parents in chain.items():
            if st.get("status", "brak") == "brak" and name.startswith(pre):
                for par in parents:
                    st2 = lookup(status, par + name[len(pre):])
                    if st2.get("status", "brak") != "brak":
                        st = st2
                        break
        if st.get("status", "brak") == "brak" and name.startswith("self."):
            st = lookup(status, "core.GameObject." + name.split(".", 1)[1])   # SelfObject jest obiektem gry
        rows.append({"symbol": name, "status": st.get("status", "brak"), "files": sorted(used[name])})
    provided = builtin_interfaces()
    texts = "\n".join((mod / rel).read_text(encoding="utf-8", errors="replace") for rel in scripts_of(mod))
    # interfejs używany tylko warunkowo („if I.CSC then”) – opcjonalny (inny mod)
    optional = {i.split(".")[0] for i in interfaces
                if re.search(r"\bif\s+(not\s+)?I\.%s\b" % re.escape(i.split(".")[0]), texts)}
    missing_if = sorted({i.split(".")[0] for i in interfaces} - provided - optional)
    ready = all(r["status"] in ("zgodne", "oryginał") for r in rows) and not missing_if \
        and handlers <= IMPLEMENTED_HANDLERS
    return {"mod": mod.name, "symbols": rows, "interfaces": sorted(interfaces), "handlers": sorted(handlers),
            "handlers_missing": sorted(handlers - IMPLEMENTED_HANDLERS),
            "interfaces_missing": missing_if, "interfaces_optional": sorted(optional),
            "summary": {s: sum(1 for r in rows if r["status"] == s) for s in
                        ("oryginał", "zgodne", "zaimplementowane", "częściowe", "brak")},
            "api_ready": ready}


def main() -> int:
    mod = Path(sys.argv[1])
    rep = analyze(mod)
    if "--json" in sys.argv:
        print(json.dumps(rep, ensure_ascii=False, indent=1))
    else:
        print(f"{rep['mod']}: gotowy do odblokowania (API) = {rep['api_ready']}; {rep['summary']}")
        print("  interfejsy:", ", ".join(rep["interfaces"]) or "—")
        print("  handlery:", ", ".join(rep["handlers"]), "| brak:", ", ".join(rep["handlers_missing"]) or "—")
        print("  interfejsy bez dostawcy:", ", ".join(rep["interfaces_missing"]) or "—",
              "| opcjonalne:", ", ".join(rep["interfaces_optional"]) or "—")
        for r in rep["symbols"]:
            if r["status"] not in ("zgodne", "oryginał"):
                print(f"  {r['status']:16} {r['symbol']}")
    return 0 if rep["api_ready"] else 1


if __name__ == "__main__":
    sys.exit(main())
