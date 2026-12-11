#!/bin/bash
# Headless simulation tests. Runs faster than real time (--fixed-fps), with a
# frame cap so a broken test fails instead of hanging.
# Usage: tests/run_tests.sh [test ...]   (default: all)
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
TESTS=("$@")
[ ${#TESTS[@]} -eq 0 ] && TESTS=(flight line cut ai launch match menus prep local online story)
OUT="$(mktemp -d)"
status=0
# Refresh imports and the global class cache (new class_name scripts).
"$GODOT" --headless --path . --import > "$OUT/import.log" 2>&1
grep -E "ERROR|error" "$OUT/import.log" | head -20
for t in "${TESTS[@]}"; do
  echo "=== test: $t ==="
  "$GODOT" --headless --path . res://tests/test_runner.tscn --fixed-fps 60 --quit-after 120000 \
    -- --test="$t" > "$OUT/$t.log" 2>&1
  rc=$?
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
