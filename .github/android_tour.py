"""Walks through the app on an Android phone (a real one, or an emulator) with adb.

    python .github/android_tour.py emulator.apk shots

The server must be running with its sample data. The walk is what a new person
does: opens the app while it cannot see the server, lets it look for the server
on the network, signs in as a sample captain, books a pitch and pays, writes a
message, opens a shared link, and starts the app again.

Saves a picture of every step. Fails when a step fails or the app reports an
error in the phone's log.
"""

import json
import os
import re
import subprocess
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

APP = "ly.ajdabiyaplay.app"
SCREEN = f"{APP}/com.example.ajdabiya_play.MainActivity"
WALL = ["-p", "tcp", "--dport", "8000", "-j", "DROP"]

shots = Path("shots")
count = 0


def adb(*args, check=True, wait=60):
    try:
        done = subprocess.run(["adb", *args], capture_output=True, timeout=wait, check=False)
    except subprocess.TimeoutExpired:
        raise SystemExit(f"The phone stopped answering at: adb {' '.join(args)}") from None
    if check and done.returncode:
        raise SystemExit(f"adb {' '.join(args)}\n{done.stdout.decode()}{done.stderr.decode()}")
    return done.stdout


def shell(*args, check=True):
    return adb("shell", *args, check=check).decode(errors="replace")


# ------------------------------------------------------------- the screen ----


class Thing:
    """Something on the screen that has words, or a box to write in."""

    def __init__(self, node):
        self.words = "\n".join(filter(None, (node.get("text"), node.get("content-desc"), node.get("hint"))))
        # The invisible marks that keep numbers in order are not words.
        self.words = re.sub("[\u200e\u200f\u2066-\u2069]", "", self.words)
        left, top, right, bottom = map(int, re.findall(r"-?\d+", node.get("bounds")))
        self.x, self.y = (left + right) // 2, (top + bottom) // 2
        self.size = max(right - left, 0) * max(bottom - top, 0)
        self.works = node.get("clickable") == "true" and node.get("enabled") == "true"
        self.box = "EditText" in node.get("class", "")


def look():
    for _ in range(8):
        shell("uiautomator dump /sdcard/screen.xml", check=False)
        text = shell("cat /sdcard/screen.xml", check=False)
        try:
            tree = ET.fromstring(text[text.index("<") :])
        except (ValueError, ET.ParseError):
            time.sleep(1.5)  # still moving
            continue
        return [t for t in map(Thing, tree.iter("node")) if (t.words or t.box) and t.size]
    return []


def match(things, words, low):
    """What says exactly these words, or else contains them. The smallest wins."""
    if low:  # only the bar at the bottom
        things = [t for t in things if t.y > 2000]
    exact = [t for t in things if words in t.words.split("\n")]
    return sorted(exact or [t for t in things if words in t.words], key=lambda t: t.size)


def find(words, wait=25, low=False):
    end = time.time() + wait
    while True:
        things = look()
        if hits := match(things, words, low):
            return hits[0]
        if time.time() > end:
            picture("not-found")
            raise SystemExit(f"Not on the screen: {words}\nThere is: {[t.words[:50] for t in things]}")
        time.sleep(1)


def touch(thing, rest=1.5):
    shell("input", "tap", str(thing.x), str(thing.y))
    time.sleep(rest)


def tap(words, wait=25, low=False, rest=1.5):
    touch(find(words, wait, low), rest)


def picture(name):
    global count
    count += 1
    (shots / f"{count:02d}-{name}.png").write_bytes(adb("exec-out", "screencap", "-p"))
    print(f"{count:2d} {name}", flush=True)


def back():
    shell("input", "keyevent", "BACK")
    time.sleep(1.5)


def to_the_bar():
    """Back until the bar with the five tabs is there."""
    for _ in range(5):
        if match(look(), "حسابي", low=True):
            return
        back()
    raise SystemExit("The bar at the bottom did not come back")


# --------------------------------------------------------------- the walk ----


def wall(up):
    """Hides the server from the phone, the way another network would."""
    subprocess.run(["sudo", "iptables", "-I" if up else "-D", "INPUT", *WALL], check=True)


def wait_for_wifi():
    for _ in range(60):
        if "inet " in shell("ip -4 addr show wlan0", check=False):
            time.sleep(3)
            return
        time.sleep(1)
    raise SystemExit("The phone did not join its Wi-Fi")


def open_app():
    # FLUTTER_FLAGS works in debug and profile builds only.
    shell("am", "start", "-W", "-n", SCREEN, *os.environ.get("FLUTTER_FLAGS", "").split())


def meet_the_server():
    wait_for_wifi()
    wall(up=True)
    try:
        open_app()
        find("أين الخادم؟", wait=90)
        picture("no-server-yet")
        tap("ابحث عن الخادم")
        picture("server-sheet")
    finally:
        wall(up=False)
    tap("ابحث عنه في هذه الشبكة", rest=0)
    find("اختر حساباً تجريبياً", wait=30)
    picture("found-it")


def sign_in():
    tap("اختر حساباً تجريبياً")
    tap("يوسف المبروك")
    find("العب", wait=40, low=True)
    time.sleep(3)
    picture("home")


def book_a_pitch():
    tap("العب", low=True)
    find("أرينا أجدابيا المغطاة")
    picture("pitches")
    tap("أرينا أجدابيا المغطاة", rest=2.5)
    picture("pitch")
    tap("احجز الآن", rest=2.5)
    picture("times")
    days = [t for t in look() if t.works and re.match(r"\S+ \d+ \S+( \d{4})?\n", t.words)]
    touch(days[2], rest=2)  # the day after tomorrow has free hours
    hours = [t for t in look() if t.works and re.match(r"\d+:00 [صم]", t.words)]
    touch(hours[len(hours) // 2], rest=1)
    picture("time-chosen")
    tap("تابع", rest=3)
    find("ادفع وأكّد")
    picture("payment")
    tap("ادفع وأكّد", rest=3)
    find("تم تأكيد حجزك")
    picture("booked")
    tap("إغلاق")
    to_the_bar()


def keyboard_is_open():
    return "mInputShown=true" in shell("dumpsys", "input_method", check=False)


def write_a_message():
    tap("الرسائل", low=True, rest=2.5)
    picture("messages")
    tap("نسور أجدابيا", rest=2.5)
    find("أرسل كرة")
    for _ in range(3):
        box = [t for t in look() if t.box][-1]
        # Android 13 reports places on the screen a little too high.
        shell("input", "tap", str(box.x), str(box.y + 30))
        time.sleep(2.5)
        if keyboard_is_open():
            break
    else:
        picture("no-keyboard")
        raise SystemExit("The keyboard does not open in a chat")
    shell("input", "text", "Salam%sfrom%sAndroid")
    time.sleep(1)
    picture("writing")
    tap("إرسال", rest=2)
    find("Salam from Android")
    picture("sent")
    if keyboard_is_open():
        back()
    to_the_bar()


def follow_a_link():
    answer = urllib.request.urlopen("http://127.0.0.1:8000/api/v1/venues/")
    venue = json.load(answer)["venues"][0]
    shell("am", "start", "-a", "android.intent.action.VIEW", "-d", f"ajdabiyaplay://open/v/{venue['id']}")
    find("ساعات العمل")
    picture("shared-link")
    back()
    to_the_bar()


def start_again():
    shell("am", "force-stop", APP)
    open_app()
    find("العب", wait=60, low=True)
    time.sleep(3)
    tap("حسابي", low=True, rest=2.5)
    picture("still-signed-in")


# About the emulator, not the app: its graphics report "Success" as an error,
# and now and then its clock gives a picture an earlier time than the last one.
HARMLESS = re.compile("EGL Error: Success|Reported frame time is older than the last one")


def trouble(log):
    lines = log.read_text(errors="replace").splitlines()
    bad = re.compile(rf"E/flutter|FATAL EXCEPTION|ANR in {APP}")
    return [n for n in lines if bad.search(n) and not HARMLESS.search(n)][:60]


if __name__ == "__main__":
    shots = Path(sys.argv[2])
    shots.mkdir(parents=True, exist_ok=True)
    adb("install", "-r", sys.argv[1], wait=180)
    shell("settings", "put", "global", "window_animation_scale", "0")
    adb("logcat", "-c")
    log = shots / "phone.log"
    with log.open("wb") as file:
        listening = subprocess.Popen(["adb", "logcat", "-v", "brief"], stdout=file)
        try:
            for step in (meet_the_server, sign_in, book_a_pitch, write_a_message, follow_a_link, start_again):
                step()
        finally:
            time.sleep(1)
            listening.kill()
            problems = trouble(log)
            print("\n".join(problems) or "No errors in the phone's log.")
    sys.exit(bool(problems))
