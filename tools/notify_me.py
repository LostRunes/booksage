"""Alarm: beeps and says "Claude needs you" until you press Ctrl+Space (anywhere in Windows).

Usage:  python tools/notify_me.py "Run supabase/migrations/001_init.sql in the Supabase SQL editor"
Stdlib only (winsound + ctypes); the voice uses Windows' built-in speech engine.
"""
import ctypes
import subprocess
import sys
import time
import winsound

VK_CONTROL, VK_SPACE = 0x11, 0x20
MAX_MINUTES = 30
user32 = ctypes.windll.user32


def pressed(vk: int) -> bool:
    return bool(user32.GetAsyncKeyState(vk) & 0x8000)


def say(text: str) -> subprocess.Popen:
    ps = (
        "Add-Type -AssemblyName System.Speech;"
        "$s=New-Object System.Speech.Synthesis.SpeechSynthesizer;"
        f"$s.Speak('{text.replace(chr(39), '')}')"
    )
    return subprocess.Popen(["powershell", "-NoProfile", "-Command", ps],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main() -> None:
    task = " ".join(sys.argv[1:]) or "Come back to the Claude Code window."
    print("=" * 60)
    print("  CLAUDE NEEDS YOU")
    print(f"  {task}")
    print("  Press Ctrl+Space to stop the alarm.")
    print("=" * 60, flush=True)

    deadline = time.time() + MAX_MINUTES * 60
    voice = None
    next_ring = 0.0
    while time.time() < deadline:
        if pressed(VK_CONTROL) and pressed(VK_SPACE):
            break
        if time.time() >= next_ring:
            for f in (880, 1175, 1568):
                winsound.Beep(f, 140)
            if voice is None or voice.poll() is not None:
                voice = say("Claude needs you")
            next_ring = time.time() + 6
        time.sleep(0.05)

    if voice and voice.poll() is None:
        voice.kill()
    print("Alarm stopped. Thanks!")


if __name__ == "__main__":
    main()
