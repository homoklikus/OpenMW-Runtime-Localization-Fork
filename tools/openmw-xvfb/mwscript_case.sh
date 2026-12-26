#!/bin/bash
# mwscript_case.sh PRZYPADEK.json ETAP [ekran] – jeden etap porównania MWScript (dzielone na krótkie wywołania):
#   compile | omw | omw-base | godot | godot-base | diff | all | stats
# SEED=N – ziarno losowania obu silników (OpenMW --random-seed, port --seed); etap stats: RUNS przebiegów (domyślnie 8)
# z ziarnami 1…RUNS, jeden powtórzony z ziarnem 1 i porównanie statystyczne (tools/compare_stats.py)
# BASE – konwersja bazowa, gdy DATA to nakładka profilu z modami; CFG – katalog openmw.cfg z tymi modami
# MWS_COMPILE=1 – skrypty portu od razu przetłumaczone na GDScript (0 – tylko interpreter)
# Zmienne: OMW=/tmp/omwx  DATA=/tmp/s9_out  GODOT=…/Godot_v4.8-stable_linux.x86_64  OUT=/tmp/mwcmp
set -euo pipefail
CASE="$1"; STEP="$2"; DISP="${3:-71}"
HERE="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$HERE/../.." && pwd)"
OMW="${OMW:-/tmp/omwx}"; DATA="${DATA:-/tmp/s9_out}"; OUT="${OUT:-/tmp/mwcmp}"
GODOT="${GODOT:-$REPO/Godot_v4.8-stable_linux.x86_64}"
N="$(basename "$CASE" .json)"; mkdir -p "$OUT"
PY=(python3 "$HERE/mwscript_compare.py")
case "$STEP" in
  compile)
    "${PY[@]}" compile --case "$CASE" --out "$OUT/$N.c.json"
    "${PY[@]}" compile --case "$CASE" --baseline --out "$OUT/$N.base.c.json" ;;
  omw|omw-base)
    C="$OUT/$N.c.json"; S="$OUT/$N.omw.json"; [ "$STEP" = omw-base ] && { C="$OUT/$N.base.c.json"; S="$OUT/$N.base.omw.json"; }
    rm -f "/tmp/.X$DISP-lock"
    "${PY[@]}" openmw --case "$C" --omw "$OMW" --cfg "${CFG:-$OMW/cfg/openmw}" --work "$OUT/work_${N}_$STEP" --display "$DISP" \
      --timeout 150 --out "$S" ${SEED:+--seed "$SEED"} ;;
  godot|godot-base)
    C="$OUT/$N.c.json"; S="$OUT/$N.gd.json"; [ "$STEP" = godot-base ] && { C="$OUT/$N.base.c.json"; S="$OUT/$N.base.gd.json"; }
    CELL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("cell","Seyda Neen"))' "$C")"
    INT="$(python3 -c 'import json,sys; print(1 if json.load(open(sys.argv[1])).get("interior") else 0)' "$C")"
    WHERE=(--start="$CELL"); [ "$INT" = 1 ] && WHERE=(--cell="$CELL")
    "$GODOT" --headless --path "$REPO/godot" -s res://tests/probe_mwscript.gd -- --data="$DATA" ${BASE:+--base="$BASE"} \
      --project="$OUT/proj_$N" "${WHERE[@]}" --case="$C" --out="$S" ${SEED:+--seed="$SEED"} \
      ${MWS_COMPILE:+--mws-compile="$MWS_COMPILE"} 2>&1 | grep -E "^RESULT|^MWDBG|MWGODOT_SCRIPT|SCRIPT ERROR|Parse Error" || true
    test -s "$S" ;;
  godot-ui)
    # porównania wizualne: Godot z obrazem (Xvfb, renderer zgodności) w rozdzielczości przypadku, zrzuty do $OUT/shots_$N/godot
    C="$OUT/$N.c.json"; S="$OUT/$N.gd.json"
    CELL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("cell","Seyda Neen"))' "$C")"
    INT="$(python3 -c 'import json,sys; print(1 if json.load(open(sys.argv[1])).get("interior") else 0)' "$C")"
    WHERE=(--start="$CELL"); [ "$INT" = 1 ] && WHERE=(--cell="$CELL")
    RES="$(python3 -c 'import json,sys; r=json.load(open(sys.argv[1])).get("resolution",[1280,720]); print("%dx%d" % (r[0], r[1]))' "$C")"
    rm -f "/tmp/.X$DISP-lock" "/tmp/.X11-unix/X$DISP"
    Xvfb ":$DISP" -screen 0 "${RES}x24" +extension GLX -nolisten tcp >/dev/null 2>&1 &
    XP=$!; sleep 2
    # GODOT_RENDERER=forward_plus (domyślny renderer projektu) wymaga Vulkana – na Xvfb np. lavapipe przez
    # VK_ICD_FILENAMES; bez niego gl_compatibility
    DISPLAY=":$DISP" "$GODOT" --rendering-method "${GODOT_RENDERER:-gl_compatibility}" --resolution "$RES" --path "$REPO/godot" \
      -s res://tests/probe_mwscript.gd -- --data="$DATA" --project="$OUT/proj_${N}_ui" "${WHERE[@]}" --case="$C" \
      --out="$S" --shots="$OUT/shots_$N/godot" 2>&1 | grep -E "^RESULT|MWSHOT|SCRIPT ERROR|Parse Error" || true
    kill $XP 2>/dev/null; rm -f "/tmp/.X$DISP-lock" "/tmp/.X11-unix/X$DISP"
    test -s "$S" ;;
  stats)
    "$0" "$CASE" compile; A=(); B=()
    for i in $(seq 1 "${RUNS:-8}") 1; do
      # OpenMW bez migawki (przerwane wczytywanie, zajęty ekran) – ponowienie tego samego ziarna, najwyżej 3 próby
      SEED=$i "$0" "$CASE" omw "$DISP" || { echo "ponowienie ziarna $i"; sleep 5; SEED=$i "$0" "$CASE" omw "$DISP"; } \
        || { echo "ponowienie ziarna $i"; sleep 10; SEED=$i "$0" "$CASE" omw "$DISP"; }
      SEED=$i "$0" "$CASE" godot
      K=$(( ${#A[@]} + 1 )); cp "$OUT/$N.omw.json" "$OUT/$N.omw.$K.json"; cp "$OUT/$N.gd.json" "$OUT/$N.gd.$K.json"
      A+=("$OUT/$N.omw.$K.json"); B+=("$OUT/$N.gd.$K.json")
    done
    L=$(( ${#A[@]} - 1 ))
    mapfile -t IGN < <(python3 -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1])).get("ignore",[])))' "$CASE")
    python3 "$REPO/tools/compare_stats.py" --a "${A[@]:0:$L}" --b "${B[@]:0:$L}" --same-a "${A[0]}" "${A[$L]}" \
      --same-b "${B[0]}" "${B[$L]}" --tol 0.6 --ignore "${IGN[@]}" --out "$OUT/$N.stats.json" ;;
  all)
    "$0" "$CASE" compile && "$0" "$CASE" omw "$DISP" && "$0" "$CASE" omw-base "$((DISP + 1))" \
      && "$0" "$CASE" godot && "$0" "$CASE" godot-base && "$0" "$CASE" diff ;;
  diff)
    "${PY[@]}" diff "$OUT/$N.omw.json" "$OUT/$N.gd.json" --tol 0.6 --base-a "$OUT/$N.base.omw.json" \
      --base-b "$OUT/$N.base.gd.json" --case "$CASE" ;;
esac
