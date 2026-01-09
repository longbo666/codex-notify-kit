# Codex 声音提示快速安装

一个最小化的安装包，用于给 Codex 加上“每回合结束播报”的声音提示。适合重装机器后快速恢复。

## 原理
- Codex 的 `notify` 钩子会在回合结束时调用外部脚本。
- 本脚本优先尝试 `terminal-notifier`（如果已安装），否则使用系统自带的 `say`，再不行用 `afplay` 播放系统音，最后降级为 Swift 弹窗（macOS 内置，无需额外依赖）。

## 一键安装
```bash
cd /path/to/this/project
./install.sh
```

如果不想自动安装依赖：
```bash
./install.sh --skip-brew
```

脚本会：
1) 把 `notify.py` 复制到 `~/.codex/notify.py`；  
2) 备份 `~/.codex/config.toml` 为 `config.toml.bak`；  
3) 确保 `config.toml` 顶部有 `notify = ["python3", "/Users/你的用户名/.codex/notify.py"]`；  
4) 确保 `[tui]` 下的 `notifications = ["agent-turn-complete"]` 存在。

安装后请重启 Codex（或重新打开 CLI 会话），然后让它完成一次回合，听是否有提示音。

### 依赖安装（可选）
`install.sh` 会在检测到 Homebrew 时自动尝试安装 `terminal-notifier`，用于更稳定的系统通知。
如果没有 Homebrew，会跳过，不影响语音提示。

## 状态检查
```bash
./status.sh
```
会检查 `notify.py`、`config.toml` 和 `terminal-notifier` 是否就绪。

如果需要进一步诊断（会触发一次通知和语音）：
```bash
./status.sh --test
```

## 手动测试
```bash
python3 ~/.codex/notify.py '{"type":"agent-turn-complete","last-assistant-message":"声音测试","input-messages":["测试任务"]}'
```

## 自定义提示音
当前版本默认使用 `say` 语音提示，同时尝试发送系统通知：
- 如果系统里有 `terminal-notifier`，优先用它发通知；
- 最后使用内置 Swift `UserNotifications` 发送系统通知（无需额外依赖）。

提示：若系统通知不弹出，请在 macOS「系统设置 → 通知」里允许 `Terminal`/`swift` 的通知权限。

## 卸载
```bash
./uninstall.sh
```

手动卸载（备用）：
- 删除 `~/.codex/notify.py`；  
- 在 `~/.codex/config.toml` 去掉 `notify = [...]` 和 `[tui] notifications = [...]`。

## 权限提示
- 推荐在本机终端运行安装/卸载脚本；脚本会先检查写权限，写不了会直接提示，不会强行尝试。  
- 如遇权限限制，请在本机终端（非受限环境）重试，或手动编辑/删除相关文件。

## 常见问题
1) 没有通知但有语音  
   - 检查 macOS「系统设置 → 通知」里是否允许 `terminal-notifier` 或 `Terminal` 或 `swift` 通知。  
   - 检查是否开启了“专注模式/勿扰”。  
   - 可指定通知发送者：`export CODEX_NOTIFY_SENDER="com.apple.Terminal"`（或 iTerm2 的 bundle id）。  

2) 没有语音  
   - 确认 `say` 命令可用：`say "test"`。  
   - 确认系统音量和输出设备。  

3) 执行脚本提示权限不足  
   - 在本机终端运行（不要在受限环境），必要时加 `sudo`。
