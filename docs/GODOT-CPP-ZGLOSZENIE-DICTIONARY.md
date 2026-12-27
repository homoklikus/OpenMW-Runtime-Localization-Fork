# Szkic zgłoszenia: wyciek w przypisaniu przenoszącym Dictionary (godot-cpp 4.8)

Nie wysłane – decyzja użytkownika.

**Title:** `Dictionary::operator=(Dictionary &&)` leaks the previous value

**Cause:** the generated move assignment swaps nothing and does not destroy the old value: it copies the opaque pointer over
it. The reference held by the destination is never released, so every `dict = other_function();` leaks one dictionary.

**Minimal case:** `Dictionary d = a(); d = b();` – the dictionary returned by `a()` stays alive (visible as leaked
`RefCounted` values stored in it at exit).

**Possible fix:** call the destructor on the destination before taking the pointer, as the copy assignment does.

**Obejście w porcie:** `tools/patch_godot_cpp.py`, uruchamiany przez `tools/build_mw_lua.sh`.
