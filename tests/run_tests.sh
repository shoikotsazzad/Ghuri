#!/bin/bash
# Headless simulation tests. Runs faster than real time (--fixed-fps).
# Usage: tests/run_tests.sh [test ...]   (default: all)
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
TESTS=("$@")
[ ${#TESTS[@]} -eq 0 ] && TESTS=(flight)
status=0
for t in "${TESTS[@]}"; do
  echo "=== test: $t ==="
  "$GODOT" --headless --path . res://tests/test_runner.tscn --fixed-fps 60 -- --test="$t" 2>&1 \
    | grep -v "^Godot Engine" | grep -v "^$"
  rc=${PIPESTATUS[0]}
  [ "$rc" -ne 0 ] && status=1 && echo "*** $t FAILED (exit $rc)"
done
exit $status
