#!/usr/bin/env bash
# Pełny zestaw testów na danych syntetycznych (bez plików gry).
#   tools/run_tests.sh [--godot /ścieżka/godot] [--no-render] [--work /tmp/mwgodot-test] [--keep-going]
# --keep-going: niezaliczony test Godota nie przerywa przebiegu – lista niezaliczonych na końcu, kod wyjścia 1
# (audyt: pełny obraz jednego przebiegu; bez ponawiania). Czasy testów: $WORK/timings.tsv.
# Kroki: pytest → dane „Synthville” → konwersja → walidacja GLB (opcjonalnie, node) → testy Godota
#        (import GLB, import edytorowy, świat + CS 2.0, ponowny import z nowym pluginem, GDExtension) → zrzuty.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
WORK="/tmp/mwgodot-test"
RENDER=1
KEEP_GOING=0
FAILED=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --godot) GODOT="$2"; shift 2;;
    --work) WORK="$2"; shift 2;;
    --no-render) RENDER=0; shift;;
    --keep-going) KEEP_GOING=1; shift;;
    *) echo "nieznana opcja $1"; exit 2;;
  esac
done
PY="${PYTHON:-python3}"
# bez --godot i bez `godot` w PATH: najnowsza binarka Godot_v4* obok projektu (jak launcher – wersja bazowa 4.8)
if [[ "$GODOT" == godot ]] && ! command -v godot >/dev/null; then
  CAND="$(ls -1 "$ROOT"/Godot_v4*_linux.x86_64 2>/dev/null | sort -V | tail -1 || true)"
  [[ -n "$CAND" ]] && GODOT="$CAND"
fi
# ścieżka do Godota jako pełna – kroki testów wchodzą do podkatalogów (converter/, launcher/)
if [[ "$GODOT" == */* ]]; then
  [[ -x "$GODOT" ]] || { echo "Nie znaleziono Godota: $GODOT"; exit 2; }
  GODOT="$(cd "$(dirname "$GODOT")" && pwd)/$(basename "$GODOT")"
fi
DATA="$WORK/Data Files"
OUT="$WORK/out"
PROJ="$WORK/project"
rm -rf "$WORK"; mkdir -p "$WORK"
pass() { echo -e "\e[32m✔ $*\e[0m"; }
step() { echo -e "\n\e[1m== $* ==\e[0m"; }

step "1. Testy konwertera (pytest)"
if ! $PY -c "import pytest" 2>/dev/null; then
  echo "Brak pytest: sudo apt install python3-pytest"; exit 2
fi
(cd "$ROOT/converter" && $PY -m pytest -q)
pass "pytest"

step "1b. Launcher Qt (offscreen; z prawdziwym Godotem: gra + Construction Set)"
if $PY -c "from PySide6.QtWidgets import QApplication" 2>/dev/null; then
  (cd "$ROOT/launcher" && QT_QPA_PLATFORM=offscreen MWGODOT_REAL_GODOT="$(command -v "$GODOT" || echo "$GODOT")" $PY -m pytest -q tests)
  pass "launcher"
else
  echo "(pominięto – PySide6 niedostępne lub brak bibliotek Qt: sudo apt install python3-pyside6.qtwidgets)"
fi

step "2. Dane syntetyczne + konwersja"
(cd "$ROOT/converter" && $PY -m mwconv synth --out "$DATA" >/dev/null)
(cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
   --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --cell Synthville --out "$OUT" | tail -n 25)
pass "konwersja"

step "3. Walidacja GLB (Khronos glTF-Validator)"
if command -v node >/dev/null && node -e "require('gltf-validator')" 2>/dev/null; then
  node "$ROOT/tools/validate_gltf.js" $(find "$OUT/meshes" -name '*.glb') > "$WORK/validator.json"
  pass "walidator: $(grep -c '"errors": 0' "$WORK/validator.json") plików bez błędów"
else
  echo "(pominięto – zainstaluj: npm install gltf-validator i ustaw NODE_PATH)"
fi

step "4. Godot: import projektu"
"$GODOT" --headless --path "$ROOT/godot" --import >/dev/null 2>&1 || true
# fixture do testu importu edytorowego (własne syntetyczne GLB)
FIX="$ROOT/godot/tests/_fixture"
rm -rf "$FIX"; mkdir -p "$FIX/meshes/synth" "$FIX/textures"
cp "$OUT"/meshes/synth/*.glb "$FIX/meshes/synth/"; cp "$OUT"/textures/*.png "$FIX/textures/"
"$GODOT" --headless --path "$ROOT/godot" --import >/dev/null 2>&1 || true

run_gd() {  # $1 = skrypt, reszta = argumenty
  local s="$1"; shift
  local log="$WORK/$(basename "$s" .gd).log"
  local t0=$SECONDS rc=0
  "$GODOT" --headless --path "$ROOT/godot" -s "res://tests/$s" -- "$@" > "$log" 2>&1 || rc=$?
  printf '%s\t%s\t%d\n' "$s" "$rc" "$((SECONDS - t0))" >> "$WORK/timings.tsv"
  if [[ $rc -ne 0 ]]; then
    grep -E "FAIL|RESULT|ERROR" "$log" | head -40; echo "BŁĄD: $s (kod $rc)"
    [[ $KEEP_GOING -eq 1 ]] || exit 1
    FAILED+=("$s"); return 0
  fi
  grep RESULT "$log" | cut -c1-400
  pass "$s"
}
# test + brak wycieków przy zamykaniu (ObjectDB/RID): elementy UI Lua poza drzewem sceny i cykle odwołań
run_gd_noleak() {
  local s="$1"
  run_gd "$@"
  local log="$WORK/$(basename "$s" .gd).log"
  if grep -qE "ObjectDB instances were leaked|RIDs of type .* were leaked" "$log"; then
    grep -E "were leaked" "$log" | head -5; echo "BŁĄD: $s – wycieki przy zamykaniu"
    [[ $KEEP_GOING -eq 1 ]] || exit 1
    FAILED+=("$s (wycieki)")
  fi
}
# porównanie przypadku tools/lua_compare z OpenMW 0.52: $1 przypadek, $2 ekran Xvfb, $3 opis
lua_cmp() {
  if GODOT="$GODOT" $PY "$ROOT/tools/lua_compare.py" all --work "$WORK/lua_compare_$1" --case "$1" --omw "$OMW" --display "$2" \
       --openmw-src "$ROOT/gdextension_lua/third_party/openmw" > "$WORK/lua_compare_$1.log" 2>&1; then
    pass "lua_compare $1 (OpenMW 0.52 = OpenMWGodot: $3)"
  else
    tail -40 "$WORK/lua_compare_$1.log"; echo "BŁĄD: lua_compare $1"
    [[ $KEEP_GOING -eq 1 ]] || exit 1
    FAILED+=("lua_compare_$1"); fi
}
step "5. Godot: testy"
run_gd test_import.gd --data="$OUT"
run_gd test_editor_import.gd
run_gd test_first_fish.gd
run_gd test_step_sound.gd
run_gd test_ai_mechanics.gd
run_gd test_water_creatures.gd
run_gd test_swim_exit.gd
run_gd test_native_nav.gd
run_gd test_navmesh.gd
run_gd test_controllers.gd --data="$OUT"
run_gd test_nif_nodes.gd --data="$OUT"
run_gd test_particle_sim.gd --data="$OUT"
run_gd test_cloud_dome.gd
run_gd test_light_controller.gd
run_gd test_particles_space.gd
mkdir -p "$WORK/no_data"
run_gd test_no_data.gd --data="$WORK/no_data"
run_gd test_weapon_attach.gd
run_gd test_game.gd --data="$OUT" --project="$WORK/project_game"
run_gd test_cs2.gd --data="$OUT" --project="$WORK/project_cs2"
run_gd test_world.gd --data="$OUT" --project="$PROJ"
rm -rf "$WORK/project_mods"; mkdir -p "$WORK/project_mods"
run_gd test_save_mods.gd --data="$OUT" --project="$WORK/project_mods" --phase=save
step "6. Ponowny import z nowym pluginem (zmiany CS 2.0 muszą przetrwać)"
(cd "$ROOT/converter" && $PY -c "from mwconv.synthetic_world import write_patch2; write_patch2('$DATA')")
(cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
   --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --content mwg_synthtown_patch2.esp \
   --cell Synthville --out "$OUT" | grep -E "Modele|Tekstury|Gotowe")
run_gd test_world.gd --data="$OUT" --project="$PROJ" --phase=verify --expect-source=mwg_synthtown_patch2.esp
run_gd test_save_mods.gd --data="$OUT" --project="$WORK/project_mods" --phase=add
step "6a. Zapis gry bez jednej z wtyczek (obiekty nie znikają z zapisu)"
(cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
   --content mwg_synthtown.esm --content mwg_synthtown_patch2.esp \
   --cell Synthville --out "$WORK/nopatch_out" | grep -E "Gotowe")
run_gd test_save_mods.gd --data="$WORK/nopatch_out" --project="$WORK/project_mods" --phase=missing
step "6b. Wypiekanie GLB → .scn (tekstury VRAM) i porównanie"
(cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
   --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --content mwg_synthtown_patch2.esp \
   --cell Synthville --out "$OUT" --bake-godot "$GODOT" --bake-project "$ROOT/godot" | grep -E "Wypiekanie|Gotowe")
run_gd test_bake.gd --data="$OUT"
run_gd test_terrain_preload.gd --data="$OUT"
# przyrostowo: bez zmian → nic do wypiekania; po zmianie tekstury → ponownie tylko modele, które jej używają
BAKE=(--data "$DATA" --archive "$DATA/synth.bsa" --content mwg_synthtown.esm --content mwg_synthtown_patch.esp
      --content mwg_synthtown_patch2.esp --cell Synthville --out "$OUT" --bake-godot "$GODOT" --bake-project "$ROOT/godot")
R=$(cd "$ROOT/converter" && $PY -m mwconv convert "${BAKE[@]}")
[[ "$R" == *"'todo': 0"* ]] || { echo "BŁĄD: ponowne wypiekanie bez zmian"; echo "$R" | tail -5; exit 1; }
sleep 1.1; touch "$OUT/textures/tx_synth_roof.png"
R=$(cd "$ROOT/converter" && $PY -m mwconv convert "${BAKE[@]}")
N=$(echo "$R" | sed -n "s/.*'todo': \([0-9]*\).*/\1/p" | head -1)
[[ "$N" -ge 1 && "$N" -lt 8 ]] || { echo "BŁĄD: po zmianie tekstury wypieczono $N modeli (oczekiwano części)"; exit 1; }
pass "wypiekanie przyrostowe (zmiana tekstury → $N modeli)"
# po przeniesieniu katalogu wyników: stare sceny ignorowane (pełne ścieżki do tekstur), konwersja wypieka od nowa
rm -rf "$WORK/moved"; cp -a "$OUT" "$WORK/moved"; mv "$OUT" "$OUT.orig"
MOVED=("${BAKE[@]}"); MOVED[${#MOVED[@]}-5]="$WORK/moved"
R=$(cd "$ROOT/converter" && $PY -m mwconv convert "${MOVED[@]}")
N=$(echo "$R" | sed -n "s/.*'todo': \([0-9]*\).*/\1/p" | head -1)
[[ "$N" -ge 8 ]] || { echo "BŁĄD: po przeniesieniu wypieczono $N modeli (oczekiwano wszystkich)"; exit 1; }
run_gd test_bake.gd --data="$WORK/moved"; mv "$OUT.orig" "$OUT"
pass "wypiekanie po przeniesieniu katalogu ($N modeli)"
step "6c. Roślinność (wtyczka groundcover + trawa Remirosa z tabeli forka, MultiMesh)"
FLORA="$WORK/Flora"
(cd "$ROOT/converter" && $PY -c "from mwconv.synthetic_world import write_flora; write_flora('$FLORA')")
(cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --data "$FLORA" --archive "$DATA/synth.bsa" \
   --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --groundcover mwg_grass.esp \
   --flora hybrid --cell Synthville --out "$WORK/flora_out" | grep -E "Roślinność|Gotowe")
run_gd test_flora.gd --data="$WORK/flora_out"

step "6d. Aktorzy (NPC z części ciała, skinning, lustro lewej strony, animacje NPC i stworzeń)"
(cd "$ROOT/converter" && $PY -c "from mwconv.synthetic_actor import write_actors; write_actors('$DATA')")
(cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
   --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --content mwg_actors.esp \
   --cell Synthville --out "$WORK/actors_out" | grep -E "Gotowe")
run_gd test_actors.gd --data="$WORK/actors_out"
run_gd test_pose_cull.gd --data="$WORK/actors_out" --project="$WORK/project_pose_cull" --pos=2300,2400,900 --scripts=0
run_gd test_npc_anim_sources.gd --data="$WORK/actors_out" --project="$WORK/project_npcsrc" --pos=2300,2400,900 --scripts=0
# etap 11: dodatkowe źródła animacji; profil z modami bez zasobów (tylko świat) – zasoby z katalogu bazy
rm -rf "$WORK/actors_profile" && mkdir -p "$WORK/actors_profile" && cp -r "$WORK/actors_out/world" "$WORK/actors_profile/"
run_gd test_equipped_light.gd --data="$WORK/actors_out"
run_gd test_root_travel.gd --data="$WORK/actors_out"
run_gd test_actor_stack.gd --data="$WORK/actors_out"
run_gd test_head_anim.gd --data="$WORK/actors_out" --project="$WORK/project_head" --pos=2300,2400,900 --scripts=0
run_gd test_cell_ahead.gd --data="$WORK/actors_out" --project="$WORK/project_ahead" --pos=2300,2400,900 --scripts=0
run_gd test_seed.gd --data="$WORK/actors_out" --project="$WORK/project_seed" --pos=2300,2400,900 --scripts=0 --seed=7
run_gd test_additional_anims.gd --data="$WORK/actors_out" --profile="$WORK/actors_profile"
# start gry: syntetyczne filmy Theora (zamiast Binka z gry) – 1 s, logo Morrowinda bez dźwięku jak mw_logo.bik
if command -v ffmpeg >/dev/null 2>&1; then
  mkdir -p "$WORK/actors_out/video"
  for v in synth_logo synth_intro mw_credits; do
    ffmpeg -hide_banner -nostdin -y -v error -f lavfi -i testsrc=size=320x240:rate=30:duration=1 \
      -f lavfi -i sine=frequency=440:duration=1 -c:v libtheora -q:v 5 -c:a libvorbis -ar 44100 -ac 2 -f ogg \
      "$WORK/actors_out/video/$v.ogv"
  done
  ffmpeg -hide_banner -nostdin -y -v error -f lavfi -i testsrc=size=320x240:rate=30:duration=2 \
    -c:v libtheora -q:v 5 -f ogg "$WORK/actors_out/video/synth_mwlogo.ogv"
  printf '{"format":"mwgodot-video","version":1,"videos":{"video/synth_logo.bik":{"audio":true},"video/synth_intro.bik":{"audio":true},"video/mw_credits.bik":{"audio":true},"video/synth_mwlogo.bik":{"audio":false}}}' > "$WORK/actors_out/video/index.json"
fi
rm -rf "$WORK/saves_start"
run_gd test_start_game.gd --data="$WORK/actors_out" --project="$WORK/project_start" --saves="$WORK/saves_start" --menu=1
run_gd test_interaction.gd --data="$WORK/actors_out" --project="$WORK/project_interaction" --pos=2300,2400,300 --scripts=0
run_gd test_count_dialog.gd --data="$WORK/actors_out" --project="$WORK/project_count" --pos=2300,2400,900 --scripts=0
run_gd test_quick_keys.gd --data="$WORK/actors_out" --project="$WORK/project_quickkeys" --pos=2300,2400,900 --scripts=0
run_gd test_tooltips.gd --data="$WORK/actors_out" --project="$WORK/project_tooltips" --pos=2300,2400,900 --scripts=0
run_gd test_load_controls.gd --data="$WORK/actors_out" --project="$WORK/project_load_controls" --pos=2300,2400,900 --scripts=0
run_gd test_load_ui.gd --data="$WORK/actors_out" --project="$WORK/project_load_ui" --pos=2300,2400,900 --saves="$WORK/load_ui_saves"
run_gd test_camera.gd --data="$WORK/actors_out" --project="$WORK/project_camera" --pos=2300,2400,900 --scripts=0
run_gd test_anim_loop.gd
run_gd test_anim_layers.gd
run_gd test_weapon_anim.gd
run_gd test_water_reflection.gd --data="$WORK/actors_out" --project="$WORK/project_water_reflection" --pos=2300,2400,900 --scripts=0
run_gd test_look_stability.gd --data="$WORK/actors_out" --project="$WORK/project_look" --pos=2300,2400,900 --scripts=0
run_gd test_companion.gd --data="$WORK/actors_out" --project="$WORK/project_companion" --pos=2300,2400,900 --scripts=0
run_gd test_console.gd --data="$WORK/actors_out" --project="$WORK/project_console" --pos=2300,2400,900 --scripts=0
run_gd test_keyboard_nav.gd --data="$WORK/actors_out" --project="$WORK/project_kn" --pos=2300,2400,900 --scripts=0
run_gd test_gamepad.gd --data="$WORK/actors_out" --project="$WORK/project_gp" --pos=2300,2400,900 --scripts=0
run_gd test_character.gd --data="$WORK/actors_out" --project="$WORK/project_character" --pos=2300,2400,900 --scripts=0
run_gd test_scripts.gd --data="$WORK/actors_out" --project="$WORK/project_scripts" --pos=2000,2300,900
run_gd test_save_mods_confirm.gd --data="$WORK/actors_out" --project="$WORK/project_save_confirm" --pos=2000,2300,900
# etap 11: zapis przy wyłączeniu i ponownym włączeniu moda (mwg_actors.esp) – trzy procesy
(cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
   --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --cell Synthville --out "$WORK/actors_nomod_out" | grep -E "Gotowe")
rm -rf "$WORK/saves_cycle" && mkdir -p "$WORK/saves_cycle"
run_gd test_save_mod_cycle.gd --data="$WORK/actors_out" --project="$WORK/project_cycle1" --saves="$WORK/saves_cycle" --phase=1 --pos=2000,2300,900
run_gd test_save_mod_cycle.gd --data="$WORK/actors_nomod_out" --project="$WORK/project_cycle2" --saves="$WORK/saves_cycle" --phase=2 --pos=2000,2300,900
run_gd test_save_mod_cycle.gd --data="$WORK/actors_out" --project="$WORK/project_cycle3" --saves="$WORK/saves_cycle" --phase=3 --pos=2000,2300,900
run_gd test_small_feature_cull.gd --data="$WORK/actors_out" --project="$WORK/project_sfc" --pos=2000,2300,900
run_gd test_mwscript_functions.gd --data="$WORK/actors_out" --project="$WORK/project_mwscript_fn" --pos=2300,2400,900
run_gd test_mwscript_functions.gd --data="$WORK/actors_out" --project="$WORK/project_mwscript_fnc" --mws-compile=1 --pos=2300,2400,900
run_gd test_script_compile.gd --data="$WORK/actors_out" --project="$WORK/project_script_compile" --pos=2300,2400,900 --rounds=40
run_gd test_script_live.gd --data="$WORK/actors_out" --project="$WORK/project_script_live" --pos=2300,2400,900 --mws-compile=0
run_gd test_dialogue.gd --data="$WORK/actors_out" --project="$WORK/project_dialogue" --pos=2300,2400,900
run_gd test_progress.gd --data="$WORK/actors_out" --project="$WORK/project_progress" --pos=2300,2400,900 --scripts=0
run_gd test_trade.gd --data="$WORK/actors_out" --project="$WORK/project_trade" --pos=2300,2400,900 --scripts=0
run_gd test_player_controls.gd --data="$WORK/actors_out" --project="$WORK/project_player_controls" --pos=2300,2400,900 --scripts=0
run_gd test_console_toggles.gd --data="$WORK/actors_out" --project="$WORK/project_console_toggles" --pos=2300,2400,900 --scripts=0
run_gd test_trade_sources.gd --data="$WORK/actors_out" --project="$WORK/project_trade_sources" --pos=2300,2400,900 --scripts=0
run_gd test_item_stacks.gd --data="$WORK/actors_out" --project="$WORK/project_item_stacks" --pos=2300,2400,900 --scripts=0
run_gd test_repair.gd --data="$WORK/actors_out" --project="$WORK/project_repair" --pos=2300,2400,900 --scripts=0
run_gd test_inventory_stacks.gd --data="$WORK/actors_out" --project="$WORK/project_invstacks" --pos=2300,2400,900 --scripts=0
run_gd test_alchemy.gd --data="$WORK/actors_out" --project="$WORK/project_alchemy" --pos=2300,2400,900 --scripts=0
run_gd test_enchanting.gd --data="$WORK/actors_out" --project="$WORK/project_enchanting" --pos=2300,2400,900 --scripts=0
run_gd test_combat.gd --data="$WORK/actors_out" --project="$WORK/project_combat" --pos=2300,2400,900 --scripts=0
run_gd test_death_anim.gd --data="$WORK/actors_out" --project="$WORK/project_death_anim" --pos=2300,2400,900 --scripts=0
run_gd test_knockdown.gd --data="$WORK/actors_out" --project="$WORK/project_knockdown" --pos=2300,2400,900 --scripts=0
run_gd test_player_weapon_anim.gd --data="$WORK/actors_out" --project="$WORK/project_player_weapon_anim" --pos=2300,2400,900 --scripts=0
run_gd test_npc_weapon_anim.gd --data="$WORK/actors_out" --project="$WORK/project_npc_weapon_anim" --pos=2300,2400,900 --scripts=0
run_gd test_ai_cast.gd --data="$WORK/actors_out" --project="$WORK/project_ai_cast" --pos=2300,2400,900 --scripts=0
run_gd test_first_person.gd --data="$WORK/actors_out" --project="$WORK/project_first_person" --pos=2300,2400,900 --scripts=0
run_gd test_werewolf.gd --data="$WORK/actors_out" --project="$WORK/project_werewolf" --pos=2300,2400,900 --scripts=0
run_gd test_werewolf_rules.gd --data="$WORK/actors_out" --project="$WORK/project_werewolf_rules" --pos=2300,2400,300 --scripts=0
run_gd test_processing_range.gd --data="$WORK/actors_out" --project="$WORK/project_processing_range" --pos=2300,2400,300 --scripts=0
run_gd test_distant_land.gd --out="$WORK/distant_land" --data="$WORK/actors_out"
run_gd test_object_paging.gd --data="$WORK/actors_out" --project="$WORK/project_object_paging" --pos=2300,2400,900 --scripts=0
run_gd test_swim_move.gd --data="$WORK/actors_out" --project="$WORK/project_swim_move" --pos=2300,2400,900 --scripts=0
run_gd test_sunglare.gd --data="$WORK/actors_out" --project="$WORK/project_sunglare" --pos=2300,2400,900 --scripts=0
run_gd test_ripples.gd --data="$WORK/actors_out" --project="$WORK/project_ripples" --pos=2300,2400,900 --scripts=0
run_gd test_enemy_health.gd --data="$WORK/actors_out" --project="$WORK/project_enemy_health" --pos=2300,2400,900 --scripts=0
run_gd test_cursor_drop.gd --data="$WORK/actors_out" --project="$WORK/project_cursor_drop" --pos=2300,2400,900 --scripts=0
run_gd test_item_solidity.gd --data="$WORK/actors_out" --project="$WORK/project_item_solid" --pos=2300,2400,900 --scripts=0
run_gd test_pickpocket.gd --data="$WORK/actors_out" --project="$WORK/project_pickpocket" --pos=2300,2400,900 --scripts=0
run_gd test_audio_ranges.gd --data="$WORK/actors_out" --project="$WORK/project_audio_ranges" --pos=2300,2400,900 --scripts=0
run_gd test_magic.gd --data="$WORK/actors_out" --project="$WORK/project_magic" --pos=2300,2400,900 --scripts=0
run_gd test_fast_forward.gd --data="$WORK/actors_out" --project="$WORK/project_fast_forward" --pos=2300,2400,900 --scripts=0
run_gd test_spell_vfx.gd --data="$WORK/actors_out" --project="$WORK/project_spell_vfx" --pos=2300,2400,900 --scripts=0
run_gd test_glow.gd --data="$WORK/actors_out" --project="$WORK/project_glow" --pos=2300,2400,900 --scripts=0
run_gd test_block.gd --data="$WORK/actors_out" --project="$WORK/project_block" --pos=2300,2400,900 --scripts=0
run_gd test_ai.gd --data="$WORK/actors_out" --project="$WORK/project_ai" --pos=2300,2400,900 --scripts=0
run_gd test_wander_start.gd --data="$WORK/actors_out" --project="$WORK/project_wander_start" --pos=2300,2400,900 --scripts=0
run_gd test_set_angle.gd --data="$WORK/actors_out" --project="$WORK/project_set_angle" --pos=2300,2400,900 --scripts=0
run_gd test_ref_moves.gd --data="$WORK/actors_out" --project="$WORK/project_ref_moves" --pos=2300,2400,900 --scripts=0
run_gd test_respawn.gd --data="$WORK/actors_out" --project="$WORK/project_respawn" --pos=2300,2400,900 --scripts=0
run_gd test_audit_mechanics.gd --data="$WORK/actors_out" --project="$WORK/project_audit_mech" --pos=2300,2400,900 --scripts=0
run_gd test_los.gd --data="$WORK/actors_out" --project="$WORK/project_los" --pos=2300,2400,900 --scripts=0
run_gd test_script_settings.gd --data="$WORK/actors_out" --project="$WORK/project_script_settings" --pos=2300,2400,900 --scripts=0
run_gd test_controller_menus.gd --data="$WORK/actors_out" --project="$WORK/project_controller_menus" --pos=2300,2400,900 --scripts=0
run_gd test_controller_craft.gd --data="$WORK/actors_out" --project="$WORK/project_controller_craft" --pos=2300,2400,900 --scripts=0
run_gd test_combat_ai.gd --data="$WORK/actors_out" --project="$WORK/project_cai" --pos=2300,2400,900 --scripts=0
run_gd test_ai_engage.gd --data="$WORK/actors_out" --project="$WORK/project_engage" --pos=2300,2400,900 --scripts=0
run_gd test_v052_combat.gd --data="$WORK/actors_out" --project="$WORK/project_v052" --pos=2300,2400,900 --scripts=0
run_gd test_water_game.gd --data="$WORK/actors_out" --project="$WORK/project_water" --pos=2300,2400,900 --scripts=0
run_gd test_transition.gd --data="$WORK/actors_out" --project="$WORK/project_transition" --pos=2300,2400,900 --scripts=0
run_gd test_physics_time.gd --data="$WORK/actors_out" --project="$WORK/project_physics_time" --pos=2300,2400,900 --scripts=0
run_gd test_load_reveal.gd --data="$WORK/actors_out" --project="$WORK/project_load_reveal" --pos=2300,2400,900 --scripts=0
run_gd test_crime.gd --data="$WORK/actors_out" --project="$WORK/project_crime" --pos=2300,2400,900 --scripts=0
run_gd test_chargen.gd --data="$WORK/actors_out" --project="$WORK/project_chargen" --pos=2300,2400,900
run_gd test_sound_world.gd --data="$WORK/actors_out" --project="$WORK/project_sound_world" --pos=2600,2700,900
run_gd test_books.gd --data="$WORK/actors_out" --project="$WORK/project_books" --pos=2300,2400,900 --scripts=0
run_gd test_map.gd --data="$WORK/actors_out" --project="$WORK/project_map" --pos=2300,2400,900 --scripts=0
run_gd test_map_notes.gd --data="$WORK/actors_out" --project="$WORK/project_notes" --pos=2300,2400,900 --scripts=0
run_gd test_weather.gd --data="$WORK/actors_out" --project="$WORK/project_weather" --pos=2300,2400,900 --scripts=0
run_gd test_moons.gd --data="$WORK/actors_out" --project="$WORK/project_moons" --pos=2300,2400,900 --scripts=0
run_gd test_precip.gd --data="$WORK/actors_out" --project="$WORK/project_precip" --pos=2300,2400,900 --scripts=0
run_gd test_thunder.gd --data="$WORK/actors_out" --project="$WORK/project_thunder" --pos=2300,2400,900 --scripts=0
run_gd test_menu_mode.gd --data="$WORK/actors_out" --project="$WORK/project_menu_mode" --pos=2300,2400,900 --scripts=0
run_gd test_ui_geometry.gd --data="$WORK/actors_out" --project="$WORK/project_ui_geometry" --pos=2300,2400,900 --scripts=0
run_gd test_window_settings.gd --data="$WORK/actors_out" --project="$WORK/project_window_settings" --pos=2300,2400,900 --scripts=0 --window-settings="$WORK/window_settings_test.json"
run_gd test_window_rects.gd --data="$WORK/actors_out" --project="$WORK/project_window_rects" --pos=2300,2400,900 --scripts=0
run_gd test_messagebox.gd --data="$WORK/actors_out" --project="$WORK/project_messagebox" --pos=2300,2400,900 --scripts=0
run_gd test_gui_modes.gd --data="$WORK/actors_out" --project="$WORK/project_gui_modes" --pos=2300,2400,900 --scripts=0
run_gd test_language.gd --data="$WORK/actors_out" --project="$WORK/project_language" --pos=2300,2400,900 --scripts=0
run_gd test_chargen_class.gd --data="$WORK/actors_out" --project="$WORK/project_chargen_class" --pos=2300,2400,900 --scripts=0
run_gd test_chargen_windows.gd --data="$WORK/actors_out" --project="$WORK/project_chargen_windows" --pos=2300,2400,900 --scripts=0
run_gd test_settings.gd --data="$WORK/actors_out" --project="$WORK/project_settings" --settings="$WORK/settings_cfg/runtime_settings.json" --saves="$WORK/settings_saves" --pos=2300,2400,900 --scripts=0
run_gd test_anim_sounds.gd --data="$WORK/actors_out" --project="$WORK/project_anim_sounds" --pos=2300,2400,900 --scripts=0

run_gd test_gdextension.gd
run_gd test_engine_settings.gd
run_gd test_shader_pin.gd
run_gd test_settings052.gd --data="$WORK/actors_out" --project="$WORK/project_settings052" --pos=2300,2400,900 --scripts=0
# etap 11B: mw_platform – obejście zawieszenia przy zamykaniu (Godot 4.8, Wayland), niezależne od Lua
if ls "$ROOT/godot/bin/"libmw_platform* >/dev/null 2>&1; then
  grep -q mw_platform.gdextension "$ROOT/godot/.godot/extension_list.cfg" 2>/dev/null || \
    "$GODOT" --headless --path "$ROOT/godot" --import >/dev/null 2>&1 || true
  run_gd test_platform.gd
fi
# zamykanie gry z zadaniami tła w kolejce (błąd WorkerThreadPool Godota 4.8): zawieszenie = przekroczony limit = błąd
rc=0; timeout -k 5 90 "$GODOT" --headless --path "$ROOT/godot" -s res://tests/test_exit_worker_queue.gd \
  > "$WORK/test_exit_worker_queue.log" 2>&1 || rc=$?
if [[ $rc -ne 0 ]]; then
  echo "BŁĄD: test_exit_worker_queue.gd (kod $rc)"; [[ $KEEP_GOING -eq 1 ]] || exit 1; FAILED+=("test_exit_worker_queue.gd")
else
  grep RESULT "$WORK/test_exit_worker_queue.log"; pass "test_exit_worker_queue.gd"
fi
# etap 11B: rdzeń Lua OpenMW (GDExtension mw_lua – bash tools/build_mw_lua.sh)
if ls "$ROOT/godot/bin/"libmw_lua* >/dev/null 2>&1 && [[ -f "$ROOT/godot/lua/lua_libs/util.lua" ]]; then
  grep -q mw_lua.gdextension "$ROOT/godot/.godot/extension_list.cfg" 2>/dev/null || \
    "$GODOT" --headless --path "$ROOT/godot" --import >/dev/null 2>&1 || true   # rejestracja przez Godota
  run_gd test_lua_runtime.gd
  # most do stanu gry (openmw.core/world/types/self/nearby, kontenery skryptów, zdarzenia, zapis) – świat syntetyczny
  # z mwg_lua.esp (NPC frakcji „Morag Tong”, przedmioty o identyfikatorach z Dynamic Morag Tong Armor)
  (cd "$ROOT/converter" && $PY -c "from mwconv.synthetic_lua import write_lua_test; write_lua_test('$DATA')")
  (cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
     --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --content mwg_actors.esp --content mwg_lua.esp \
     --cell Synthville --out "$WORK/lua_out" | grep -E "Gotowe")
  run_gd test_anim_blend.gd --world="$WORK/lua_out/world"     # animation-config.yaml (reguły przejść animacji)
  run_gd test_anim_easing.gd --world="$WORK/lua_out/world"    # krzywe AnimBlendController (easing) zamiast liniowej
  LT="$ROOT/godot/tests/data/lua"
  rm -rf "$WORK/lua_api_saves"
  # podział mechanik GDScript ↔ wbudowane skrypty Lua (mechanics.json): bez modów Lua i z modem Lua
  run_gd test_mechanics_owner.gd --data="$WORK/lua_out" --project="$WORK/project_mech0" --saves="$WORK/mech0_saves" --pos=2300,2400,900
  cp "$WORK/test_mechanics_owner.log" "$WORK/test_mechanics_owner_nolua.log"
  run_gd test_mechanics_owner.gd --data="$WORK/lua_out" --project="$WORK/project_mech1" --saves="$WORK/mech1_saves" \
    --pos=2300,2400,900 --lua-data="$WORK/brak_katalogu;$LT" --lua-scripts="$LT/mwgtest.omwscripts"
  run_gd test_perf_caches.gd --data="$WORK/lua_out" --project="$WORK/project_perfc" --saves="$WORK/perfc_saves" \
    --pos=2300,2400,900 --lua-builtin=1 --lua-data="$LT" --lua-scripts="$LT/mwgtest.omwscripts"
  run_gd test_lua_api.gd --data="$WORK/lua_out" --project="$WORK/project_lua_api" --saves="$WORK/lua_api_saves" \
    --pos=2300,2400,900 --lua-data="$LT" --lua-scripts="$LT/mwgtest.omwscripts"
  # world.pause / skala czasu: czas gry, fizyka, AI, animacje, MWScript, timery Lua (zgodnie z Engine::frame OpenMW)
  run_gd test_lua_pause.gd --data="$WORK/lua_out" --project="$WORK/project_lua_pause" \
    --pos=2300,2400,900 --lua-data="$LT" --lua-scripts="$LT/mwgtest.omwscripts"
  # I.AI (scripts/omw/ai.lua) na sekwencji AI portu, openmw.debug, music.lua/actor.lua (bez podwójnej obsługi)
  run_gd test_lua_ai.gd --data="$WORK/lua_out" --project="$WORK/project_lua_ai" --pos=2300,2400,900 --lua-builtin=1 \
    --lua-data="$ROOT/godot/tests/data/lua_ai" --lua-scripts="$ROOT/godot/tests/data/lua_ai/mwgai.omwscripts"
  # Lua a MWScript, zapis, śmierć, teleportacja, zmiana komórki, tworzenie/usuwanie obiektów, kosztowne skrypty
  rm -rf "$WORK/lua_life_saves"
  run_gd_noleak test_lua_lifecycle.gd --data="$WORK/lua_out" --project="$WORK/project_lua_life" --saves="$WORK/lua_life_saves" \
    --pos=2300,2400,900 --lua-data="$LT" --lua-scripts="$LT/mwgtest.omwscripts"
  # konsola Lua (scripts/omw/console/*.lua): bez Lua – brak obsługi, z Lua – luap/luag/luas, wynik, exit()
  run_gd test_lua_console.gd --data="$WORK/lua_out" --project="$WORK/project_lua_con0" --saves="$WORK/lua_con0_saves" --pos=2300,2400,900
  run_gd test_lua_console.gd --data="$WORK/lua_out" --project="$WORK/project_lua_con" --saves="$WORK/lua_con_saves" \
    --pos=2300,2400,900 --lua-data="$LT" --lua-scripts="$LT/mwgtest.omwscripts"
  # aktywacja przez Lua (I.Activation, world._runStandardActivationAction – domyślna akcja raz), activeEffects
  LA="$ROOT/godot/tests/data/lua_act"
  run_gd test_lua_activation.gd --data="$WORK/lua_out" --project="$WORK/project_lua_act" --saves="$WORK/lua_act_saves" \
    --pos=2300,2400,900 --lua-data="$LA" --lua-scripts="$LA/mwgact.omwscripts"
  # blok A: kamera (camera/*.lua) i sterowanie (playercontrols.lua …) z Lua – self.controls gracza i NPC, klawiatura,
  # mysz, pad, tryb Static, przejścia, perspektywa, strony ustawień Lua; jednokrotne wykonanie mechanik
  run_gd test_lua_controls.gd --data="$WORK/lua_out" --project="$WORK/project_lua_ctl" --saves="$WORK/lua_ctl_saves" \
    --pos=2300,2400,900 --lua-data="$LT" --lua-scripts="$LT/mwgtest.omwscripts"
  run_gd test_lua_creature_controls.gd --data="$WORK/lua_out" --project="$WORK/project_lua_crea" --saves="$WORK/lua_crea_saves" \
    --pos=2300,2400,900 --lua-data="$LT" --lua-scripts="$LT/mwgtest.omwscripts"
  # blok B: walka (combat/local.lua – I.Combat, zdarzenie Hit, Actor._onHit), animacje (kolejka, VFX, _onPlayAnimation),
  # zdarzenia actorcontroller/globalcontroller, MWScript PlayGroup na kolejce animacji
  LC="$ROOT/godot/tests/data/lua_combat"
  run_gd test_lua_combat.gd --data="$WORK/lua_out" --project="$WORK/project_lua_cb" --saves="$WORK/lua_cb_saves" \
    --pos=2300,2400,900 --lua-data="$LC" --lua-scripts="$LC/mwgcombat.omwscripts"
  # blok C: komórki zewnętrzne spoza danych (onNewExterior, cellhandlers.lua, LevelledCreature, teren domyślny),
  # nawigacja (agentBounds, areaCosts, PGRD) i castRenderingRay
  (cd "$ROOT/converter" && $PY -c "from mwconv.synthetic_lua import write_cells_test; write_cells_test('$DATA')")
  (cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
     --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --content mwg_actors.esp --content mwg_lua.esp \
     --content mwg_cells.esp --cell Synthville --out "$WORK/cells_out" | grep -E "Gotowe")
  LCL="$ROOT/godot/tests/data/lua_cells"
  run_gd test_lua_cells.gd --data="$WORK/cells_out" --project="$WORK/project_lua_cells" --saves="$WORK/lua_cells_saves" \
    --pos=2300,2400,900 --lua-builtin=1 --lua-data="$LCL" --lua-scripts="$LCL/mwgcells.omwscripts"
  LCT="$ROOT/godot/tests/data/lua_content"
  run_gd test_lua_content.gd --data="$WORK/lua_out" --project="$WORK/project_lua_content" --saves="$WORK/lua_content_saves" \
    --pos=2300,2400,900 --lua-builtin=1 --lua-data="$LCT" --lua-scripts="$LCT/mwgcontent.omwscripts"
  LST="$ROOT/godot/tests/data/lua_stats"       # atrybuty, umiejętności i pogody z openmw.content (0.52)
  run_gd test_lua_stats.gd --data="$WORK/lua_out" --project="$WORK/project_lua_stats" --saves="$WORK/lua_stats_saves" \
    --pos=2300,2400,900 --lua-builtin=1 --lua-data="$LST" --lua-scripts="$LST/mwgstats.omwscripts"
  # blok D: post-processing (.omwfx na kompozytorze) – wymaga RenderingDevice (Vulkan; w chmurze lavapipe na Xvfb)
  PXV=(); [[ -z "${DISPLAY:-}" ]] && command -v xvfb-run >/dev/null && PXV=(xvfb-run -a -s "-screen 0 1280x720x24")
  if [[ -z "${DISPLAY:-}" && ${#PXV[@]} -eq 0 ]]; then
    echo "(brak ekranu i xvfb-run – pominięto test_lua_postfx.gd)"
  else
    LPF="$ROOT/godot/tests/data/lua_postfx"
    log="$WORK/test_lua_postfx.log"; rc=0
    "${PXV[@]}" "$GODOT" --path "$ROOT/godot" --rendering-driver vulkan -s res://tests/test_lua_postfx.gd -- --data="$WORK/lua_out" \
      --project="$WORK/project_lua_pfx" --saves="$WORK/lua_pfx_saves" --pos=2300,2400,900 --lua-data="$LPF" \
      --lua-scripts="$LPF/mwgpfx.omwscripts" > "$log" 2>&1 || rc=$?
    if [[ $rc -ne 0 ]]; then
      grep -E "FAIL|RESULT|ERROR" "$log" | head -20; echo "BŁĄD: test_lua_postfx.gd (kod $rc)"; FAILED+=("test_lua_postfx.gd")
      [[ $KEEP_GOING -eq 1 ]] || exit 1
    else
      grep -E "^RESULT" "$log"; echo -e "\033[32m✔ test_lua_postfx.gd\033[0m"
    fi
    # okno F10 i panel shaderów F2 (kompilacja technik na RenderingDevice)
    log="$WORK/test_diag_windows.log"; rc=0
    "${PXV[@]}" "$GODOT" --path "$ROOT/godot" --rendering-driver vulkan -s res://tests/test_diag_windows.gd -- --data="$WORK/lua_out" \
      --project="$WORK/project_diag_win" --saves="$WORK/diag_win_saves" --pos=2300,2400,900 --lua-data="$LT" \
      --lua-scripts="$LT/mwgtest.omwscripts" --lua-builtin=1 > "$log" 2>&1 || rc=$?
    if [[ $rc -ne 0 ]]; then
      grep -E "FAIL|RESULT|ERROR" "$log" | head -20; echo "BŁĄD: test_diag_windows.gd (kod $rc)"; FAILED+=("test_diag_windows.gd")
      [[ $KEEP_GOING -eq 1 ]] || exit 1
    else
      grep -E "^RESULT" "$log"; echo -e "\033[32m✔ test_diag_windows.gd\033[0m"
    fi
    log="$WORK/test_lua_postfx_mt.log"; rc=0
    "${PXV[@]}" "$GODOT" --path "$ROOT/godot" --rendering-driver vulkan --render-thread separate -s res://tests/test_lua_postfx.gd -- \
      --data="$WORK/lua_out" --project="$WORK/project_lua_pfx_mt" --saves="$WORK/lua_pfx_mt_saves" --pos=2300,2400,900 \
      --lua-data="$LPF" --lua-scripts="$LPF/mwgpfx.omwscripts" > "$log" 2>&1 || rc=$?
    if [[ $rc -ne 0 ]] || grep -q "called from the render thread" "$log"; then
      grep -E "FAIL|RESULT|ERROR" "$log" | head -20; echo "BŁĄD: test_lua_postfx.gd – osobny wątek rysowania (kod $rc)"
      [[ $KEEP_GOING -eq 1 ]] || exit 1
      FAILED+=("test_lua_postfx.gd (osobny wątek)")
    else
      grep -E "^RESULT" "$log"; echo -e "\033[32m✔ test_lua_postfx.gd (osobny wątek rysowania)\033[0m"
    fi
  fi
  # blok D: types.Actor.spells / activeSpells / zaznaczona magia
  run_gd test_lua_spells.gd --data="$WORK/lua_out" --project="$WORK/project_lua_spells" --saves="$WORK/lua_spells_saves" \
    --pos=2300,2400,900 --lua-data="$ROOT/godot/tests/data/lua" --lua-scripts="$ROOT/godot/tests/data/lua/mwgtest.omwscripts"
  run_gd test_lua_types_d.gd --data="$WORK/lua_out" --project="$WORK/project_lua_types_d" --saves="$WORK/lua_types_d_saves" \
    --pos=2300,2400,900 --lua-data="$ROOT/godot/tests/data/lua" --lua-scripts="$ROOT/godot/tests/data/lua/mwgtest.omwscripts"
  run_gd test_lua_weather.gd --data="$WORK/lua_out" --project="$WORK/project_lua_weather" --saves="$WORK/lua_weather_saves" \
    --pos=2300,2400,900 --lua-data="$ROOT/godot/tests/data/lua" --lua-scripts="$ROOT/godot/tests/data/lua/mwgtest.omwscripts"
  run_gd test_lua_drafts.gd --data="$WORK/lua_out" --project="$WORK/project_lua_drafts" --saves="$WORK/lua_drafts_saves" \
    --pos=2300,2400,900 --lua-data="$ROOT/godot/tests/data/lua" --lua-scripts="$ROOT/godot/tests/data/lua/mwgtest.omwscripts"
  run_gd test_lua_reload.gd --data="$WORK/lua_out" --project="$WORK/project_lua_reload" --saves="$WORK/lua_reload_saves" \
    --pos=2300,2400,900 --lua-data="$ROOT/godot/tests/data/lua" --lua-scripts="$ROOT/godot/tests/data/lua/mwgtest.omwscripts"
  run_gd test_lua_teleport.gd --data="$WORK/lua_out" --project="$WORK/project_lua_teleport" --saves="$WORK/lua_teleport_saves" \
    --pos=2300,2400,900 --lua-data="$ROOT/godot/tests/data/lua" --lua-scripts="$ROOT/godot/tests/data/lua/mwgtest.omwscripts"
  # OpenMW 0.52: I.SpellCasting (czary, pociski, zamki przez Lua – raz), onDropped, setSaveState; nowości openmw.ui
  run_gd test_lua_spellcast.gd --data="$WORK/lua_out" --project="$WORK/project_lua_spellcast" --saves="$WORK/lua_spellcast_saves" \
    --pos=2300,2400,900 --lua-data="$ROOT/godot/tests/data/lua" --lua-scripts="$ROOT/godot/tests/data/lua/mwgtest.omwscripts"
  run_gd test_lua_ui052.gd --data="$WORK/lua_out" --project="$WORK/project_lua_ui052" --saves="$WORK/lua_ui052_saves" \
    --pos=2300,2400,900 --lua-builtin=1 --lua-data="$ROOT/godot/tests/data/lua_builtin" \
    --lua-scripts="$ROOT/godot/tests/data/lua_builtin/mwgbuiltin.omwscripts"
  LTC="$ROOT/godot/tests/data/lua_touch"
  run_gd test_lua_touch.gd --data="$WORK/lua_out" --project="$WORK/project_lua_touch" --saves="$WORK/lua_touch_saves" \
    --pos=2300,2400,900 --lua-data="$LTC" --lua-scripts="$LTC/mwgtouch.omwscripts"
  LN="$ROOT/godot/tests/data/lua_nav"
  run_gd test_lua_nav.gd --data="$WORK/lua_out" --project="$WORK/project_lua_nav" --saves="$WORK/lua_nav_saves" \
    --pos=2300,2400,900 --lua-data="$LN" --lua-scripts="$LN/mwgnav.omwscripts"
  # wbudowane skrypty OpenMW (godot/mwlua/builtin_scripts.json): MENU, storage, l10n, input, ui, I.UI, I.SkillProgression
  LB="$ROOT/godot/tests/data/lua_builtin"
  rm -rf "$WORK/lua_builtin_saves"
  run_gd test_lua_builtin.gd --data="$WORK/lua_out" --project="$WORK/project_lua_builtin" --saves="$WORK/lua_builtin_saves" \
    --pos=2300,2400,900 --lua-builtin=1 --lua-data="$LB" --lua-scripts="$LB/mwgbuiltin.omwscripts"
  if [[ -n "${OMW:-}" && -x "$OMW/openmw-0.52.0-Linux-64Bit/openmw.x86_64" ]] && command -v Xvfb >/dev/null; then
    # wiele modów naraz (mody testowe A/B/C): komunikacja i izolacja błędów jak w OpenMW
    if GODOT="$GODOT" $PY "$ROOT/tools/lua_compare.py" all --work "$WORK/lua_compare_multi" --case multi --omw "$OMW" --display 91 \
         --openmw-src "$ROOT/gdextension_lua/third_party/openmw" > "$WORK/lua_compare_multi.log" 2>&1; then
      pass "lua_compare multi (OpenMW 0.52 = OpenMWGodot)"
    else
      tail -40 "$WORK/lua_compare_multi.log"; echo "BŁĄD: lua_compare multi"
      [[ $KEEP_GOING -eq 1 ]] || exit 1
      FAILED+=("lua_compare_multi"); fi
    # aktywacja przez Lua (activationhandlers.lua, I.Activation), types.Door, activeEffects, core.magic.EFFECT_TYPE
    lua_cmp activation 93 "aktywacja, drzwi, activeEffects"
    # types.Actor (obciążenie, udźwig, prędkości, złoto handlowe, podłoże, pływanie), types.NPC (dyspozycja, frakcje)
    lua_cmp actortypes 94 "types.Actor i types.NPC"
    lua_cmp controls 95 "kamera i sterowanie z wbudowanych skryptów (blok A)"
    lua_cmp combat 96 "I.Combat, actorcontroller/globalcontroller, kolejka animacji (blok B)"
    lua_cmp world 97 "LevelledCreature, onNewExterior, castRenderingRay, granice agenta (blok C), createRecord (blok D)"
    lua_cmp constants 98 "tabele stałych API i core.dialogue (blok D)"
    lua_cmp records 99 "pola rekordów types.* i core (umiejętności, frakcje, regiony, dźwięki, skrypty) (blok D)"
    lua_cmp spells 100 "types.Actor.spells, activeSpells, zaznaczony czar (blok D)"
    lua_cmp journal 102 "types.Player.quests i journal (blok D)"
    lua_cmp drafts 104 "types.NPC/Creature.createRecordDraft, world.createRecord, nowy aktor w świecie, servicesOffered (blok D)"
    lua_cmp partials 105 "przegląd symboli częściowych: czas, GameObject, typy, Cell, world.cells, Inventory, nearby, teleport do innej komórki (blok D)"
    lua_cmp npcstats 106 "zapis statystyk NPC z jego skryptu lokalnego: atrybuty, umiejętności, dynamiczne, poziom, AI, reputacja (blok D)"
    lua_cmp weather 103 "core.weather: magazyn pogód, pola i interpolatory, walidacja, changeWeather, stan komórki (blok D)"
    lua_cmp camera 107 "openmw.camera: wszystkie funkcje, tryby, granice i komunikaty błędów"
    lua_cmp coreapi 108 "core.magic, contentFiles, GameObject, Cell, Inventory, world, types: funkcje i komunikaty błędów"
    lua_cmp localapi 109 "ambient, animation, debug, input, nearby, postprocessing, self, ui"
    lua_cmp content 110 "openmw.content (LOAD): magazyny rekordów, GMST, zmienne globalne, własne efekty magiczne"
    lua_cmp customstats 111 "nowe atrybuty i umiejętności z openmw.content; zdolności zmieniające bazę statystyk"
    lua_cmp menu 111 "openmw.menu: zapisy, stany gry, zdarzenia"
    lua_cmp reload 112 "debug.reloadLua: onSave/onLoad, magazyn, timery"
    command -v xdotool >/dev/null && lua_cmp inputev 113 "zdarzenia klawiatury i myszy, ui.MouseEvent (xdotool na ekranie Xvfb)"
    lua_cmp api052 115 "nowe API 0.52: listy poziomowane, I.SpellCasting, zamki, getObjectsInRange, saveState, MWScript, kursory"
    command -v xdotool >/dev/null && lua_cmp dialogue 125 "rozmowa klikana jak przez gracza: powitania, tematy, pytania, odmowy, zadanie, DialogueResponse (etap 12)"
    lua_cmp coroutine 114 "API openmw.* z korutyny skryptu (etap 11C)"
    lua_cmp questui 119 "onQuestUpdate i tryby GUI z I.UI (etap 11C)"
    # etap 11C: mody z GitHuba (MIT) – klony w $MODS; testy autorów i sondy w obu silnikach
    M11="${MODS:-$HOME/e11mods}"
    [[ -d "$M11/OffTheClockMods_morrowind-openmw-mods" ]] && lua_cmp otc 115 "mody Off the Clock z testami autorów"
    [[ -d "$M11/Qlonever_CSC-OpenMW" ]] && lua_cmp csc 116 "Custom Skill Caps"
    [[ -d "$M11/Jeferson10380_Customizable-Skill-Multiplier-OpenMW" ]] && {
      lua_cmp skillmult 117 "Skill Multiplier"; lua_cmp skillmult_uncapped 118 "Skill Multiplier bez limitu"; }
    [[ -d "$M11/volcmen_openmw-mods" ]] && {
      lua_cmp wayfinder 120 "Wayfinder"
      [[ -d "$M11/Qlonever_pcp-openmw" && -d "$M11/wgrodzicki_dynamic-morag-tong-armor" ]] && \
        lua_cmp modset 121 "osiem modów Lua naraz"; }
    lua_cmp types_d 101 "Door.dest*, Lockable klucz/pułapka, Container, dusza, gracz: przestępstwa, teleportacja, znak, tematy (blok D)"
    lua_cmp audit_objects 103 "tożsamość obiektów utworzonych z Lua, owner (audyt 2026-12)"
    lua_cmp inv_stacks 122 "ekwipunek aktora i stosy: założone sztuki jako osobne obiekty, remove/moveInto, pojemniki (audyt 2026-12)"
    lua_cmp switches 124 "NightDaySwitch, HerbalismSwitch: węzły, zbieranie roślin (audyt 2026-12)"
    lua_cmp audit_respawn 105 "odradzanie: zwłoki, NPC, listy stworzeń, pojemniki (audyt 2026-12)"
    # openmw.ambient z nagraniem dźwięku obu silników (OpenAL „wave” / AudioEffectRecord) i music.lua
    if GODOT="$GODOT" $PY "$ROOT/tools/lua_compare.py" all --work "$WORK/lua_compare_amb" --case ambient --omw "$OMW" --display 89 \
         --openmw-src "$ROOT/gdextension_lua/third_party/openmw" > "$WORK/lua_compare_amb.log" 2>&1; then
      pass "lua_compare ambient (OpenMW 0.52 = OpenMWGodot, nagranie dźwięku)"
    else
      tail -40 "$WORK/lua_compare_amb.log"; echo "BŁĄD: lua_compare ambient"
      [[ $KEEP_GOING -eq 1 ]] || exit 1
      FAILED+=("lua_compare_ambient"); fi
    # API 11B (stats, l10n, markup, vfs, storage, input, ui, interfejsy, kamera, animacje) – OpenMW 0.52 = port
    if GODOT="$GODOT" $PY "$ROOT/tools/lua_compare.py" all --work "$WORK/lua_compare_11b" --case api11b --omw "$OMW" --display 87 \
         --openmw-src "$ROOT/gdextension_lua/third_party/openmw" > "$WORK/lua_compare_11b.log" 2>&1; then
      pass "lua_compare api11b (OpenMW 0.52 = OpenMWGodot)"
    else
      tail -40 "$WORK/lua_compare_11b.log"; echo "BŁĄD: lua_compare api11b"
      [[ $KEEP_GOING -eq 1 ]] || exit 1
      FAILED+=("lua_compare_api11b"); fi
  fi
  # etap 11C: osiem modów Lua naraz – zapis, odczyt i ten sam zapis w grze bez modów
  M11="${MWGODOT_LUA_MODS:-$HOME/e11mods}"; O11="$M11/OffTheClockMods_morrowind-openmw-mods/Src"
  if [[ -d "$M11/volcmen_openmw-mods" && -d "$O11" ]]; then
    MSD=() MSS=()
    for d in "$M11/volcmen_openmw-mods/wayfinder/mod" "$O11/InfiniteArrowsBolts" "$O11/SkillGainMultiplier" \
        "$O11/NoWeaponArmorWear" "$M11/Qlonever_CSC-OpenMW/00 Core" \
        "$M11/Jeferson10380_Customizable-Skill-Multiplier-OpenMW/SkillMult" "$M11/Qlonever_pcp-openmw/00 Core" \
        "$M11/wgrodzicki_dynamic-morag-tong-armor"; do
      for f in "$d"/*.omwscripts; do [[ -f "$f" ]] && { MSD+=("$d"); MSS+=("$f"); }; done
    done
    MSC=(--data="$WORK/lua_out" --project="$WORK/modset/p" --saves="$WORK/modset/s" --pos=2300,2400,900
         --items=synth_sword,synth_arrow)
    # błąd samego moda (najniższa ranga frakcji), taki sam w OpenMW 0.52 – przypadek mta_equipment
    run_gd_noleak test_lua_modset.gd "${MSC[@]}" --lua-builtin=1 \
      '--known-error=dynamicmoragtongarmor/global.lua"]:134: bad argument' \
      "--lua-data=$(IFS=';'; echo "${MSD[*]}")" "--lua-scripts=$(IFS=';'; echo "${MSS[*]}")"
    run_gd_noleak test_lua_modset.gd "${MSC[@]}" --phase=nomods
  fi
  # Potential Character Progression (MIT): GMST wtyczki moda przepisane na świat syntetyczny (master Morrowind.esm)
  PCP="${MWGODOT_LUA_MODS:-$HOME/e11mods}/Qlonever_pcp-openmw/00 Core"
  if [[ -f "$PCP/PotentialCharacterProgression.omwscripts" ]]; then
    (cd "$ROOT/converter" && $PY -c "from mwconv.synthetic_lua import write_plugin_gmsts; write_plugin_gmsts('$PCP/PotentialCharacterProgression.omwaddon', '$DATA/mwg_pcp_gmst.esp', default_gmsts='$ROOT/gdextension_lua/third_party/openmw/apps/opencs/model/world/defaultgmsts.cpp')")
    (cd "$ROOT/converter" && $PY -m mwconv convert --data "$DATA" --archive "$DATA/synth.bsa" \
       --content mwg_synthtown.esm --content mwg_synthtown_patch.esp --content mwg_actors.esp --content mwg_lua.esp \
       --content mwg_pcp_gmst.esp --cell Synthville --out "$WORK/lua_pcp_out" | grep -E "Gotowe")
    rm -rf "$WORK/lua_pcp_saves"
    run_gd_noleak test_lua_pcp.gd --data="$WORK/lua_pcp_out" --project="$WORK/project_lua_pcp" --saves="$WORK/lua_pcp_saves" \
      --pos=2300,2400,900 --lua-builtin=1 --lua-data="$PCP" --lua-scripts="$PCP/PotentialCharacterProgression.omwscripts"
    # wiele modów naraz: PCP + MTA + mody testowe A/B/C (komunikacja, izolacja błędów, zapis)
    MTA_M="${MWGODOT_LUA_MODS:-$HOME/e11mods}/wgrodzicki_dynamic-morag-tong-armor"
    if [[ -d "$MTA_M" ]]; then
      LM="$ROOT/godot/tests/data/lua_multi"
      rm -rf "$WORK/lua_multi_saves"
      run_gd_noleak test_lua_multi.gd --data="$WORK/lua_pcp_out" --project="$WORK/project_lua_multi" --saves="$WORK/lua_multi_saves" \
        --pos=2300,2400,900 --lua-builtin=1 "--lua-data=$LM/moda;$LM/modb;$LM/modc;$MTA_M;$PCP" \
        "--lua-scripts=$LM/moda/mwgma.omwscripts;$LM/modb/mwgmb.omwscripts;$LM/modc/mwgmc.omwscripts;$MTA_M/dynamic_morag_tong_armor.omwscripts;$PCP/PotentialCharacterProgression.omwscripts"
    else
      echo "(test_lua_multi pominięty – brak moda MTA w $MTA_M)"
    fi
    if [[ -n "${OMW:-}" && -x "$OMW/openmw-0.52.0-Linux-64Bit/openmw.x86_64" ]] && command -v Xvfb >/dev/null; then
      # PCP w OpenMW 0.52 i w porcie: ustawienia, rozwój postaci, okno awansu, zakończenie menu, zdrowie/śmierć
      if MODS="$(dirname "$(dirname "$PCP")")" GODOT="$GODOT" $PY "$ROOT/tools/lua_compare.py" all --work "$WORK/lua_compare_pcp" \
           --case pcp --omw "$OMW" --display 85 --openmw-src "$ROOT/gdextension_lua/third_party/openmw" \
           > "$WORK/lua_compare_pcp.log" 2>&1; then
        pass "lua_compare pcp (OpenMW 0.52 = OpenMWGodot)"
      else
        tail -40 "$WORK/lua_compare_pcp.log"; echo "BŁĄD: lua_compare pcp"
        [[ $KEEP_GOING -eq 1 ]] || exit 1
        FAILED+=("lua_compare_pcp"); fi
    fi
  else
    echo "POMINIĘTO: test_lua_pcp.gd (brak klonu Qlonever/pcp-openmw w MWGODOT_LUA_MODS)"
  fi
  # mody Lua (MIT, poza repozytorium): MWGODOT_LUA_MODS=katalog z klonami (np. wgrodzicki_dynamic-morag-tong-armor)
  MTA="${MWGODOT_LUA_MODS:-$HOME/e11mods}/wgrodzicki_dynamic-morag-tong-armor"
  if [[ -f "$MTA/dynamic_morag_tong_armor.omwscripts" ]]; then
    rm -rf "$WORK/lua_mta_saves"
    run_gd test_lua_mta.gd --data="$WORK/lua_out" --project="$WORK/project_lua_mta" --saves="$WORK/lua_mta_saves" \
      --pos=2300,2400,900 --lua-data="$MTA" --lua-scripts="$MTA/dynamic_morag_tong_armor.omwscripts"
    # porównanie z oryginalnym OpenMW 0.52 (wydanie Linux, Xvfb): OMW=katalog z openmw-0.52.0-Linux-64Bit
    if [[ -n "${OMW:-}" && -x "$OMW/openmw-0.52.0-Linux-64Bit/openmw.x86_64" ]] && command -v Xvfb >/dev/null; then
      if MODS="$(dirname "$MTA")" GODOT="$GODOT" $PY "$ROOT/tools/lua_compare.py" all --work "$WORK/lua_compare" \
           --case mta_equipment --omw "$OMW" --openmw-src "$ROOT/gdextension_lua/third_party/openmw" \
           > "$WORK/lua_compare.log" 2>&1; then
        pass "lua_compare mta_equipment (OpenMW 0.52 = OpenMWGodot)"
      else
        tail -40 "$WORK/lua_compare.log"; echo "BŁĄD: lua_compare mta_equipment"
        [[ $KEEP_GOING -eq 1 ]] || exit 1
        FAILED+=("lua_compare"); fi
    else
      echo "(OMW nieustawione – pominięto porównanie Lua z OpenMW)"
    fi
  else
    echo "(Dynamic Morag Tong Armor niedostępny – pominięto test moda; MWGODOT_LUA_MODS)"
  fi
else
  echo "(GDExtension mw_lua niezbudowane – pominięto testy Lua; bash tools/build_mw_lua.sh)"
fi

if [[ $RENDER == 1 ]]; then
  step "7. Zrzuty ekranu"
  XV=""; command -v xvfb-run >/dev/null && [[ -z "${DISPLAY:-}" ]] && XV="xvfb-run -a -s '-screen 0 1280x720x24'"
  eval $XV "$GODOT" --path "$ROOT/godot" --rendering-driver opengl3 -s res://tests/render_shot.gd -- \
    --data="$OUT" --out="$WORK/shot_models.png" --mode=models 2>/dev/null | grep SHOT || true
  eval $XV "$GODOT" --path "$ROOT/godot" --rendering-driver opengl3 -s res://tests/render_shot.gd -- \
    --data="$OUT" --project="$PROJ" --out="$WORK/shot_world.png" --mode=world --cam=40,60,-60 --look=117,10,-117 2>/dev/null | grep SHOT || true
  eval $XV "$GODOT" --path "$ROOT/godot" --rendering-driver opengl3 -s res://tests/render_shot.gd -- \
    --data="$OUT" --out="$WORK/shot_effects.png" --mode=effects 2>/dev/null | grep SHOT || true
  # ekran ładowania rysowany w klatkach force_draw (wymaga wyświetlacza – odczyt obrazu)
  eval $XV "$GODOT" --path "$ROOT/godot" -s res://tests/test_loading_render.gd -- --data="$WORK/actors_out" \
    --project="$WORK/project_loading_render" --pos=2300,2400,900 --scripts=0 > "$WORK/loading_render.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/loading_render.log" | head; echo "test_loading_render: BŁĄD"; exit 1; }
  grep RESULT "$WORK/loading_render.log"; pass "test_loading_render.gd"
  # model pierwszej osoby przed ścianą i z własnym FOV (Z_CLIP_SCALE, fov_override) – Vulkan/Forward+
  eval $XV "$GODOT" --path "$ROOT/godot" -s res://tests/render_first_person.gd > "$WORK/render_first_person.log" 2>&1 \
    || { grep -E "RESULT|ERROR" "$WORK/render_first_person.log" | head; echo "render_first_person: BŁĄD"; exit 1; }
  grep RESULT "$WORK/render_first_person.log"; pass "render_first_person.gd"
  # błysk słońca bez testu głębi i odblask addytywny (Sun::createSunFlash, createSunGlare)
  eval $XV "$GODOT" --path "$ROOT/godot" -s res://tests/render_sunglare.gd > "$WORK/render_sunglare.log" 2>&1 \
    || { grep -E "RESULT|ERROR" "$WORK/render_sunglare.log" | head; echo "render_sunglare: BŁĄD"; exit 1; }
  grep RESULT "$WORK/render_sunglare.log"; pass "render_sunglare.gd"
  # kręgi aktora i deszczu w shaderze wody (RipplesSurface, rain_ripples.glsl)
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 320x320 -s res://tests/render_ripples.gd > "$WORK/render_ripples.log" 2>&1 \
    || { grep -E "RESULT|ERROR" "$WORK/render_ripples.log" | head; echo "render_ripples: BŁĄD"; exit 1; }
  grep RESULT "$WORK/render_ripples.log"; pass "render_ripples.gd"
  # woda nad terenem w tej samej płaszczyźnie (migotanie kałuż) – test głębokości z renderowaniem
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 480x270 -s res://tests/test_water_coplanar.gd \
    > "$WORK/water_coplanar.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/water_coplanar.log" | head; echo "test_water_coplanar: BŁĄD"; exit 1; }
  grep RESULT "$WORK/water_coplanar.log"; pass "test_water_coplanar.gd"
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 400x400 -s res://tests/test_moons_render.gd \
    > "$WORK/moons_render.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/moons_render.log" | head; echo "test_moons_render: BŁĄD"; exit 1; }
  grep RESULT "$WORK/moons_render.log"; pass "test_moons_render.gd"
  # mgła jak fog.glsl OpenMW (efekt kompozytora): mieszanie w gamma, osiowa/radialna, liniowa/wykładnicza
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 256x256 -s res://tests/render_fog.gd \
    > "$WORK/fog_render.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/fog_render.log" | head; echo "render_fog: BŁĄD"; exit 1; }
  grep RESULT "$WORK/fog_render.log"; pass "render_fog.gd"
  # to samo przy rysowaniu w osobnym wątku (ustawienie render_thread): wynik testu, żadnych wywołań RenderingDevice
  # spoza wątku rysowania, czyste zamknięcie (mw_platform: render_thread_exit_fix)
  if ls "$ROOT/godot/bin/"libmw_platform* >/dev/null 2>&1; then
    eval $XV "$GODOT" --path "$ROOT/godot" --rendering-driver vulkan --render-thread separate --resolution 256x256 \
      -s res://tests/render_fog.gd > "$WORK/fog_render_mt.log" 2>&1 \
      && ! grep -q "called from the render thread" "$WORK/fog_render_mt.log" \
      || { grep -E "FAIL|ERROR" "$WORK/fog_render_mt.log" | head; echo "render_fog (osobny wątek): BŁĄD"; exit 1; }
    grep RESULT "$WORK/fog_render_mt.log"; pass "render_fog.gd (osobny wątek rysowania)"
  fi
  # nocne niebo z kopuły OpenMW (sky_night_0x.nif): wypiekanie do mapy sześciennej, alfa wierzchołków, obrót
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 256x256 -s res://tests/render_night_sky.gd \
    > "$WORK/night_sky_render.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/night_sky_render.log" | head; echo "render_night_sky: BŁĄD"; exit 1; }
  grep RESULT "$WORK/night_sky_render.log"; pass "render_night_sky.gd"
  # oświetlenie jak OpenMW 0.52 (MWLit): wzór objects.vert/frag w przestrzeni gamma, światła punktowe, warianty
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 128x128 -s res://tests/render_lit.gd \
    > "$WORK/lit_render.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/lit_render.log" | head; echo "render_lit: BŁĄD"; exit 1; }
  grep RESULT "$WORK/lit_render.log" | cut -c1-300; pass "render_lit.gd"
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 128x128 -s res://tests/render_lit.gd -- --gamma \
    > "$WORK/lit_render_gamma.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/lit_render_gamma.log" | head; echo "render_lit --gamma: BŁĄD"; exit 1; }
  grep RESULT "$WORK/lit_render_gamma.log" | cut -c1-300; pass "render_lit.gd --gamma"
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 640x360 -s res://tests/render_grass.gd \
    > "$WORK/grass_render.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/grass_render.log" | head; echo "render_grass: BŁĄD"; exit 1; }
  grep RESULT "$WORK/grass_render.log" | cut -c1-300; pass "render_grass.gd"
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 128x128 -s res://tests/render_gamma.gd \
    > "$WORK/gamma_render.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/gamma_render.log" | head; echo "render_gamma: BŁĄD"; exit 1; }
  grep RESULT "$WORK/gamma_render.log" | cut -c1-400; pass "render_gamma.gd"
  # renderer Compatibility (bez RenderingDevice): bufor gamma bez tablicy korekcji wyjścia
  eval $XV "$GODOT" --path "$ROOT/godot" --rendering-method gl_compatibility --resolution 128x128 \
    -s res://tests/render_gamma.gd > "$WORK/gamma_render_compat.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/gamma_render_compat.log" | head; echo "render_gamma (Compatibility): BŁĄD"; exit 1; }
  grep RESULT "$WORK/gamma_render_compat.log" | cut -c1-400; pass "render_gamma.gd (Compatibility)"
  # Compatibility: oświetlenie MWLit, ciemne wartości (mw_display – odwrócenie przybliżeń sRGB scene.glsl), mgła
  eval $XV "$GODOT" --path "$ROOT/godot" --rendering-method gl_compatibility --resolution 128x128 \
    -s res://tests/render_lit.gd -- --gamma > "$WORK/lit_render_compat.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/lit_render_compat.log" | head; echo "render_lit (Compatibility): BŁĄD"; exit 1; }
  grep RESULT "$WORK/lit_render_compat.log" | cut -c1-300; pass "render_lit.gd --gamma (Compatibility)"
  # bufor sceny w wartościach gamma (MWGamma – tryb gry „openmw”): te same testy renderowania co w buforze liniowym
  for gt in "render_fog 256x256" "render_water_gamma 128x128" "render_ripples 320x320" "test_moons_render 400x400" \
      "render_night_sky 256x256" "render_sunglare 640x480"; do
    set -- $gt
    eval $XV "$GODOT" --path "$ROOT/godot" --resolution "$2" -s "res://tests/$1.gd" -- --gamma > "$WORK/$1_gamma.log" 2>&1 \
      || { grep -E "FAIL|ERROR" "$WORK/$1_gamma.log" | head; echo "$1 --gamma: BŁĄD"; exit 1; }
    grep RESULT "$WORK/$1_gamma.log" | cut -c1-300; pass "$1.gd --gamma"
  done
  eval $XV "$GODOT" --path "$ROOT/godot" --resolution 128x128 -s res://tests/render_water_gamma.gd \
    > "$WORK/water_gamma_render.log" 2>&1 \
    || { grep -E "FAIL|ERROR" "$WORK/water_gamma_render.log" | head; echo "render_water_gamma: BŁĄD"; exit 1; }
  grep RESULT "$WORK/water_gamma_render.log" | cut -c1-300; pass "render_water_gamma.gd"
  (cd "$ROOT/launcher" && QT_QPA_PLATFORM=offscreen $PY tools/screenshots.py "$WORK" >/dev/null 2>&1 && echo "SHOT launcher (Qt)") || true
fi
# błędy skryptu w dowolnym teście (test może przejść mimo błędu poza sprawdzanym miejscem – np. pętla gry)
if grep -l "SCRIPT ERROR" "$WORK"/*.log 2>/dev/null | head -5 | grep -q .; then
  for f in $(grep -l "SCRIPT ERROR" "$WORK"/*.log); do
    echo "BŁĄD: błędy skryptu w $(basename "$f"):"; grep -m2 -A2 "SCRIPT ERROR" "$f"
  done
  FAILED+=("script_errors")
  [[ $KEEP_GOING -eq 1 ]] || exit 1
fi
# fizyka nie może czekać na pulę zadań Jolt (wypieki nawigacji zajmujące wszystkie wątki puli – mw_navmesh.max_running)
if grep -l "Jolt Physics job system exceeded" "$WORK"/*.log 2>/dev/null | head -5 | grep -q .; then
  echo "BŁĄD: ostrzeżenie Jolt o wyczerpaniu puli zadań w: $(grep -l "Jolt Physics job system exceeded" "$WORK"/*.log | xargs -n1 basename | tr '\n' ' ')"
  FAILED+=("jolt_job_pool")
  [[ $KEEP_GOING -eq 1 ]] || exit 1
fi
if [[ ${#FAILED[@]} -gt 0 ]]; then
  echo -e "\n\e[31mNIEZALICZONE (${#FAILED[@]}): ${FAILED[*]}\e[0m  (wyniki: $WORK)"; exit 1
fi
echo -e "\n\e[32mWSZYSTKIE TESTY ZALICZONE\e[0m  (wyniki: $WORK)"
