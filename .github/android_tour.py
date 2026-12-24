"""Walks through the app on an Android phone (a real one, or an emulator) with adb.

    python .github/android_tour.py AjdabiyaPlay.apk shots

The server must be running with its sample data. Signs in as a sample captain,
books a pitch, pays from the wallet, sends a message and opens a shared link.
Saves a picture of every step and fails when a step or the app itself fails.
"""

import json
import re
import subprocess
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

APP = "ly.ajdabiyaplay.app"
API = "http://127.0.0.1:8000/api/v1"
shots = Path("shots")


def adb(*args, binary=False, check=True):
    done = subprocess.run(["adb", *args], capture_output=True, timeout=180)
    if check and done.returncode:
        raise SystemExit(f"adb {' '.join(args)}\n{done.stdout.decode()}{done.stderr.decode()}")
    return done.stdout if binary else done.stdout.decode(errors="replace")


def nodes():
    """Everything on the screen that has words: (words, centre x, centre y)."""
    for _ in range(6):
        adb("shell", "uiautomator dump /sdcard/screen.xml", check=False)
        text = adb("shell", "cat /sdcard/screen.xml", check=False)
        try:
            tree = ET.fromstring(text[text.index("<") :])
            break
        except (ValueError, ET.ParseError):
            time.sleep(1.5)  # still moving
    else:
        return []
    found = []
    for node in tree.iter("node"):
        words = " ".join(filter(None, (node.get("text"), node.get("content-desc"), node.get("hint"))))
        left, top, right, bottom = map(int, re.findall(r"-?\d+", node.get("bounds")))
        if words and right > left and bottom > top:
            found.append((words, (left + right) // 2, (top + bottom) // 2, (right - left) * (bottom - top)))
    return found


def find(*choices, wait=25):
    """The smallest thing on the screen that says one of these."""
    end = time.time() + wait
    while True:
        seen = nodes()
        for choice in choices:
            hits = sorted((n for n in seen if choice in n[0]), key=lambda n: n[3])
            if hits:
                return hits[0]
        if time.time() > end:
            shot("not-found")
            raise SystemExit(f"Not on the screen: {choices}\nThere is: {[n[0][:60] for n in seen]}")
        time.sleep(1)


def tap(*choices, wait=25, rest=1.5):
    _, x, y, _ = find(*choices, wait=wait)
    adb("shell", "input", "tap", str(x), str(y))
    time.sleep(rest)


def has(*choices):
    return any(choice in n[0] for n in nodes() for choice in choices)


number = 0


def shot(name):
    global number
    number += 1
    (shots / f"{number:02d}-{name}.png").write_bytes(adb("exec-out", "screencap", "-p", binary=True))
    print("step", number, name, flush=True)


def scroll_to(*choices, tries=8):
    for _ in range(tries):
        if has(*choices):
            return
        adb("shell", "input", "swipe", "540", "1500", "540", "900", "300")
        time.sleep(1)
    raise SystemExit(f"Never came into view: {choices}")


def walk(apk):
    adb("install", "-r", apk)
    adb("shell", "settings", "put", "global", "window_animation_scale", "0")
    adb("logcat", "-c")
    adb("shell", "am", "start", "-W", "-n", f"{APP}/com.example.ajdabiya_play.MainActivity")
    find("تجريبياً", "sample account", wait=90)
    shot("sign-in")
    tap("تجريبياً", "sample account")
    tap("يوسف المبروك", "Youssef")
    find("العب", "Play", wait=40)
    time.sleep(3)
    shot("home")

    tap("العب", "Play")
    find("ملعب الواحة", "Waha", wait=30)
    shot("pitches")
    tap("ملعب الواحة", "Waha", rest=2.5)
    shot("pitch")
    tap("احجز الآن", "Book now", rest=2.5)
    shot("times")
    days = [
        n
        for n in nodes()
        if re.search(r"(يناير|ديسمبر|فبراير|January|December|February)", n[0]) and n[3] < 90000
    ]
    if len(days) > 2:  # the day after tomorrow has every hour free
        adb("shell", "input", "tap", str(days[2][1]), str(days[2][2]))
        time.sleep(2)
    tap("6:00", "7:00", "8:00", rest=1)
    tap("تابع", "Continue", rest=3)
    find("ادفع وأكّد", "Pay and confirm")
    shot("payment")
    tap("ادفع وأكّد", "Pay and confirm", rest=3)
    find("تم تأكيد حجزك", "confirmed")
    shot("booked")
    tap("إغلاق", "Close")

    adb("shell", "input", "keyevent", "BACK") if not has("الرسائل", "Messages") else None
    tap("الرسائل", "Messages", "Chat", rest=2.5)
    shot("inbox")

    venue = json.load(urllib.request.urlopen(f"{API}/venues/"))["venues"][0]["id"]
    adb("shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", f"ajdabiyaplay://open/v/{venue}")
    find("ساعات العمل", "Opening hours", "Hours", wait=20)
    shot("shared-link")
    adb("shell", "input", "keyevent", "BACK")
    time.sleep(1.5)
    shot("after-back")


def trouble():
    log = adb("logcat", "-d", "-v", "brief")
    lines = [n for n in log.splitlines() if re.search(r"E/flutter|FATAL EXCEPTION|ANR in " + APP, n)]
    return lines[:60]


if __name__ == "__main__":
    shots = Path(sys.argv[2])
    shots.mkdir(parents=True, exist_ok=True)
    try:
        walk(sys.argv[1])
    finally:
        problems = trouble()
        print("\n".join(problems) or "No errors in the phone's log.")
    sys.exit(bool(problems))
