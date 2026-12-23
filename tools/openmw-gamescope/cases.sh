#!/bin/bash
# cases.sh KATALOG_WYNIKÓW RÓWNOLEGLE przypadek.json… – seria porównań mwscript_case.sh (compile, OpenMW, port, diff)
export OUT="$1" H="$(cd "$(dirname "$0")/.." && pwd)/openmw-xvfb/mwscript_case.sh"; P=$2; shift 2; mkdir -p "$OUT"
one() {
  local c="$1" D=$((100 + $2 * 3)) n t=$SECONDS; n=$(basename "$c" .json)
  bash "$H" "$c" compile > "$OUT/$n.log" 2>&1
  for s in "omw $D" "omw-base $((D + 1))" godot godot-base; do
    echo "## $s" >> "$OUT/$n.log"; bash "$H" "$c" $s >> "$OUT/$n.log" 2>&1 || echo "$n: błąd $s" >> "$OUT/_errors.txt"
  done
  bash "$H" "$c" diff > "$OUT/$n.diff.txt" 2>&1
  echo "$n | $(tail -1 "$OUT/$n.diff.txt") | $((SECONDS - t))s" >> "$OUT/_summary.txt"
}
export -f one
i=0; for c in "$@"; do i=$((i + 1)); printf '%s\0%s\0' "$c" $i; done | xargs -0 -n2 -P"$P" bash -c 'one "$0" "$1"'
echo CASES_DONE >> "$OUT/_summary.txt"
