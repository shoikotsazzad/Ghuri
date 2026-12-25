#!/bin/bash
# Runs Claude Code headless in the project folder. When the usage limit is hit,
# it waits about 5 hours and 5 minutes, then resumes from docs/progress.md.
# Stops when every progress item is ticked and this run's session summary ($SUMMARY) exists.
#
# Before each session it waits while another session is still working here (a project file
# changed in the last 15 minutes), so two runs never edit the repo at once.
# Stop it with: kill "$(cat tools/autorun.pid)"

cd "$(dirname "$0")/.." || exit 1
LOG="tools/autorun.log"
WAIT_SECONDS=18300
BUSY_MINUTES=15
# The summary the current brief (tools/prompts/main.txt) writes last.
SUMMARY="docs/session-summary-v2.md"
CLAUDE_BIN="${CLAUDE_BIN:-$(command -v claude || echo "$HOME/.local/bin/claude")}"
echo $$ > tools/autorun.pid

busy() {
  [ -n "$(find src tests tuning docs tools assets CLAUDE.md -type f -mmin -$BUSY_MINUTES \
    -not -name 'autorun.log' -not -name 'autorun.pid' 2>/dev/null | head -1)" ]
}

while true; do
  if [ -f docs/progress.md ] && [ -f "$SUMMARY" ] && ! grep -q "\- \[ \]" docs/progress.md; then
    echo "$(date) Queue complete. Stopping." >> "$LOG"
    rm -f tools/autorun.pid
    exit 0
  fi

  while busy; do
    echo "$(date) Files changed in the last $BUSY_MINUTES minutes: another session is working. Waiting 10 minutes." >> "$LOG"
    sleep 600
  done

  if [ -f docs/progress.md ]; then
    PROMPT=$(cat tools/prompts/resume.txt)
  else
    PROMPT=$(cat tools/prompts/main.txt)
  fi

  echo "$(date) Starting Claude Code session." >> "$LOG"
  OUTPUT=$("$CLAUDE_BIN" -p "$PROMPT" --dangerously-skip-permissions 2>&1)
  echo "$OUTPUT" >> "$LOG"

  if echo "$OUTPUT" | grep -qiE "usage limit|rate limit|limit reached|limit will reset"; then
    echo "$(date) Usage limit hit. Sleeping $WAIT_SECONDS seconds." >> "$LOG"
    sleep "$WAIT_SECONDS"
  else
    echo "$(date) Session ended without a limit. Resuming in 60 seconds." >> "$LOG"
    sleep 60
  fi
done
