#!/bin/sh
set -e

CODEX_DIR="$HOME/.codex"
SRC_DIR=$(cd "$(dirname "$0")" && pwd)
SCRIPT_SRC="$SRC_DIR/notify.py"
SCRIPT_DST="$CODEX_DIR/notify.py"
CONFIG="$CODEX_DIR/config.toml"
BACKUP="$CODEX_DIR/config.toml.bak-$(date +%Y%m%d-%H%M%S)"

SKIP_BREW=0
if [ "${1:-}" = "--skip-brew" ]; then
  SKIP_BREW=1
fi

# 权限检查：只要可写就继续，否则提示用户在本机终端运行
if [ ! -d "$CODEX_DIR" ]; then
  mkdir -p "$CODEX_DIR" 2>/dev/null || {
    echo "[!] 无法写入 $CODEX_DIR，请在本机终端执行 ./install.sh（不要在受限环境）"
    exit 1
  }
fi
if [ ! -w "$CODEX_DIR" ]; then
  echo "[!] $CODEX_DIR 不可写，请在本机终端执行 ./install.sh（必要时用 sudo）"
  exit 1
fi

echo "[+] 创建 $CODEX_DIR（如不存在）"
mkdir -p "$CODEX_DIR"

if command -v terminal-notifier >/dev/null 2>&1; then
  echo "[+] 已检测到 terminal-notifier"
else
  if [ "$SKIP_BREW" -eq 1 ]; then
    echo "[!] 已跳过 terminal-notifier 安装（--skip-brew）"
  else
    if command -v brew >/dev/null 2>&1; then
      echo "[+] 尝试安装 terminal-notifier（可选依赖）"
      brew install terminal-notifier || echo "[!] terminal-notifier 安装失败，可稍后手动安装"
    else
      echo "[!] 未检测到 brew，跳过 terminal-notifier 安装（不影响语音提示）"
    fi
  fi
fi

echo "[+] 复制 notify.py -> $SCRIPT_DST"
cp "$SCRIPT_SRC" "$SCRIPT_DST"
chmod +x "$SCRIPT_DST" || true

if [ -f "$CONFIG" ]; then
  echo "[+] 备份配置到 $BACKUP"
  cp "$CONFIG" "$BACKUP"
else
  echo "[!] 未找到 $CONFIG，创建新文件"
  touch "$CONFIG"
fi

notify_line="notify = [\"python3\", \"${SCRIPT_DST}\"]"
tui_header="[tui]"
tui_notify='notifications = ["agent-turn-complete"]'

echo "[+] 更新 $CONFIG 中的 notify 和 [tui] 设置"
python3 - "$CONFIG" "$notify_line" "$tui_header" "$tui_notify" <<'PY'
import sys
from pathlib import Path

cfg_path = Path(sys.argv[1])
notify_line = sys.argv[2]
tui_header = sys.argv[3]
tui_notify = sys.argv[4]

text = cfg_path.read_text(encoding="utf-8")
lines = text.splitlines()

# 1) 设置 notify 行
out = []
replaced = False
inserted = False
for i, line in enumerate(lines):
    if line.strip().startswith("notify = ["):
        out.append(notify_line)
        replaced = True
    else:
        out.append(line)

if not replaced:
    for idx, line in enumerate(out):
        if line.strip().startswith("["):
            out.insert(idx, notify_line)
            inserted = True
            break
    if not inserted:
        out.append(notify_line)

# 2) 设置 [tui] 和 notifications
lines = out
out = []
in_tui = False
has_notify = False
for i, line in enumerate(lines):
    stripped = line.strip()
    if stripped.startswith("[") and stripped != tui_header:
        if in_tui and not has_notify:
            out.append(tui_notify)
        in_tui = False
    if stripped == tui_header:
        in_tui = True
        has_notify = False
        out.append(line)
        continue
    if in_tui and stripped.startswith("notifications"):
        out.append(tui_notify)
        has_notify = True
        continue
    out.append(line)

if in_tui and not has_notify:
    out.append(tui_notify)

if not any(l.strip() == tui_header for l in out):
    out.append("")
    out.append(tui_header)
    out.append(tui_notify)

cfg_path.write_text("\n".join(out) + "\n", encoding="utf-8")
PY

echo "[+] 完成。请重启 Codex（关闭后重开）并测试一次回合是否有提示音。"
