#!/bin/bash
# Etap 11B: pobranie przypiętych zależności, kompilacja i instalacja GDExtension mw_lua (rdzeń Lua OpenMW 0.51).
#
#   bash tools/build_mw_lua.sh [--godot ŚCIEŻKA_DO_GODOTA] [--jobs N] [--release]
#
# Kroki (każdy pomijany, gdy wynik już jest i pasuje do przypiętej wersji):
#  1. gdextension_lua/third_party/: OpenMW (tag openmw-0.51.0, tylko potrzebne katalogi), LuaJIT, OpenSceneGraph
#     (nagłówki + Matrix/Quat), godot-cpp – każde na przypiętym commicie (sprawdzane po pobraniu);
#  2. LuaJIT statycznie z -fPIC; godot-cpp z profilem klas gdextension/build_profile.json;
#  3. scons gdextension_lua → godot/bin/libmw_lua.<platforma>.<cel>.x86_64.so;
#  4. instalacja zasobów Lua do godot/lua/ (biblioteki wewnętrzne OpenMW, wbudowane skrypty omw, l10n);
#  5. rejestracja rozszerzenia przez Godota (`--headless --import` aktualizuje .godot/extension_list.cfg – bez ręcznej
#     edycji) i test `tests/test_lua_runtime.gd`, jeśli podano --godot.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT=""
JOBS="$(nproc 2>/dev/null || echo 2)"
TARGET=template_debug
while [[ $# -gt 0 ]]; do
  case "$1" in
    --godot) GODOT="$2"; shift 2;;
    --jobs) JOBS="$2"; shift 2;;
    --release) TARGET=template_release; shift;;
    *) echo "nieznana opcja $1"; exit 2;;
  esac
done

# przypięte wersje (zmiana = świadoma aktualizacja; raport etapu 11 § 15)
OPENMW_TAG=openmw-0.51.0
OPENMW_COMMIT=f4bec41444214a7903bebd178389ca22ca13f646
LUAJIT_COMMIT=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
OSG_COMMIT=8cead3e3340e521726127e1c7aa802c1a37b6214
GODOT_CPP_COMMIT=27d9dd23c83871e0619fca5dc2cddfbfd69e926a
SCONS_VERSION=4.8.1          # instalowany w third_party/venv (pip) – ta sama wersja niezależnie od systemu

TP="$ROOT/gdextension_lua/third_party"
mkdir -p "$TP"
log() { echo "== mw_lua: $*"; }

# narzędzia: git, make, kompilator C/C++, python3 (z venv); scons – przypięta wersja w lokalnym venv
for t in git make cc c++ python3; do
  command -v "$t" >/dev/null || { echo "BŁĄD: brak narzędzia $t (Debian: apt install build-essential git python3-venv)"; exit 1; }
done
SCONS="$TP/venv/bin/scons"
if [[ "$("$SCONS" --version 2>/dev/null | grep -o "v$SCONS_VERSION")" != "v$SCONS_VERSION" ]]; then
  log "instalacja scons $SCONS_VERSION w $TP/venv"
  rm -rf "$TP/venv"
  python3 -m venv "$TP/venv" && "$TP/venv/bin/pip" install -q "scons==$SCONS_VERSION" \
    || { echo "BŁĄD: nie udało się zainstalować scons (python3-venv, dostęp do PyPI)"; exit 1; }
fi

check_commit() {  # katalog oczekiwany_commit
  local got
  got="$(git -C "$1" rev-parse HEAD)"
  if [[ "$got" != "$2" ]]; then
    echo "BŁĄD: $1 jest na $got, oczekiwano $2 (usuń katalog, aby pobrać ponownie)"; exit 1
  fi
}

# 1. źródła
if [[ ! -d "$TP/openmw/.git" ]]; then
  log "pobieranie OpenMW $OPENMW_TAG"
  git clone -q --depth 1 --branch "$OPENMW_TAG" --filter=blob:none --sparse https://github.com/OpenMW/openmw "$TP/openmw"
fi
git -C "$TP/openmw" sparse-checkout set components/lua components/misc components/esm components/esm3 components/esm4 \
  components/debug components/vfs components/files components/platform components/toutf8 components/bsa \
  components/l10n components/sceneutil extern/sol3 extern/sol_config files/data/scripts files/data/l10n \
  files/data/animations \
  files/lua_api apps/openmw/mwlua apps/opencs/model/world
check_commit "$TP/openmw" "$OPENMW_COMMIT"
if [[ ! -d "$TP/luajit/.git" ]]; then
  log "pobieranie LuaJIT"
  git clone -q https://github.com/LuaJIT/LuaJIT "$TP/luajit"
fi
git -C "$TP/luajit" checkout -q "$LUAJIT_COMMIT"
check_commit "$TP/luajit" "$LUAJIT_COMMIT"
if [[ ! -d "$TP/osg/.git" ]]; then
  log "pobieranie OpenSceneGraph (nagłówki, Matrix/Quat)"
  git clone -q --filter=blob:none --sparse https://github.com/openscenegraph/OpenSceneGraph "$TP/osg"
  git -C "$TP/osg" sparse-checkout set include/osg include/OpenThreads src/osg
fi
git -C "$TP/osg" checkout -q "$OSG_COMMIT"
check_commit "$TP/osg" "$OSG_COMMIT"
if [[ ! -d "$TP/godot-cpp/.git" ]]; then
  log "pobieranie godot-cpp"
  git clone -q https://github.com/godotengine/godot-cpp "$TP/godot-cpp"
fi
git -C "$TP/godot-cpp" checkout -q "$GODOT_CPP_COMMIT"
check_commit "$TP/godot-cpp" "$GODOT_CPP_COMMIT"

# Misc::Color bez sceneutil (jedyna użyta funkcja: colourFromRGB)
mkdir -p "$TP/patched"
sed -e 's#<components/sceneutil/util.hpp>#<osg/Vec4f>#' \
    -e 's#Color(SceneUtil::colourFromRGB(value))#Color((value \& 0xFF) / 255.f, ((value >> 8) \& 0xFF) / 255.f, ((value >> 16) \& 0xFF) / 255.f, 1.f)#' \
    -e 's#"color.hpp"#<components/misc/color.hpp>#' \
    "$TP/openmw/components/misc/color.cpp" > "$TP/patched/color.cpp.new"
cmp -s "$TP/patched/color.cpp.new" "$TP/patched/color.cpp" 2>/dev/null && rm "$TP/patched/color.cpp.new" \
  || mv "$TP/patched/color.cpp.new" "$TP/patched/color.cpp"

# 2. LuaJIT
# LUAJIT_ENABLE_CHECKHOOK: kod skompilowany przez JIT sprawdza haki, więc limit instrukcji na wywołanie
# ([Lua] instruction limit per call – hak licznika LuaState) przerywa też pętle skompilowane (bez tego
# zawieszony skrypt, np. „while true do end”, zatrzymuje grę na zawsze – tak zachowuje się OpenMW 0.51)
LJ_FLAGS="-fPIC -DLUAJIT_ENABLE_CHECKHOOK"
if [[ ! -f "$TP/luajit/src/libluajit.a" || "$(cat "$TP/luajit/src/.mwgodot_flags" 2>/dev/null)" != "$LJ_FLAGS" ]]; then
  log "budowanie LuaJIT ($LJ_FLAGS)"
  make -C "$TP/luajit" clean >/dev/null
  make -C "$TP/luajit" -j"$JOBS" BUILDMODE=static CFLAGS="-fPIC -O2" XCFLAGS="$LJ_FLAGS" >/dev/null
  echo "$LJ_FLAGS" > "$TP/luajit/src/.mwgodot_flags"
fi

# 3. godot-cpp + mw_lua (scons buduje godot-cpp przy pierwszym przebiegu)
log "budowanie mw_lua ($TARGET)"
(cd "$ROOT/gdextension_lua" && "$SCONS" -j"$JOBS" platform=linux target="$TARGET" GODOT_CPP="$TP/godot-cpp" \
  build_profile="$ROOT/gdextension/build_profile.json")

# 4. zasoby Lua
log "instalacja zasobów Lua do godot/lua"
mkdir -p "$ROOT/godot/lua/lua_libs" "$ROOT/godot/lua/omw"
cp "$TP/openmw/components/lua/util.lua" "$ROOT/godot/lua/lua_libs/util.lua"
rm -rf "$ROOT/godot/lua/omw/scripts" "$ROOT/godot/lua/omw/l10n" "$ROOT/godot/lua/omw/animations"
cp -r "$TP/openmw/files/data/animations" "$ROOT/godot/lua/omw/animations"   # domyślne reguły przejść animacji
cp -r "$TP/openmw/files/data/scripts" "$ROOT/godot/lua/omw/scripts"
mkdir -p "$ROOT/godot/lua/omw/l10n"
for d in "$TP/openmw/files/data/l10n"/*; do
  [[ -d "$d" ]] && cp -r "$d" "$ROOT/godot/lua/omw/l10n/"
done
cp "$TP/openmw/files/data/builtin.omwscripts" "$ROOT/godot/lua/omw/builtin.omwscripts" 2>/dev/null || true
echo "$OPENMW_TAG $OPENMW_COMMIT" > "$ROOT/godot/lua/VERSION"

# 5. rejestracja i test
if [[ -n "$GODOT" ]]; then
  log "rejestracja rozszerzenia (godot --headless --import)"
  "$GODOT" --headless --path "$ROOT/godot" --import >/dev/null 2>&1 || true
  grep -q "mw_lua.gdextension" "$ROOT/godot/.godot/extension_list.cfg" \
    || { echo "BŁĄD: Godot nie zarejestrował mw_lua.gdextension"; exit 1; }
  log "test"
  "$GODOT" --headless --path "$ROOT/godot" -s res://tests/test_lua_runtime.gd 2>&1 | grep -E "RESULT|FAIL"
fi
log "gotowe: $(for f in "$ROOT"/godot/bin/libmw_lua.*; do basename "$f"; done)"
