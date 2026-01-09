#!/bin/sh
set -e

CODEX_DIR="$HOME/.codex"
CONFIG="$CODEX_DIR/config.toml"
SCRIPT_DST="$CODEX_DIR/notify.py"

if [ ! -w "$CODEX_DIR" ]; then
  echo "[!] $CODEX_DIR 不可写，请在本机终端运行 ./uninstall.sh（必要时用 sudo）"
  exit 1
fi

if [ -f "$CONFIG" ]; then
  if [ ! -w "$CONFIG" ]; then
    echo "[!] $CONFIG 不可写，请在本机终端运行 ./uninstall.sh（必要时用 sudo）"
    exit 1
  fi
  echo "[+] 清理 $CONFIG 中的 notify 和 [tui] notifications"
  python3 - "$CONFIG" <<'PY'
import sys
from pathlib import Path

cfg_path = Path(sys.argv[1])
text = cfg_path.read_text(encoding="utf-8")
lines = text.splitlines()

out = []
skip_notify = False
in_tui = False
for line in lines:
    stripped = line.strip()
    if stripped.startswith("notify = ["):
        continue
    if stripped.startswith("[") and stripped != "[tui]":
        in_tui = False
    if stripped == "[tui]":
        in_tui = True
        out.append(line)
        continue
    if in_tui and stripped.startswith("notifications"):
        # skip tui notifications line
        continue
    out.append(line)

cfg_path.write_text("\n".join(out) + "\n", encoding="utf-8")
PY
fi

echo "[+] 尝试删除脚本文件（不存在则跳过）"
rm -f "$SCRIPT_DST" "$CODEX_DIR/notify-sound.sh" "$CODEX_DIR/notify.signal" 2>/dev/null || true

echo "[+] 卸载完成。请重启 Codex（关闭后重开）确保配置已生效。"
