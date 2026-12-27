#!/bin/bash
# Etap 11B: pobranie przypiętych zależności, kompilacja i instalacja GDExtension: mw_lua (rdzeń Lua OpenMW 0.52), mw_native i mw_platform.
#
#   bash tools/build_mw_lua.sh [--godot ŚCIEŻKA_DO_GODOTA] [--jobs N] [--release] [--fetch-only]
#
# --fetch-only: tylko krok 1 (pobranie i sprawdzenie źródeł, łatki) – np. w środowisku z siecią, gdy kompilacja
# odbywa się potem w innym (bez sieci) na tym samym katalogu.
#
# Kroki (każdy pomijany, gdy wynik już jest i pasuje do przypiętej wersji):
#  1. gdextension_lua/third_party/: OpenMW (tag openmw-0.52.0, tylko potrzebne katalogi), LuaJIT, OpenSceneGraph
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
FETCH_ONLY=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --godot) GODOT="$2"; shift 2;;
    --jobs) JOBS="$2"; shift 2;;
    --release) TARGET=template_release; shift;;
    --fetch-only) FETCH_ONLY=1; shift;;
    *) echo "nieznana opcja $1"; exit 2;;
  esac
done

# przypięte wersje (zmiana = świadoma aktualizacja; raport etapu 11 § 15)
OPENMW_TAG=openmw-0.52.0
OPENMW_COMMIT=6624b6b9355a58d3f6f79a629c9694d904dc1b3c
LUAJIT_COMMIT=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
OSG_COMMIT=8cead3e3340e521726127e1c7aa802c1a37b6214
GODOT_CPP_COMMIT=27d9dd23c83871e0619fca5dc2cddfbfd69e926a
# etap 11B: l10n (core.l10n) i openmw.markup – te same wersje co zależności OpenMW 0.51 (extern/CMakeLists.txt:
# ICU 70.1 budowane statycznie z filtrem danych extern/icufilters.json, yaml-cpp), stałe klawiszy SDL2
ICU_TAG=release-70-1
ICU_COMMIT=a56dde820dc35665a66f2e9ee8ba58e75049b668
YAML_CPP_COMMIT=c2680200486572baf8221ba052ef50b58ecd816e
SDL2_TAG=release-2.30.10
SDL2_COMMIT=9c821dc21ccbd69b2bda421fdb35cb4ae2da8f5e
SCONS_VERSION=4.8.1          # instalowany w third_party/venv (pip) – ta sama wersja niezależnie od systemu

TP="$ROOT/gdextension_lua/third_party"
mkdir -p "$TP"
log() { echo "== mw_lua: $*"; }

# narzędzia: git, make, kompilator C/C++, python3 (z venv); scons – przypięta wersja w lokalnym venv
for t in git make cc c++ python3; do
  command -v "$t" >/dev/null || { echo "BŁĄD: brak narzędzia $t (Debian: apt install build-essential git python3-venv)"; exit 1; }
done
# scons to czysty Python: venv utworzony innym interpreterem (np. w drugim środowisku na tym samym katalogu)
# działa przez python3 -m SCons z jego site-packages
SCONS=("$TP/venv/bin/scons")
scons_ok() { [[ "$("${SCONS[@]}" --version 2>/dev/null | grep -o "v$SCONS_VERSION")" == "v$SCONS_VERSION" ]]; }
if ! scons_ok; then
  SP="$(ls -d "$TP"/venv/lib/python3*/site-packages 2>/dev/null | head -1 || true)"
  [[ -n "$SP" ]] && SCONS=(env PYTHONPATH="$SP" python3 -m SCons)
fi
if [[ $FETCH_ONLY -eq 0 ]] && ! scons_ok; then
  log "instalacja scons $SCONS_VERSION w $TP/venv"
  rm -rf "$TP/venv"
  python3 -m venv "$TP/venv" && "$TP/venv/bin/pip" install -q "scons==$SCONS_VERSION" \
    || { echo "BŁĄD: nie udało się zainstalować scons (python3-venv, dostęp do PyPI)"; exit 1; }
  SCONS=("$TP/venv/bin/scons")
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
# wzorce bez trybu „cone” – jeden plik (extern/icufilters.json) zamiast całego extern; starszy git w trybie cone
# odrzuca ścieżki plików („is not a directory”)
OMW_PATHS=(components/lua components/misc components/esm components/esm3 components/esm4 components/debug
  components/vfs components/files components/platform components/toutf8 components/bsa components/l10n
  components/sceneutil components/loadinglistener components/lua_ui extern/sol3 extern/sol_config files/data files/data-mw files/lua_api
  apps/openmw/mwlua apps/openmw/mwinput apps/opencs/model/world)
OMW_PATTERNS=("/*" "!/*/")
for d in "${OMW_PATHS[@]}"; do OMW_PATTERNS+=("/$d/"); done
OMW_PATTERNS+=("/extern/icufilters.json")
# bez zmiany, gdy wzorce już są ustawione (np. pobranie w innym środowisku: --fetch-only)
if [[ "$(git -C "$TP/openmw" sparse-checkout list 2>/dev/null)" != "$(printf '%s\n' "${OMW_PATTERNS[@]}")" ]]; then
  git -C "$TP/openmw" config --worktree core.sparseCheckoutCone false      # zamiast --no-cone (git < 2.35 go nie zna)
  git -C "$TP/openmw" sparse-checkout set "${OMW_PATTERNS[@]}"
fi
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
python3 "$ROOT/tools/patch_godot_cpp.py" "$TP/godot-cpp"

if [[ ! -d "$TP/icu/.git" ]]; then
  log "pobieranie ICU $ICU_TAG (icu4c)"
  git clone -q --depth 1 --branch "$ICU_TAG" --filter=blob:none --sparse https://github.com/unicode-org/icu "$TP/icu"
  git -C "$TP/icu" sparse-checkout set icu4c/source
fi
check_commit "$TP/icu" "$ICU_COMMIT"
if [[ ! -d "$TP/yaml-cpp/.git" ]]; then
  log "pobieranie yaml-cpp"
  git clone -q https://github.com/jbeder/yaml-cpp "$TP/yaml-cpp"
fi
git -C "$TP/yaml-cpp" checkout -q "$YAML_CPP_COMMIT"
check_commit "$TP/yaml-cpp" "$YAML_CPP_COMMIT"
if [[ ! -d "$TP/sdl2/.git" ]]; then
  log "pobieranie nagłówków SDL2 $SDL2_TAG (tylko stałe klawiszy i nazwy klawiszy)"
  git clone -q --depth 1 --branch "$SDL2_TAG" --filter=blob:none --sparse https://github.com/libsdl-org/SDL "$TP/sdl2"
  git -C "$TP/sdl2" config --worktree core.sparseCheckoutCone false
  git -C "$TP/sdl2" sparse-checkout set /include/ /src/events/SDL_keyboard.c
fi
check_commit "$TP/sdl2" "$SDL2_COMMIT"

# Misc::Color bez sceneutil (jedyna użyta funkcja: colourFromRGB)
mkdir -p "$TP/patched"
sed -e 's#<components/sceneutil/util.hpp>#<osg/Vec4f>#' \
    -e 's#Color(SceneUtil::colourFromRGB(value))#Color((value \& 0xFF) / 255.f, ((value >> 8) \& 0xFF) / 255.f, ((value >> 16) \& 0xFF) / 255.f, 1.f)#' \
    -e 's#"color.hpp"#<components/misc/color.hpp>#' \
    "$TP/openmw/components/misc/color.cpp" > "$TP/patched/color.cpp.new"
cmp -s "$TP/patched/color.cpp.new" "$TP/patched/color.cpp" 2>/dev/null && rm "$TP/patched/color.cpp.new" \
  || mv "$TP/patched/color.cpp.new" "$TP/patched/color.cpp"

# openmw.vfs: oryginalne apps/openmw/mwlua/vfsbindings.cpp; VFS przekazywany jawnie zamiast MWBase::Environment,
# [Lua] lua debug = false (wartość domyślna OpenMW – ostrzeżenie o czytaniu dużych plików jest wyłączone)
sed -e '/#include <components\/resource\/resourcesystem.hpp>/d' -e '/#include <components\/settings\/values.hpp>/d' \
    -e '/#include "..\/mwbase\/environment.hpp"/d' -e '/#include "vfsbindings.hpp"/d' -e 's#"context.hpp"#"port_packages.h"\n\#include <components/debug/debuglog.hpp>#' \
    -e 's#Settings::lua().mLuaDebug#false#' \
    -e 's#sol::table initVFSPackage(const Context& context)#sol::table initVFSPackage(sol::state_view luaState, const VFS::Manager* vfs)#' \
    -e 's#context.mLua->unsafeState()#luaState#' -e 's#context.sol()#luaState#' \
    -e '/auto vfs = MWBase::Environment::get().getResourceSystem()->getVFS();/d' \
    "$TP/openmw/apps/openmw/mwlua/vfsbindings.cpp" > "$TP/patched/vfsbindings.cpp.new"
cmp -s "$TP/patched/vfsbindings.cpp.new" "$TP/patched/vfsbindings.cpp" 2>/dev/null && rm "$TP/patched/vfsbindings.cpp.new" \
  || mv "$TP/patched/vfsbindings.cpp.new" "$TP/patched/vfsbindings.cpp"
# nazwy klawiszy (input.getKeyName) – tablica SDL_scancode_names z SDL_keyboard.c (SDL 2.30.10, zlib)
mkdir -p "$ROOT/gdextension_lua/gen"
awk '/static const char \*SDL_scancode_names\[SDL_NUM_SCANCODES\] = \{/{f=1} f{print} f&&/^};/{exit}' \
    "$TP/sdl2/src/events/SDL_keyboard.c" > "$ROOT/gdextension_lua/gen/sdl_scancode_names.inc"
[[ -s "$ROOT/gdextension_lua/gen/sdl_scancode_names.inc" ]] || { echo "BŁĄD: brak SDL_scancode_names"; exit 1; }
if [[ $FETCH_ONLY -eq 1 ]]; then
  log "źródła pobrane i sprawdzone (--fetch-only)"
  exit 0
fi

# 2. LuaJIT
# LUAJIT_ENABLE_CHECKHOOK: kod skompilowany przez JIT sprawdza haki, więc limit instrukcji na wywołanie
# ([Lua] instruction limit per call – hak licznika LuaState) przerywa też pętle skompilowane (bez tego
# zawieszony skrypt, np. „while true do end”, zatrzymuje grę na zawsze – tak zachowuje się OpenMW 0.51)
# lj_strfmt_num.c sprzed zmian z 2025-12 i 2026-11: wydanie OpenMW 0.51 ma LuaJIT ze stycznia 2025, który przy
# string.format("%.Nf") zaokrągla połówki od zera (0.25 → „0.3”); nowsze jak printf w C (0.25 → „0.2”) – napisy modów
# różniłyby się od OpenMW
LJ_STRFMT_COMMIT="8358eb0c"
git -C "$TP/luajit" checkout -q "$LJ_STRFMT_COMMIT" -- src/lj_strfmt_num.c
# Profiler Lua OpenMW ma hak licznika włączony stale, a CHECKHOOK jest przewidziany na haki zwykle wyłączone („only useful
# if hooks are *not* set most of the time”, lj_record.c): każdy skompilowany ślad od razu wracał do interpretera i był
# kompilowany od nowa. Sprawdzana jest więc osobna flaga lj_mwgodot_stop, ustawiana przez strażnika (HangGuard w mw_lua).
LJ_FLAGS="-fPIC -DLUAJIT_ENABLE_CHECKHOOK"
LJ_STAMP="$LJ_FLAGS strfmt:$LJ_STRFMT_COMMIT stop-flag:1"
python3 "$ROOT/tools/patch_openmw_lua.py" "$TP/openmw"
python3 "$ROOT/tools/patch_luajit.py" "$TP/luajit/src/lj_record.c"
if [[ ! -f "$TP/luajit/src/libluajit.a" || "$(cat "$TP/luajit/src/.mwgodot_flags" 2>/dev/null)" != "$LJ_STAMP" ]]; then
  log "budowanie LuaJIT ($LJ_FLAGS)"
  make -C "$TP/luajit" clean >/dev/null
  make -C "$TP/luajit" -j"$JOBS" BUILDMODE=static CFLAGS="-fPIC -O2" XCFLAGS="$LJ_FLAGS" >/dev/null
  echo "$LJ_STAMP" > "$TP/luajit/src/.mwgodot_flags"
fi

# ICU statycznie (-fPIC), dane z filtrem OpenMW (tylko potrzebne lokalizacje i usługi) – jak extern/CMakeLists.txt
ICU_STAMP="$ICU_COMMIT $(sha256sum "$TP/openmw/extern/icufilters.json" | cut -c1-16)"
if [[ ! -f "$TP/icu/build/lib/libicuuc.a" || "$(cat "$TP/icu/build/.mwgodot_stamp" 2>/dev/null)" != "$ICU_STAMP" ]]; then
  log "budowanie ICU 70.1 (statycznie, filtr danych OpenMW)"
  rm -rf "$TP/icu/build" && mkdir -p "$TP/icu/build"
  (cd "$TP/icu/build" && ICU_DATA_FILTER_FILE="$TP/openmw/extern/icufilters.json" CC=cc CXX=c++ \
     CFLAGS="-fPIC -O2" CXXFLAGS="-fPIC -O2 -std=c++17" ../icu4c/source/configure --enable-static --disable-shared \
     --disable-tests --disable-samples --disable-icuio --disable-extras --prefix="$TP/icu/build/install" >/dev/null \
   && make -j"$JOBS" >/dev/null)
  echo "$ICU_STAMP" > "$TP/icu/build/.mwgodot_stamp"
fi

# 3. godot-cpp + mw_lua (scons buduje godot-cpp przy pierwszym przebiegu)
log "budowanie mw_lua ($TARGET)"
(cd "$ROOT/gdextension_lua" && "${SCONS[@]}" -j"$JOBS" platform=linux target="$TARGET" GODOT_CPP="$TP/godot-cpp" \
  build_profile="$ROOT/gdextension/build_profile.json")

# 3a. mw_native – natywne moduły gry (nawigacja, ruch i AI aktorów – etap 12, animacje nif, wzorce wersji strumieniowania);
# gra bez tej biblioteki się nie uruchomi
log "budowanie mw_native ($TARGET)"
(cd "$ROOT/gdextension" && "${SCONS[@]}" -j"$JOBS" platform=linux target="$TARGET" GODOT_CPP="$TP/godot-cpp" \
  build_profile="$ROOT/gdextension/build_profile.json")

# 3b. mw_platform – obejścia błędów platformy/silnika (zawieszenie przy zamykaniu, Godot 4.8 Wayland), osobno od Lua
log "budowanie mw_platform ($TARGET)"
(cd "$ROOT/gdextension_platform" && "${SCONS[@]}" -j"$JOBS" platform=linux target="$TARGET" GODOT_CPP="$TP/godot-cpp" \
  build_profile="$ROOT/gdextension/build_profile.json")

# 4. zasoby Lua
log "instalacja zasobów Lua do godot/lua"
mkdir -p "$ROOT/godot/lua/lua_libs" "$ROOT/godot/lua/omw"
cp "$TP/openmw/components/lua/util.lua" "$ROOT/godot/lua/lua_libs/util.lua"
cp "$TP/openmw/components/lua_ui/content.lua" "$ROOT/godot/lua/lua_libs/content.lua"   # ui.content
# katalog danych „data” OpenMW: files/data i nakładka gry files/data-mw (jak instalacja OpenMW – builtin.omwscripts
# z files/data + skrypty specyficzne dla Morrowinda z builtin.omwscripts.in)
rm -rf "$ROOT/godot/lua/omw" && mkdir -p "$ROOT/godot/lua/omw"
for d in animations fonts l10n openmw_aux scripts shaders textures; do   # shaders: techniki .omwfx (post-processing, blok D)
  [[ -d "$TP/openmw/files/data/$d" ]] && cp -r "$TP/openmw/files/data/$d" "$ROOT/godot/lua/omw/$d"
done
cp -r "$TP/openmw/files/data-mw/." "$ROOT/godot/lua/omw/"
rm -f "$ROOT/godot/lua/omw/CMakeLists.txt" "$ROOT/godot/lua/omw/builtin.omwscripts.in"
python3 - "$TP/openmw/files/data/builtin.omwscripts" "$TP/openmw/files/data-mw/builtin.omwscripts.in" \
    "$ROOT/godot/lua/omw/builtin.omwscripts" <<'PYEOF'
import sys
base = open(sys.argv[1], encoding="utf-8").read()
tmpl = open(sys.argv[2], encoding="utf-8").read()
open(sys.argv[3], "w", encoding="utf-8").write(tmpl.replace("@BUILTIN_SCRIPTS@", base.rstrip("\n")))
PYEOF
echo "$OPENMW_TAG $OPENMW_COMMIT" > "$ROOT/godot/lua/VERSION"

# 5. rejestracja i test
if [[ -n "$GODOT" ]]; then
  log "rejestracja rozszerzenia (godot --headless --import)"
  "$GODOT" --headless --path "$ROOT/godot" --import >/dev/null 2>&1 || true
  grep -q "mw_lua.gdextension" "$ROOT/godot/.godot/extension_list.cfg" \
    || { echo "BŁĄD: Godot nie zarejestrował mw_lua.gdextension"; exit 1; }
  grep -q "mw_native.gdextension" "$ROOT/godot/.godot/extension_list.cfg" \
    || { echo "BŁĄD: Godot nie zarejestrował mw_native.gdextension"; exit 1; }
  grep -q "mw_platform.gdextension" "$ROOT/godot/.godot/extension_list.cfg" \
    || { echo "BŁĄD: Godot nie zarejestrował mw_platform.gdextension"; exit 1; }
  log "test"
  "$GODOT" --headless --path "$ROOT/godot" -s res://tests/test_lua_runtime.gd 2>&1 | grep -E "RESULT|FAIL"
  "$GODOT" --headless --path "$ROOT/godot" -s res://tests/test_platform.gd 2>&1 | grep -E "RESULT|FAIL"
  "$GODOT" --headless --path "$ROOT/godot" -s res://tests/test_native_nav.gd 2>&1 | grep -E "RESULT|FAIL"
fi
log "gotowe: $(for f in "$ROOT"/godot/bin/libmw_lua.* "$ROOT"/godot/bin/libmw_native.* "$ROOT"/godot/bin/libmw_platform.*; do basename "$f"; done)"
