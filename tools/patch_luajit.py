"""patch_luajit.py PLIK – LuaJIT lj_record.c: CHECKHOOK sprawdza flagę lj_mwgodot_stop zamiast hooks (opis w build_mw_lua.sh)."""
import sys

p = sys.argv[1]
s = open(p).read()
if "lj_mwgodot_stop" not in s:
    old = """lj_ir_kptr(J, &J2G(J)->hookmask), IRXLOAD_VOLATILE);
    tr = emitir(IRTI(IR_BAND), tr, lj_ir_kint(J, (LUA_MASKLINE|LUA_MASKCOUNT)));
"""
    if s.count(old) != 1:
        sys.exit("patch_luajit: nieznana postać lj_record.c")
    s = s.replace(old, "lj_ir_kptr(J, (void *)&lj_mwgodot_stop), IRXLOAD_VOLATILE);\n")
    # jedna instrukcja IR mniej (bez BAND) – próg wykrywania pętli ITERN
    if s.count("    ref += 3;\n") != 1:
        sys.exit("patch_luajit: nieznana postać lj_record.c (ref)")
    s = s.replace("    ref += 3;\n", "    ref += 2;\n")
    mark = "/* Some local macros to save typing. Undef'd at the end. */"
    if s.count(mark) != 1:
        sys.exit("patch_luajit: brak miejsca na deklarację")
    s = s.replace(mark, "volatile unsigned char lj_mwgodot_stop = 0;  /* MWGodot: exit traces to the interpreter. */\n\n" + mark)
    open(p, "w").write(s)
