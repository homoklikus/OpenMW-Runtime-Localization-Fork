#!/bin/bash
# Etap 11B: zależności GDExtension mw_lua (poza repozytorium, katalog third_party/ w .gitignore):
#  * OpenMW 0.51.0 (GPL-3.0, jak port) – tylko components/lua i jego zależności, extern/sol3, skrypty files/data/scripts;
#  * LuaJIT v2.1 (MIT) – budowany statycznie z -fPIC;
#  * OpenSceneGraph (OSGPL) – nagłówki osg/ i OpenThreads/ oraz Matrixf/Matrixd/Quat (typy openmw.util).
# Użycie: bash gdextension_lua/fetch_deps.sh   (wymaga git, make, kompilatora C)
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p third_party && cd third_party
OPENMW_TAG=openmw-0.51.0
LUAJIT_COMMIT=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
OSG_REF=master
if [ ! -d openmw ]; then
  git clone -q --depth 1 --branch "$OPENMW_TAG" --filter=blob:none --sparse https://github.com/OpenMW/openmw openmw
  (cd openmw && git sparse-checkout set components/lua components/misc components/esm components/esm3 components/esm4 \
     components/debug components/vfs components/files components/platform components/toutf8 components/bsa \
     components/l10n components/sceneutil extern/sol3 extern/sol_config files/data/scripts files/data/l10n)
fi
if [ ! -d luajit ]; then
  git clone -q https://github.com/LuaJIT/LuaJIT luajit
  (cd luajit && git checkout -q "$LUAJIT_COMMIT")
fi
[ -f luajit/src/libluajit.a ] || make -C luajit -j"$(nproc)" BUILDMODE=static CFLAGS="-fPIC -O2" XCFLAGS="-fPIC" >/dev/null
if [ ! -d osg ]; then
  git clone -q --depth 1 --branch "$OSG_REF" --filter=blob:none --sparse https://github.com/openscenegraph/OpenSceneGraph osg
  (cd osg && git sparse-checkout set include/osg include/OpenThreads src/osg)
fi
# Misc::Color: jedyna funkcja z sceneutil (colourFromRGB) zastąpiona wprost – bez biblioteki sceneutil/osg
mkdir -p patched
sed -e 's#<components/sceneutil/util.hpp>#<osg/Vec4f>#' \
    -e 's#Color(SceneUtil::colourFromRGB(value))#Color((value \& 0xFF) / 255.f, ((value >> 8) \& 0xFF) / 255.f, ((value >> 16) \& 0xFF) / 255.f, 1.f)#' \
    -e 's#"color.hpp"#<components/misc/color.hpp>#' \
    openmw/components/misc/color.cpp > patched/color.cpp
# biblioteki wewnętrzne Lua OpenMW (resources/lua_libs) i wbudowane skrypty (resources/vfs/scripts/omw)
mkdir -p ../../godot/lua/lua_libs
cp openmw/components/lua/util.lua ../../godot/lua/lua_libs/util.lua
echo "mw_lua: zależności gotowe w $(pwd)"
