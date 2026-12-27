#!/usr/bin/env python3
"""Łatka generatora wiązań godot-cpp (wersja przypięta w build_mw_lua.sh): `Dictionary &operator=(Dictionary &&)` tworzy kopię
w miejscu starej wartości bez jej zwolnienia, więc każde przypisanie wyniku funkcji (`d = object->call(…)`) gubi poprzedni
słownik razem z zawartością. Pozostałe typy używają std::swap. Łatka dodaje brakujący destruktor.

    python3 tools/patch_godot_cpp.py KATALOG_GODOT_CPP      → 0: załatane (także wcześniej)
"""
import pathlib
import sys

p = pathlib.Path(sys.argv[1]) / "binding_generator.py"
s = p.read_text(encoding="utf-8")
MARK = "# mwgodot: destructor before move assignment"
if MARK in s:
    sys.exit(0)
head = '    result.append(f"{class_name} &{class_name}::operator=({class_name} &&p_other) {{")\n'
i = s.find(head)
copy = "        result.append(\n            f\"\\tinternal::_call_builtin_constructor(_method_bindings.constructor_{copy_constructor_index}, &opaque, &p_other);\""
j = s.find(copy, i)
if i < 0 or j < 0 or j - i > 400:
    sys.exit("binding_generator.py: nieznana postać operatora przeniesienia – sprawdź wersję godot-cpp")
s = s[:j] + f"        {MARK}\n" + '        result.append("\\tif (this != &p_other)\\n\\t\\t_method_bindings.destructor(&opaque);\\n\\telse\\n\\t\\treturn *this;")\n' + s[j:]
p.write_text(s, encoding="utf-8")
print("godot-cpp: operator przeniesienia Dictionary załatany")
