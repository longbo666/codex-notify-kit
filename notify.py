#!/usr/bin/env python3
import base64
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path


def trunc(text: str, limit: int) -> str:
    """Truncate at a word boundary and add ellipsis when needed."""
    if len(text) <= limit:
        return text
    cut = max(0, limit - 3)
    head = text[:cut]
    head = re.sub(r"\s+\S*$", "", head)
    if not head:
        head = text[:cut]
    return f"{head}..."


def title_from_request(inputs: list[str]) -> str:
    """Use the 'My request for Codex' block as title, else fall back."""
    block = "\n".join(inputs or [])
    lines = block.splitlines()
    capture = False
    picked: list[str] = []
    for line in lines:
        if capture:
            picked.append(line)
        if line.startswith("## My request for Codex:"):
            capture = True
            picked.append(line.replace("## My request for Codex:", "", 1).strip())
    title = " ".join(" ".join(picked).split()).strip()
    return trunc(title or "Codex chat", 120)


def body_from_assistant(text: str) -> str:
    """Prefer Markdown bullets; otherwise condense to one line."""
    bullets: list[str] = []
    for line in text.splitlines():
        if re.match(r"^\s*[-*]\s+", line):
            bullets.append("- " + re.sub(r"^\s*[-*]\s+", "", line))
    if bullets:
        return "\n".join(trunc(b, 80) for b in bullets)
    one_line = " ".join(text.split()).strip()
    return trunc(one_line or "(no assistant message)", 220)


def pick_sound(title: str, message: str) -> str | None:
    """Pick a sound file based on env overrides or system defaults."""
    custom = os.getenv("CODEX_NOTIFY_SOUND")
    if custom and Path(custom).is_file():
        return custom

    candidates: list[str] = []
    sound_dir = os.getenv("CODEX_NOTIFY_SOUND_DIR")
    if sound_dir:
        p = Path(sound_dir)
        if p.is_dir():
            for item in p.iterdir():
                if item.suffix.lower() in {".aiff", ".wav", ".mp3", ".m4a"}:
                    candidates.append(str(item))

    if not candidates:
        sys_dir = Path("/System/Library/Sounds")
        if sys_dir.is_dir():
            for item in sys_dir.iterdir():
                if item.suffix.lower() in {".aiff", ".wav"}:
                    candidates.append(str(item))

    if not candidates:
        return None

    digest = hashlib.sha256(f"{title}\n{message}".encode("utf-8")).digest()
    idx = digest[0] % len(candidates)
    return candidates[idx]


def notify(title: str, message: str) -> None:
    """Send a macOS notification via terminal-notifier or Swift, plus speech."""
    # Fast path: terminal-notifier (Homebrew)
    used_toast = False
    tn = shutil.which("terminal-notifier")
    if tn:
        try:
            cmd = [tn, "-title", title, "-message", message]
            sender = os.getenv("CODEX_NOTIFY_SENDER", "com.apple.Terminal")
            if sender:
                cmd += ["-sender", sender]
            result = subprocess.run(
                cmd,
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            used_toast = (result.returncode == 0)
        except Exception:
            pass

    # Speak a short line (primary audible signal).
    voice_line = f"Codex turn complete: {trunc(message, 60)}"
    say_bin = shutil.which("say")
    if say_bin:
        try:
            subprocess.run(
                [say_bin, voice_line],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except Exception:
            pass

    if used_toast:
        return

    # Fallback: Swift UserNotifications (no extra deps).
    cache_dir = Path.cwd() / ".swift-notify-cache"
    title_b64 = base64.b64encode(title.encode("utf-8")).decode("ascii")
    message_b64 = base64.b64encode(message.encode("utf-8")).decode("ascii")
    try:
        cache_dir.mkdir(parents=True, exist_ok=True)
        swift = f"""
import Foundation
import UserNotifications

func decode(_ b64: String) -> String {{
    guard let data = Data(base64Encoded: b64),
          let str = String(data: data, encoding: .utf8) else {{ return "" }}
    return str
}}

let center = UNUserNotificationCenter.current()
let sem = DispatchSemaphore(value: 0)

center.getNotificationSettings {{ settings in
    switch settings.authorizationStatus {{
    case .notDetermined:
        center.requestAuthorization(options: [.alert, .sound]) {{ granted, _ in
            if granted {{
                let content = UNMutableNotificationContent()
                content.title = decode("{title_b64}")
                content.body = decode("{message_b64}")
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
                let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
                center.add(request) {{ _ in sem.signal() }}
            }} else {{
                sem.signal()
            }}
        }}
    case .authorized, .provisional, .ephemeral:
        let content = UNMutableNotificationContent()
        content.title = decode("{title_b64}")
        content.body = decode("{message_b64}")
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
        center.add(request) {{ _ in sem.signal() }}
    default:
        sem.signal()
    }}
}}

_ = sem.wait(timeout: .now() + 3)
RunLoop.main.run(until: Date().addingTimeInterval(3))
"""
        subprocess.run(
            ["swift", "-module-cache-path", str(cache_dir), "-"],
            input=swift.encode(),
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except Exception:
        pass


def main() -> int:
    if len(sys.argv) < 2:
        return 0

    try:
        payload = json.loads(sys.argv[1])
    except json.JSONDecodeError:
        return 0

    if payload.get("type") != "agent-turn-complete":
        return 0

    assistant = (
        payload.get("last-assistant-message")
        or payload.get("last_assistant_message")
        or ""
    )
    title = title_from_request(payload.get("input-messages") or [])
    message = body_from_assistant(assistant)

    notify(title, message)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
