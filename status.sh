#!/bin/sh

CODEX_DIR="$HOME/.codex"
CONFIG="$CODEX_DIR/config.toml"
SCRIPT="$CODEX_DIR/notify.py"
MODE="${1:-}"
SENDER="${CODEX_NOTIFY_SENDER:-com.apple.Terminal}"

echo "Codex notify status"

if [ -f "$SCRIPT" ]; then
  echo "[ok] $SCRIPT exists"
else
  echo "[missing] $SCRIPT"
fi

if [ -f "$CONFIG" ]; then
  if grep -q '^notify = \[' "$CONFIG"; then
    echo "[ok] notify configured in $CONFIG"
  else
    echo "[missing] notify line in $CONFIG"
  fi
  if grep -q '^\[tui\]' "$CONFIG" && grep -q '^notifications = \[' "$CONFIG"; then
    echo "[ok] tui notifications configured"
  else
    echo "[missing] tui notifications"
  fi
else
  echo "[missing] $CONFIG"
fi

if command -v terminal-notifier >/dev/null 2>&1; then
  echo "[ok] terminal-notifier installed"
else
  echo "[missing] terminal-notifier (optional)"
fi

echo "Next steps:"
echo "1) If missing items, run ./install.sh (or ./install.sh --skip-brew)"
echo "2) Restart Codex to apply config changes"

if [ "$MODE" = "--test" ]; then
  echo ""
  echo "Running tests (will trigger notification/voice):"
  if command -v terminal-notifier >/dev/null 2>&1; then
    terminal-notifier -title "Codex" -message "terminal-notifier test" -sender "$SENDER"
    echo "[test] terminal-notifier exit=$?"
  else
    echo "[test] terminal-notifier missing, skipped"
  fi

  if command -v python3 >/dev/null 2>&1 && [ -f "$SCRIPT" ]; then
    python3 "$SCRIPT" '{"type":"agent-turn-complete","last-assistant-message":"status test","input-messages":["status"]}'
    echo "[test] notify.py exit=$?"
  else
    echo "[test] notify.py missing or python3 unavailable"
  fi
fi
