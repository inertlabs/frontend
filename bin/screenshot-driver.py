#!/usr/bin/env python3
"""
Puts Helium on a booted simulator or emulator into the state one marketing screenshot needs, so
bin/grab-screenshots.sh can capture it unattended: signs in, opens the screen by app link, taps and scrolls, sets the
theme and a clean status bar, and applies the shot's data (bin/screenshot-fixtures.py), undone after the capture.

  bin/screenshot-driver.py <device> <udid-or-serial> prepare        Clean status bar, light theme, signed in
  bin/screenshot-driver.py <device> <udid-or-serial> setup <shot>   Before capturing <shot>
  bin/screenshot-driver.py <device> <udid-or-serial> teardown <shot> After capturing <shot>

<device> is iphone, duo, ipad, pixel-phone or pixel-tablet. iOS needs idb (brew install facebook/fb/idb-companion,
fb-idb, which make screenshots installs into .venv); IDB overrides the idb on PATH. Android needs adb.

Elements are found by the text Voice Control users see (Flutter's semantics labels), so recipes survive layout
changes.
"""

import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ElementTree
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
FIXTURES = REPO / "bin/screenshot-fixtures.py"
APP_LINK_HOST = "https://app.heliumedu.com"
IOS_APP_SCHEME = "heliumwidget://open"
OPEN_PROMPT_SECONDS = 2
ANDROID_PACKAGE = "com.heliumedu.heliumapp"
IOS_BUNDLE_ID = "com.heliumedu.heliumapp"
LOCAL_API = "http://localhost:8000"
PLATFORM_API_CONTAINER = "platform-api-1"
PRODUCTION_OAUTH_PROVIDERS = ["google", "apple", "microsoft"]
ELEMENT_TIMEOUT_SECONDS = 30
BOOT_TIMEOUT_SECONDS = 180
SETTINGS_END_DRAGS = 4
SETTLE_SECONDS = 3

PHONES = {"iphone", "duo", "pixel-phone"}
TEXT_FIELD = "<text field>"
# Shown only when the app couldn't load a screen: the error card's button, and the unreachable-API message.
ERROR_SCREEN_LABELS = ["Reload", "Couldn't reach Helium. Check your connection and try again."]


class DriverError(Exception):
    pass


def run(*args, capture=True):
    result = subprocess.run(args, capture_output=capture, text=True)
    if result.returncode != 0:
        raise DriverError(f"{' '.join(args[:4])} … failed: {(result.stderr or result.stdout).strip()[:300]}")
    return result.stdout


def fixtures(*args):
    return run(sys.executable, str(FIXTURES), *args).strip()


def run_dir():
    if "SCREENSHOTS_RUN_DIR" not in os.environ:
        raise DriverError("SCREENSHOTS_RUN_DIR isn't set; make screenshots sets it to the run's directory.")
    return Path(os.environ["SCREENSHOTS_RUN_DIR"])


def info_stand_in_pid():
    return run_dir() / "info-stand-in.pid"


class Element:
    def __init__(self, label, x, y, width, height, checked=False, focused=False):
        self.label = label
        self.checked = checked
        self.focused = focused
        self.center = (x + width / 2, y + height / 2)
        self.frame = (x, y, width, height)


class Device:
    """One booted simulator or emulator; coordinates are in the units its input commands take."""

    def __init__(self, kind, target):
        self.kind = kind
        self.target = target

    @property
    def is_phone(self):
        return self.kind in PHONES

    def find(self, label, timeout=ELEMENT_TIMEOUT_SECONDS):
        deadline = time.time() + timeout
        pattern = re.compile(label) if isinstance(label, re.Pattern) else None
        while True:
            try:
                elements = self.elements()
            except DriverError:
                # A just-booted simulator's accessibility service can take a while to answer.
                elements = []
            # The last match: a dialog's button comes after a title with the same text. iOS also lists what's off
            # screen, with no size, so one on screen comes first.
            matches = [element for element in elements
                       if (pattern and pattern.search(element.label)) or element.label == label]
            if matches:
                return next((element for element in reversed(matches) if element.frame[3] > 0), matches[-1])
            if time.time() > deadline:
                raise DriverError(f"No element labeled {label!r} on the {self.kind}.")
            time.sleep(1)

    def tap_label(self, label, timeout=ELEMENT_TIMEOUT_SECONDS):
        self.tap(*self.find(label, timeout).center)

    def tap_field(self, label, index):
        """A text field: by its label where the platform exposes it, else as the index-th field on screen. The keyboard
        slides in and moves the layout as a field takes focus, so a tap can miss; it's retried until the field has
        focus."""
        deadline = time.time() + ELEMENT_TIMEOUT_SECONDS
        while not (field := self.find(label)).focused:
            if time.time() > deadline:
                raise DriverError(f"Text field {label!r} won't take focus on the {self.kind}.")
            self.tap(*field.center)
            time.sleep(2)

    def has(self, label):
        try:
            self.find(label, timeout=0)
            return True
        except DriverError:
            return False

    def scroll(self, fraction):
        """Drags the screen's middle up by `fraction` of its height, slowly so nothing flings."""
        width, height = self.size()
        start_y = height * 0.7
        self.drag(width / 2, start_y, width / 2, start_y - height * fraction)
        time.sleep(1)


class IosDevice(Device):
    scale = 1

    def __init__(self, kind, target):
        super().__init__(kind, target)
        self.idb = os.environ.get("IDB") or shutil.which("idb")
        if not self.idb:
            raise DriverError("idb not found; brew install facebook/fb/idb-companion; make screenshots installs fb-idb into .venv.")

    def idb_ui(self, *args):
        try:
            return run(self.idb, "ui", *args, "--udid", self.target)
        except DriverError as e:
            if "invalidated" not in str(e):
                raise
            # A companion outlives its simulator's reboot with a dead input connection; a fresh one reconnects.
            self.restart_companion()
            return run(self.idb, "ui", *args, "--udid", self.target)

    def restart_companion(self):
        subprocess.run(["pkill", "-f", f"idb_companion --udid {self.target}"], capture_output=True)
        time.sleep(1)
        subprocess.run([self.idb, "disconnect", self.target], capture_output=True)
        run(self.idb, "connect", self.target)

    def elements(self):
        found = []
        for node in json.loads(self.idb_ui("describe-all", "--json")):
            label = str(node.get("AXLabel") or node.get("AXValue") or "").strip()
            frame = node.get("frame") or {}
            if label and frame:
                checked = str(node.get("AXValue")) == "1"
                focused = "IsEditing" in (node.get("traits") or [])
                for line in {label, label.splitlines()[0]}:
                    found.append(Element(line, frame["x"], frame["y"], frame["width"], frame["height"], checked,
                                         focused))
        return found

    def size(self):
        """The frontmost app's size, the first element idb describes."""
        deadline = time.time() + BOOT_TIMEOUT_SECONDS
        while True:
            try:
                return self.elements()[0].frame[2:]
            except (DriverError, IndexError):
                if time.time() > deadline:
                    raise DriverError(f"The {self.kind}'s accessibility service isn't answering.")
                time.sleep(2)

    def tap(self, x, y):
        self.idb_ui("tap", str(round(x)), str(round(y)))
        time.sleep(0.6)

    def drag(self, x1, y1, x2, y2, seconds=1.5):
        self.idb_ui("swipe", *(str(round(v)) for v in (x1, y1, x2, y2)), "--duration", f"{seconds:.1f}")

    def type(self, text):
        self.idb_ui("text", text)

    def submit(self):
        self.idb_ui("key", "40")

    def dismiss_save_password(self, attempts):
        """Declines iOS's "Save Password?" sheet."""
        for _ in range(attempts):
            if self.tap_system_button("Not Now", self.size(), -40, 0.3, 0.85):
                return
            time.sleep(1)

    def tap_system_button(self, label, size, x_offset, top, bottom):
        """Taps a button of a system prompt, which belongs to another process, so only a point lookup finds it: down
        the screen of `size` (measured before the prompt, which hides the app's) `x_offset` from its middle, between
        fractions `top` and `bottom` of its height."""
        width, height = size
        x = width / 2 + x_offset
        for y in range(round(height * top), round(height * bottom), 12):
            try:
                node = json.loads(self.idb_ui("describe-point", str(round(x)), str(y)))
            except DriverError:
                continue
            if (node or {}).get("AXLabel") == label:
                self.tap(x, y)
                return True
        return False

    def open(self, path):
        """Through the scheme the Agenda widget opens Helium with: an app link would need iOS to verify the domain,
        which fails once the clock is moved. iOS asks first while another app is in front."""
        size = self.size()
        run("xcrun", "simctl", "openurl", self.target, f"{IOS_APP_SCHEME}{path}")
        time.sleep(OPEN_PROMPT_SECONDS)
        self.tap_system_button("Open", size, 70, 0.35, 0.65)
        time.sleep(SETTLE_SECONDS)

    def theme(self, dark):
        run("xcrun", "simctl", "ui", self.target, "appearance", "dark" if dark else "light")
        time.sleep(1)

    def clean_status_bar(self):
        run("xcrun", "simctl", "status_bar", self.target, "override", "--time", "9:41", "--dataNetwork", "wifi",
            "--wifiMode", "active", "--wifiBars", "3", "--cellularMode", "active", "--cellularBars", "4",
            "--batteryState", "discharging", "--batteryLevel", "100")

    def save_log(self, path):
        path.write_bytes(subprocess.run(["xcrun", "simctl", "spawn", self.target, "log", "show", "--last", "5m",
                                         "--style", "compact", "--predicate", 'process == "Runner"'],
                                        capture_output=True, check=True).stdout)

    def screenshot(self, path):
        run("xcrun", "simctl", "io", self.target, "screenshot", *(["--display=primary-1"] if self.kind == "duo" else []),
            str(path))

    def launch(self):
        subprocess.run(["xcrun", "simctl", "terminate", self.target, IOS_BUNDLE_ID], capture_output=True)
        run("xcrun", "simctl", "launch", self.target, IOS_BUNDLE_ID)
        time.sleep(SETTLE_SECONDS)


class AndroidDevice(Device):
    def __init__(self, kind, target):
        super().__init__(kind, target)
        self.scale = int(re.search(r"(\d+)\s*$", self.adb("shell", "wm", "density")).group(1)) / 160

    def adb(self, *args):
        return run("adb", "-s", self.target, *args)

    def elements(self):
        self.adb("shell", "uiautomator", "dump", "/sdcard/screenshot-ui.xml")
        with tempfile.TemporaryDirectory() as directory:
            local = Path(directory) / "ui.xml"
            self.adb("pull", "/sdcard/screenshot-ui.xml", str(local))
            root = ElementTree.parse(local).getroot()
        found = []
        for node in root.iter("node"):
            label = (node.get("content-desc") or node.get("text") or "").strip()
            bounds = re.findall(r"\d+", node.get("bounds", ""))
            if len(bounds) == 4 and node.get("class") == "android.widget.EditText":
                left, top, right, bottom = map(int, bounds)
                found.append(Element(TEXT_FIELD, left, top, right - left, bottom - top,
                                     focused=node.get("focused") == "true"))
            if label and len(bounds) == 4:
                left, top, right, bottom = map(int, bounds)
                # A node's content-desc joins its children's labels with newlines; match on the first line too.
                checked = node.get("checked") == "true"
                for line in {label, label.splitlines()[0]}:
                    found.append(Element(line, left, top, right - left, bottom - top, checked))
        return found

    def size(self):
        """The screen as the app sees it, rotation included."""
        root = self.adb("shell", "dumpsys", "window", "displays")
        width, height = re.search(r"cur=(\d+)x(\d+)", root).groups()
        return int(width), int(height)

    def tap(self, x, y):
        self.adb("shell", "input", "tap", str(round(x)), str(round(y)))
        time.sleep(0.6)

    def drag(self, x1, y1, x2, y2, seconds=1.5):
        self.adb("shell", "input", "swipe", *(str(round(v)) for v in (x1, y1, x2, y2)), str(round(seconds * 1000)))

    def type(self, text):
        self.adb("shell", "input", "text", text.replace(" ", "%s"))

    def submit(self):
        self.adb("shell", "input", "keyevent", "66")

    def dismiss_save_password(self, attempts):
        for label in ("Never", "Not now"):
            if self.has(label):
                # A system sheet; it sits low on the screen and doesn't scroll.
                self.tap(*self.find(label).center)
                time.sleep(1)
                return

    def open(self, path):
        # adb shell runs its arguments through the device's shell, which would split the link at "&".
        self.adb("shell", "am", "start", "-a", "android.intent.action.VIEW", "-d",
                 shlex.quote(f"{APP_LINK_HOST}{path}"), ANDROID_PACKAGE)
        time.sleep(SETTLE_SECONDS)

    def theme(self, dark):
        self.adb("shell", "cmd", "uimode", "night", "yes" if dark else "no")
        time.sleep(2)

    def clean_status_bar(self):
        self.adb("shell", "settings", "put", "global", "sysui_demo_allowed", "1")
        for command in (
            ["enter"],
            ["clock", "-e", "hhmm", "0941"],
            ["battery", "-e", "level", "100", "-e", "plugged", "false"],
            ["network", "-e", "wifi", "show", "-e", "level", "4", "-e", "fully", "true"],
            ["notifications", "-e", "visible", "false"],
        ):
            extras = command[1:]
            self.adb("shell", "am", "broadcast", "-a", "com.android.systemui.demo", "-e", "command", command[0],
                     *extras)
        if self.is_phone:
            # Demo mode no longer sets the cell signal or hides its network type, so the emulator's radio does: full
            # signal, and mobile data off, which drops the "3G". The tablet has no cell radio.
            self.adb("emu", "gsm", "signal-profile", "4")
            self.adb("shell", "svc", "data", "disable")
        # The "no screen lock" warning's shield, which demo mode doesn't hide.
        notifications = self.adb("shell", "dumpsys", "notification", "--noredact")
        for key in set(re.findall(r"key=(\S+?):? .*channel=safety_center", notifications)):
            self.adb("shell", "cmd", "notification", "snooze", "--for", str(24 * 60 * 60 * 1000), shlex.quote(key))

    def lock_portrait(self):
        """The store shots are portrait; the Pixel Tablet's natural orientation is landscape."""
        deadline = time.time() + ELEMENT_TIMEOUT_SECONDS
        # A just-booted emulator can ignore the first tries.
        while time.time() < deadline:
            self.adb("shell", "settings", "put", "system", "accelerometer_rotation", "0")
            for rotation in ("0", "1"):
                self.adb("shell", "settings", "put", "system", "user_rotation", rotation)
                time.sleep(2)
                width, height = self.size()
                if height > width:
                    return
        raise DriverError(f"The {self.kind} won't turn to portrait.")

    def tap_field(self, label, index):
        """uiautomator leaves out a Flutter field's label (Android's hint), so fields go by order. The keyboard slides
        in and moves the layout as a field takes focus, so a tap can miss; it's retried until the field has focus."""
        deadline = time.time() + ELEMENT_TIMEOUT_SECONDS
        while True:
            fields = self.text_fields()
            if len(fields) > index:
                if fields[index].focused:
                    return
                self.tap(*fields[index].center)
                time.sleep(2)
            elif time.time() > deadline:
                raise DriverError(f"No text field {index} ({label}) on the {self.kind}.")
            else:
                time.sleep(1)
            if time.time() > deadline:
                raise DriverError(f"Text field {index} ({label}) won't take focus on the {self.kind}.")

    def text_fields(self):
        return [element for element in self.elements() if element.label == TEXT_FIELD]

    def save_log(self, path):
        path.write_bytes(subprocess.run(["adb", "-s", self.target, "logcat", "-d", "-t", "5000"],
                                        capture_output=True, check=True).stdout)

    def screenshot(self, path):
        path.write_bytes(subprocess.run(["adb", "-s", self.target, "exec-out", "screencap", "-p"],
                                        capture_output=True, check=True).stdout)

    def launch(self):
        self.adb("shell", "am", "force-stop", ANDROID_PACKAGE)
        # Not monkey, which turns rotation back to automatic.
        self.adb("shell", "am", "start", "-W", "-n", f"{ANDROID_PACKAGE}/.MainActivity")
        time.sleep(SETTLE_SECONDS)


def device_for(kind, target):
    return IosDevice(kind, target) if kind in {"iphone", "duo", "ipad"} else AndroidDevice(kind, target)


# ─── sign-in ─────────────────────────────────────────────────────────────

def sign_in(device):
    email, password = fixtures("credentials").split(" ", 1)
    device.open("/signin")
    device.tap_field("Email", 0)
    device.type(email)
    device.tap_field("Password", 1)
    device.type(password)
    device.submit()
    deadline = time.time() + 60
    while not device.has("Planner"):
        if time.time() > deadline:
            raise DriverError("Sign-in didn't reach the Planner.")
        device.dismiss_save_password(attempts=1)
    device.dismiss_save_password(attempts=3)
    # Submitting with Enter takes Android out of touch mode, where it outlines the app in its focus highlight until
    # the next tap.
    device.tap_label("Planner")


def sign_out(device):
    device.open("/settings")
    # A session whose account a fresh bootstrap replaced ends on its own, at Sign In.
    if device.find(re.compile(r"^(Settings|Sign In)$")).label == "Sign In":
        return
    # Sign Out is at the end of Settings, which a scroll past it reaches on every device.
    for _ in range(SETTINGS_END_DRAGS):
        device.scroll(0.6)
    device.tap_label("Sign Out", timeout=3)
    time.sleep(1)
    device.tap_label("Sign Out")
    device.find("Sign In", timeout=30)


def prepare(device):
    if isinstance(device, IosDevice):
        device.restart_companion()
    else:
        # Answered up front, so its prompt doesn't cover the app.
        device.adb("shell", "pm", "grant", ANDROID_PACKAGE, "android.permission.POST_NOTIFICATIONS")
        device.lock_portrait()
    if device.kind == "duo":
        unfold(device)
    device.clean_status_bar()
    device.theme(dark=False)
    device.launch()
    # Each run registers a fresh account, so one signed in from an earlier run is gone.
    if device.find(re.compile(r"^(Planner|Email|Sign In)$"), timeout=BOOT_TIMEOUT_SECONDS).label == "Planner":
        sign_out(device)
    sign_in(device)


def unfold(device):
    """The Duo boots folded and simctl can't open it, so hinge does: flat, then turned so the inner screen stands
    tall, which iOS calls landscape on the Duo."""
    run("hinge", "-d", device.target, "-t", "30", "open")
    run("hinge", "-d", device.target, "orient", "landscape-right")


# ─── shot recipes ────────────────────────────────────────────────────────
# Each shot's setup leaves the screen exactly as the store shot shows it; teardown undoes what setup changed that
# would leak into the next shot. Dates are the example term's, which the run pins to the account's import date.

def month_view(device):
    # The day list under the phones' month; the Duo has the tablet layout, without one.
    if device.kind in ("iphone", "pixel-phone"):
        device.open(f"/planner?view=month&date={term_date(MONTH_SELECTED_DAY)}")
    else:
        device.open("/planner?view=month")


def grades(device):
    # On phones, the summary cards' second row up under the term picker.
    device.open(f"/grades?scroll={GRADES_SCROLL[device.kind]}" if device.is_phone else "/grades")
    # Remembered on the device, so each is set either way.
    set_graph_options(device, {"Auto-adjust to graded range": True, "Hide legend": GRADES_HIDE_LEGEND[device.kind]})


def set_graph_options(device, options):
    device.tap_label("Graph settings")
    for label, wanted in options.items():
        option = device.find(label)
        # On phones the options are a bottom sheet, low on the screen, that doesn't scroll.
        if option.checked != wanted:
            device.tap(*option.center)
    width, height = device.size()
    device.tap(width / 2, height * 0.12)


def edit_note(device):
    note_id = fixtures("id", "note", "A Study Session Template")
    device.open(f"/notebook/{note_id}")


def todos(device):
    device.open(f"/planner?view=todos&page={TODOS_PAGE[device.kind]}&scroll=end")


def agenda(device):
    device.theme(dark=True)
    # Screenshot builds hide the Agenda's week and month headers, so the day's first item is at the top.
    device.open(f"/planner?view=agenda&date={term_date(AGENDA_DAY)}")


def week_view(device):
    device.theme(dark=True)
    device.open(f"/planner?view=week&date={term_date(TODAY_DAY)}")


def edit_assignment(device):
    fixtures("apply", "edit-assignment")
    homework_id = fixtures("id", "homework", EDIT_ASSIGNMENT_TITLE)
    # The grade just above the screen's bottom edge, the notes below it out of view.
    device.open(f"/planner/assignment/{homework_id}/details?scroll={EDIT_ASSIGNMENT_SCROLL[device.kind]}")


def classes(device):
    device.open("/classes")


def create_account(device):
    """Signed out, with the sign-in providers production offers: the local platform has no Firebase, so its /info
    offers none. While the platform is stopped, a stand-in serves its /info with them."""
    sign_out(device)
    info = json.loads(run("curl", "-sf", f"{LOCAL_API}/info/"))
    info["oauth_providers"] = PRODUCTION_OAUTH_PROVIDERS
    run("docker", "stop", PLATFORM_API_CONTAINER)
    info_stand_in_pid().write_text(str(subprocess.Popen(
        [sys.executable, __file__, "serve-info", json.dumps(info)],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).pid))
    time.sleep(1)
    device.launch()
    device.find("Sign In", timeout=BOOT_TIMEOUT_SECONDS)
    device.open("/signup")


def serve_info(body):
    class InfoHandler(BaseHTTPRequestHandler):
        def do_GET(self):
            found = self.path.split("?")[0].rstrip("/") == "/info"
            self.send_response(200 if found else 503)
            self.send_header("Content-Type", "application/json")
            self.send_header("Access-Control-Allow-Origin", "*")
            self.end_headers()
            self.wfile.write(body.encode() if found else b"{}")

    ThreadingHTTPServer(("", 8000), InfoHandler).serve_forever()


def restart_platform(device):
    pid_file = info_stand_in_pid()
    if pid_file.exists():
        subprocess.run(["kill", pid_file.read_text()], capture_output=True)
        pid_file.unlink()
    run("docker", "start", PLATFORM_API_CONTAINER)
    deadline = time.time() + 60
    while subprocess.run(["curl", "-sf", f"{LOCAL_API}/status/"], capture_output=True).returncode != 0:
        if time.time() > deadline:
            raise DriverError("The local platform didn't come back up.")
        time.sleep(2)


EDIT_ASSIGNMENT_TITLE = "Essay 7"
# Days into the example term (its first Monday): the run's today, the phones' selected day in Month view (Parents
# Weekend's first day), the Agenda's first day.
TODAY_DAY = 28
MONTH_SELECTED_DAY = 25
AGENDA_DAY = 29
# The Duo and tablets show 25 rows a page, the other phones 10.
TODOS_PAGE = {"iphone": 3, "duo": 1, "pixel-phone": 3, "ipad": 1, "pixel-tablet": 1}
# The fixtures state each device's shot is taken in, with some finished work left unchecked.
UNCHECKED_STATES = {
    "todos": {"iphone": "unchecked-phone-todos", "pixel-phone": "unchecked-phone-todos", "duo": "unchecked-duo-todos",
              "ipad": "unchecked-tablet-todos", "pixel-tablet": "unchecked-tablet-todos"},
    "agenda": {"iphone": "unchecked-agenda", "pixel-phone": "unchecked-agenda", "duo": "unchecked-agenda"},
    "week-view": {"ipad": "unchecked-week-view", "pixel-tablet": "unchecked-week-view"},
}
# The Duo has the tablet layout, with room for the legend.
GRADES_HIDE_LEGEND = {"iphone": True, "duo": False, "pixel-phone": True, "ipad": False, "pixel-tablet": False}
# Scroll offsets, in Flutter logical pixels, for the phones' shots that open scrolled.
GRADES_SCROLL = {"iphone": 86, "duo": 0, "pixel-phone": 86}
EDIT_ASSIGNMENT_SCROLL = {"iphone": 440, "duo": 300, "pixel-phone": 423}

SETUPS = {
    "month-view": month_view,
    "grades": grades,
    "edit-note": edit_note,
    "todos": todos,
    "agenda": agenda,
    "week-view": week_view,
    "edit-assignment": edit_assignment,
    "classes": classes,
    "create-account": create_account,
}

TEARDOWNS = {
    "agenda": lambda device: device.theme(dark=False),
    "week-view": lambda device: device.theme(dark=False),
    "edit-assignment": lambda device: fixtures("restore", "edit-assignment"),
    "create-account": restart_platform,
}


def term_date(day_offset):
    """The date `day_offset` days into the example term, as YYYY-MM-DD."""
    return fixtures("term-date", str(day_offset))


def main(args):
    if len(args) == 2 and args[0] == "serve-info":
        serve_info(args[1])
        return 0
    if len(args) < 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    device = device_for(args[0], args[1])
    try:
        return run_step(device, args[2:])
    except DriverError:
        save_failure(device, args[2:])
        raise


def save_failure(device, step):
    failures = run_dir() / "failures"
    failures.mkdir(parents=True, exist_ok=True)
    path = failures / f"{device.kind}-{'-'.join(step)}.png"
    try:
        device.screenshot(path)
        print(f"  The screen when it failed: {path}", file=sys.stderr)
    except (DriverError, subprocess.CalledProcessError):
        pass
    try:
        device.save_log(path.with_suffix(".log"))
        print(f"  The device's log: {path.with_suffix('.log')}", file=sys.stderr)
    except subprocess.CalledProcessError:
        pass


def run_step(device, step):
    match step:
        case ["prepare"]:
            prepare(device)
        case ["setup", shot] if shot in SETUPS:
            # Only the Month view shows the bell's count. Relaunching also refreshes the count, and starts each shot
            # from a fresh screen stack.
            fixtures("restore" if shot == "month-view" else "apply", "bell-cleared")
            if state := UNCHECKED_STATES.get(shot, {}).get(device.kind):
                fixtures("apply", state)
            device.launch()
            # A link sent while the app is still starting is dropped.
            device.find("Planner", timeout=BOOT_TIMEOUT_SECONDS)
            SETUPS[shot](device)
            time.sleep(SETTLE_SECONDS)
            if shown := next((label for label in ERROR_SCREEN_LABELS if device.has(label)), None):
                raise DriverError(f"The {device.kind} shows an error ({shown!r}) instead of '{shot}'.")
        case ["teardown", shot]:
            if state := UNCHECKED_STATES.get(shot, {}).get(device.kind):
                fixtures("restore", state)
            if shot in TEARDOWNS:
                TEARDOWNS[shot](device)
        case _:
            print(__doc__.strip(), file=sys.stderr)
            return 2
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except DriverError as e:
        print(f"❌ {e}", file=sys.stderr)
        sys.exit(1)
