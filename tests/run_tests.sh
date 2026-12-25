#!/bin/bash
# Headless simulation tests. Runs faster than real time (--fixed-fps), with a
# frame cap so a broken test fails instead of hanging. The groups don't share anything,
# so several run at once (JOBS, default: two less than the processor cores); each group's
# output is printed whole, in order.
# Usage: [JOBS=n] tests/run_tests.sh [test ...]   (default: all)
# A test can name its frame rate and physics rate: cut@30 runs the cut test at 30 frames a
# second (physics still 60 Hz), cut@60:120 at 60 frames and 120 physics steps a second.
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
TESTS=("$@")
[ ${#TESTS[@]} -eq 0 ] && TESTS=(flight line cut ai launch match menus prep local online story festival audio weather chase workshop kites spools rivalry faces safety social save input storm)
if [ -z "$JOBS" ]; then
  JOBS=$(( $(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4) - 2 ))
  [ "$JOBS" -lt 1 ] && JOBS=1
fi
OUT="$(mktemp -d)"
export OUT
status=0
# Refresh imports and the global class cache (new class_name scripts).
"$GODOT" --headless --path . --import > "$OUT/import.log" 2>&1
grep -E "ERROR|error" "$OUT/import.log" | head -20
printf '%s\n' "${TESTS[@]}" | xargs -P "$JOBS" -I{} bash -c '
  name="${1%%@*}"; fps=60; hz=""
  if [[ "$1" == *@* ]]; then
    rate="${1#*@}"; fps="${rate%%:*}"
    [[ "$rate" == *:* ]] && hz="--physics-hz=${rate#*:}"
  fi
  "$GODOT" --headless --path . res://tests/test_runner.tscn --fixed-fps "$fps" --quit-after 120000 \
    -- --test="$name" $hz > "$OUT/$1.log" 2>&1
  echo $? > "$OUT/$1.rc"' _ {}
for t in "${TESTS[@]}"; do
  echo "=== test: $t ==="
  rc=$(cat "$OUT/$t.rc")
  grep -v "^Godot Engine" "$OUT/$t.log" | grep -v "^$"
  if grep -q "SCRIPT ERROR" "$OUT/$t.log"; then
    status=1
    echo "*** $t had script errors"
  fi
  if [ "$rc" -ne 0 ] || ! grep -q "^RESULT:" "$OUT/$t.log"; then
    status=1
    echo "*** $t FAILED (exit $rc)"
  fi
done
rm -rf "$OUT"
exit $status
