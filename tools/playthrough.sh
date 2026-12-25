#!/bin/bash
# A scripted playthrough with real input events, the AI flying, nothing saved (docs/bugs.md).
#   single: the main menu, Single Player, Town Rooftop, the walk, the gear check ticked item by
#           item, the launch, the fight, a forced cut and a bike chase, the relaunch, the
#           result screen, Play Again.
#   two:    the main menu, Two Players, Village Field, both players ready, both gear checks,
#           the fight, Player 1's chase, the result for both, Play Again.
# Screenshots every 5 s go to DIR; the console goes to DIR/log.txt, and its errors, warnings
# and leaks are printed at the end.
#
# Usage: tools/playthrough.sh single|two [DIR]
set -u
cd "$(dirname "$0")/.."
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
which=${1:-single}
dir=${2:-/tmp/ghuri_playthrough_$which}
mkdir -p "$dir"
shots=$(seq -s, 5 5 165)
case "$which" in
  single)
    args=(--chase=bike --debug-cut-player=55 --match-seconds=60
      --dev-press=ui_accept@2,ui_accept@3,ui_accept@4,pull@16,pull@16.5,pull@17,pull@17.5,pull@18,pull@19,ui_accept@120
      --quit-at=166) ;;
  two)
    args=(--chase --debug-cut-player=45 --match-seconds=50
      --dev-press=ui_down@2,ui_down@2.3,ui_accept@2.8,ui_right@3.3,ui_accept@3.8,p1_pull@6,p2_pull@6.4,p1_pull@11,p2_pull@11.2,p1_pull@11.4,p2_pull@11.6,p1_pull@11.8,p2_pull@12.0,p1_pull@12.2,p2_pull@12.4,p1_pull@12.6,p2_pull@12.8,p1_pull@13.2,p2_pull@13.6,ui_accept@112
      --quit-at=136) ;;
  *) echo "usage: $0 single|two [DIR]"; exit 2 ;;
esac
"$GODOT" --path . -- --dev-xp=1200 --autopilot --prep "${args[@]}" --screenshot="$shots" \
  --screenshot-dir="$dir" > "$dir/log.txt" 2>&1
echo "Playthrough '$which': screenshots and log in $dir"
if grep -iE "error|warning|leak" "$dir/log.txt"; then
  exit 1
fi
echo "No errors, warnings or leaks."
