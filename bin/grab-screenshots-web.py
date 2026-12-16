#!/usr/bin/env python3
"""
Captures Helium web marketing and press screenshots in a Playwright-driven
Chrome window and writes each PNG straight into the www project:

  www/src/assets/img/screenshots/                (feature shots, 1880x1000)
  www/src/assets/img/screenshots/grade-calculator-square.png   (1000x1360)
  www/src/assets/img/screenshots/share-*.png                    (share dialog and import, @2x)
  www/public/press/screenshots/web/helium-web-full-*.png       (2880x1680)
  www/src/assets/img/screenshots/frames/frame-laptop.png       (framed month view)
  www/src/assets/img/og-default.png                            (OG card, 1200x630)
  android/fastlane/.../images/featureGraphic.png               (Play feature graphic, 1024x500)

The press page's other web shots are symlinks to the feature shots, and the
Flutter onboarding copies are synced at the end, so neither needs capturing.

Runs unattended against the local platform (started by bin/grab-screenshots.sh): it builds Helium for
the web pointed at localhost:8000, serves it on localhost:8080, signs in as the local
screenshots account (bin/screenshot-fixtures.py, registered by bin/grab-screenshots.sh
or here if there's none), and puts each shot's screen in place, with its data set
through the API and undone after.

--interactive lands on each shot's page and leaves the rest to you instead, with the
PNG the shot will replace open in Preview to compare.

Builds can't be signed with the Mac's clock moved to the capture date, so bin/grab-screenshots.sh
builds first with --build-only and captures with --prebuilt, which serves that build.

Requires Google Chrome, Playwright and Pillow (make screenshots sets up .venv) and Docker.
"""

import base64
import functools
import io
import math
import os
import subprocess
import sys
import tempfile
import threading
import time
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright

REPO = Path(__file__).resolve().parent.parent
WWW = REPO.parent / "www"
FEATURE_DEST = WWW / "src/assets/img/screenshots"
PRESS_DEST = WWW / "public/press/screenshots/web"
LAPTOP_DEST = WWW / "src/assets/img/screenshots/frames/frame-laptop.png"
LAPTOP_TEMPLATE = REPO / "bin/frame-laptop.png"
APP_URL = None
INTERACTIVE = True
FIXTURES = REPO / "bin/screenshot-fixtures.py"
LOCAL_API = "http://localhost:8000"
LOCAL_APP_PORT = 8080
LOCAL_BUILD = REPO / "build/web"
PAGE_SETTLE_SECONDS = 5

# Feature shots: 90% zoom on a 2x display, cropped.
FEATURE_SIZE = (1144, 760)
FEATURE_SCALE = 1.8
FEATURE_CROP = (1880, 1000)

# The calculator square: its dialog, center-cropped with a margin of dimmed background.
SQUARE_SCALE = 2
SQUARE_CROP = (1000, 1360)

# Sharing: (slug, route, viewport height, crop). The dialog is center-cropped like the calculator square, the import
# card centered on itself.
SHARE_SHOTS = [
    ("share-dialog", "/classes", 800, (1000, 1434)),
    ("share-import", "/planner", 1000, (1000, 1886)),
]

# Press shots and the laptop frame, uncropped.
PRESS_SIZE = (1440, 840)
PRESS_SCALE = 2
LAPTOP_VIEWPORT_ORIGIN = (51, 209)

# Top-level pages: the crop is everything right of the 88px nav rail, and the viewport ends where the crop
# does, so the page's 8px edge shows on both sides of the content.
PAGE_VIEWPORT_WIDTH = math.ceil(88 + FEATURE_CROP[0] / FEATURE_SCALE)
PAGE_CROP_X = round(88 * FEATURE_SCALE)

# (slug, route, viewport width, crop x, crop y), crop origin in device px.
FEATURE_SHOTS = [
    ("month-view", "/planner", PAGE_VIEWPORT_WIDTH, PAGE_CROP_X, 106),
    ("week-view", "/planner", PAGE_VIEWPORT_WIDTH, PAGE_CROP_X, 217),
    ("todos", "/planner", PAGE_VIEWPORT_WIDTH, PAGE_CROP_X, 106),
    ("edit-assignment", "/planner", 1144, 52, 325),
    ("reminders", "/planner/notifications", 1144, 167, 23),
    ("external-calendars", "/planner", 1144, 44, 19),
    ("grades-dashboard", "/grades", PAGE_VIEWPORT_WIDTH, PAGE_CROP_X, 231),
    ("grades-breakdown", "/grades", PAGE_VIEWPORT_WIDTH, PAGE_CROP_X, 24),
    ("grade-calculator", "/grades", 1354, 76, 70),
    ("class-manager", "/classes", PAGE_VIEWPORT_WIDTH, PAGE_CROP_X, 24),
    ("notebook", "/notebook", PAGE_VIEWPORT_WIDTH, PAGE_CROP_X, 24),
    ("edit-note", "/notebook", 1045, 0, 0),
    ("resources", "/resources", PAGE_VIEWPORT_WIDTH, PAGE_CROP_X, 24),
]

# One-time setup to show before a shot's prompt.
SETUP_NOTES = {
    "todos": 'Open the filter menu, check the "Essay" and "Quiz" categories, and scroll the menu so '
             '"Graded" is at its top.',
    "external-calendars": 'With Agenda view showing behind it, open External Calendars.',
    "resources": 'Scroll the list so "Supplies" is at its top.',
    "share-dialog": 'Click Share on "Fall Semester", turn sharing on for "Creative Writing", and leave it selected.',
}

# Shots whose www filename differs from the name shown in the prompt.
OUTPUT_NAMES = {"edit-assignment": "assignment-planner"}

# (slug, route)
PRESS_SHOTS = [
    ("month-view", "/planner"),
    ("grades-dashboard", "/grades"),
    ("edit-note", "/notebook"),
]

BANNER = "════════════════════════════════════════════════════════════"


class QuitRequested(Exception):
    pass


def ask(prompt):
    reply = input(prompt).strip().lower()
    if reply == "q":
        raise QuitRequested
    return reply


class Browser:
    def __init__(self, page, cdp):
        self.page = page
        self.cdp = cdp

    def fit_window(self, size):
        """Sizes the real window so its page area matches the emulated viewport."""
        width, height = size
        self.cdp.send("Emulation.clearDeviceMetricsOverride")
        window_id = self.cdp.send("Browser.getWindowForTarget")["windowId"]
        self.cdp.send("Browser.setWindowBounds", {"windowId": window_id, "bounds": {"windowState": "normal"}})
        chrome_width, chrome_height = self.page.evaluate(
            "[outerWidth - innerWidth, outerHeight - innerHeight]"
        )
        self.cdp.send("Browser.setWindowBounds", {
            "windowId": window_id,
            "bounds": {"width": width + chrome_width, "height": height + chrome_height},
        })

    def emulate(self, size, scale):
        width, height = size
        self.cdp.send("Emulation.setDeviceMetricsOverride", {
            "width": width,
            "height": height,
            "deviceScaleFactor": scale,
            "mobile": False,
        })

    def open(self, route, size, scale):
        self.fit_window(size)
        self.emulate(size, scale)
        self.page.goto(f"{APP_URL}{route}")
        time.sleep(PAGE_SETTLE_SECONDS)
        if is_signed_out(self.page):
            sign_in_local(self.page)
            self.page.goto(f"{APP_URL}{route}")
            time.sleep(PAGE_SETTLE_SECONDS)
        if forget_remembered_state(self.page):
            self.page.reload()
            time.sleep(PAGE_SETTLE_SECONDS)
        enable_semantics(self.page)

    def viewport(self):
        return self.page.evaluate("[innerWidth, innerHeight]")

    def capture(self, name):
        # Through the same DevTools session, so the emulated scale applies.
        data = self.cdp.send("Page.captureScreenshot", {"format": "png"})["data"]
        print(f"  📸 captured {name}")
        return Image.open(io.BytesIO(base64.b64decode(data)))


def wants_shot(slug):
    print()
    if not INTERACTIVE:
        print(f"  → {slug}")
        return True
    if ask(f"  → Next: '{slug}'. Press Enter to open it, 's' to skip, 'q' to quit: ") == "s":
        print("  ↷ skipped")
        return False
    return True


def confirm_capture(browser, slug, current):
    if not INTERACTIVE:
        bell_cleared(slug not in BELL_SHOTS)
        WEB_SETUPS.get(slug, lambda _: None)(browser)
        time.sleep(PAGE_SETTLE_SECONDS)
        return True
    if slug in SETUP_NOTES:
        print(f"    {SETUP_NOTES[slug]}")
    show_current_screenshot("open", current)
    try:
        reply = ask(f"  → Navigate to '{slug}'. Press Enter to capture, 's' to skip, 'q' to quit: ")
    finally:
        show_current_screenshot("close", current)
    if reply == "s":
        print("  ↷ skipped")
        return False
    return True


def show_current_screenshot(action, path):
    subprocess.run([str(REPO / "bin/current-screenshot.sh"), action, str(path)], check=False)


def has_same_pixels(image, path):
    with Image.open(path) as existing:
        return existing.size == image.size and existing.convert("RGBA").tobytes() == image.convert("RGBA").tobytes()


def save(image, out):
    """Skips the write when out already has these pixels, so an unchanged screen leaves www clean."""
    if out.exists() and has_same_pixels(image, out):
        print(f"  ⊜ {out} unchanged")
        return
    image.save(out, optimize=True)
    print(f"  ✓ {out}")


def crop(image, x, y, size):
    width, height = size
    return image.crop((x, y, x + width, y + height))


def center_crop(image, size):
    width, height = size
    return crop(image, (image.width - width) // 2, (image.height - height) // 2, size)


def content_center_crop(image, size):
    """Crops to size centred on the tallest run of rows that differ from the background (the top-left pixel), so the
    margins around the card are even and a page footer below it is left out. Past the image's edge, it fills with the
    background."""
    width, height = size
    background = Image.new(image.mode, image.size, image.getpixel((0, 0)))
    mask = ImageChops.difference(image, background).convert("L").point(lambda p: p > 8)
    runs, start = [], None
    for y in range(mask.height + 1):
        has_content = y < mask.height and mask.crop((0, y, mask.width, y + 1)).getbbox() is not None
        if has_content and start is None:
            start = y
        elif not has_content and start is not None:
            runs.append((start, y))
            start = None
    top, bottom = max(runs, key=lambda run: run[1] - run[0])
    left, _, right, _ = mask.crop((0, top, mask.width, bottom)).getbbox()
    canvas = Image.new(image.mode, size, image.getpixel((0, 0)))
    canvas.paste(image, ((width - left - right) // 2, (height - top - bottom) // 2))
    return canvas


def capture_feature(browser, slug, route, width, crop_x, crop_y):
    if not wants_shot(slug):
        return
    size = (width, FEATURE_SIZE[1])
    browser.open(route, size, FEATURE_SCALE)
    if slug == "grade-calculator":
        out = FEATURE_DEST / "grade-calculator-square.png"
    else:
        out = FEATURE_DEST / f"{OUTPUT_NAMES.get(slug, slug)}.png"
    if not confirm_capture(browser, slug, out):
        return
    if slug == "grade-calculator":
        browser.emulate(size, SQUARE_SCALE)
        time.sleep(1.5)
        save(center_crop(browser.capture(out.name), SQUARE_CROP), out)
        browser.emulate(size, FEATURE_SCALE)
    else:
        save(crop(browser.capture(out.name), crop_x, crop_y, FEATURE_CROP), out)
    restore_shot_states()


def capture_share(browser, slug, route, height, crop_size):
    if not wants_shot(slug):
        return
    browser.open(route, (FEATURE_SIZE[0], height), SQUARE_SCALE)
    out = FEATURE_DEST / f"{slug}.png"
    if not confirm_capture(browser, slug, out):
        return
    crop_to = content_center_crop if slug == "share-import" else center_crop
    save(crop_to(browser.capture(out.name), crop_size), out)
    restore_shot_states()
    if slug == "share-import":
        # The next shot opens signed in as the student again.
        sign_out(browser.page)


def frame_laptop(capture):
    template = Image.open(LAPTOP_TEMPLATE).convert("RGBA")
    x, y = LAPTOP_VIEWPORT_ORIGIN
    mask = template.crop((x, y, x + capture.width, y + capture.height)).getchannel("A")
    template.paste(capture.convert("RGBA"), (x, y), mask)
    save(template, LAPTOP_DEST)


def capture_press(browser, slug, route):
    if not wants_shot(slug):
        return
    browser.open(route, PRESS_SIZE, PRESS_SCALE)
    out = PRESS_DEST / f"helium-web-full-{slug}.png"
    if not confirm_capture(browser, slug, out):
        return
    capture = browser.capture(out.name)
    save(capture, out)
    restore_shot_states()
    if slug == "month-view":
        frame_laptop(capture)


class Session:
    """Launches the browser on first use, so declining every device never opens it."""

    def __init__(self, playwright, profile):
        self.playwright = playwright
        self.profile = profile
        self.context = None
        self.browser = None

    def open_browser(self):
        if self.browser is None:
            self.context = self.playwright.chromium.launch_persistent_context(
                str(self.profile),
                channel="chrome",
                headless=False,
                no_viewport=True,
                color_scheme="light",
                # Helium asks for notifications once signed in, and a prompt would hold sign-in open.
                args=["--deny-permission-prompts"],
            )
            page = self.context.pages[0] if self.context.pages else self.context.new_page()
            self.browser = Browser(page, self.context.new_cdp_session(page))
        return self.browser

    def close(self):
        if self.context is not None:
            self.context.close()


def run_device(session, label, dest, capture, shots):
    print(f"\n{BANNER}\n  {label}  ({len(shots)} screenshots → {dest})\n{BANNER}")
    if INTERACTIVE and ask(f"Press Enter to open the browser for {label} ('s' to skip this device): ") == "s":
        print(f"Skipping {label}.")
        return
    browser = session.open_browser()
    for shot in shots:
        capture(browser, *shot)


def is_signed_out(page):
    return page.evaluate("location.pathname") == "/signin"


# ─── unattended, against the local platform ─────────────────────────────

class SpaHandler(SimpleHTTPRequestHandler):
    """Serves the web build as Firebase Hosting does: a path with no file falls back to index.html."""

    def send_head(self):
        if not Path(self.translate_path(self.path)).is_file():
            self.path = "/index.html"
        return super().send_head()

    def log_message(self, *args):
        pass


def build_local_web():
    print(f"\n{BANNER}\nBuilding Helium for the web against the local platform ...\n{BANNER}")
    subprocess.run(["flutter", "build", "web", f"--dart-define=PROJECT_API_HOST={LOCAL_API}",
                    f"--dart-define=PROJECT_APP_HOST=http://localhost:{LOCAL_APP_PORT}",
                    "--dart-define=SCREENSHOTS=true"], cwd=REPO, check=True,
                   stdout=subprocess.DEVNULL)


def serve_local_web():
    server = ThreadingHTTPServer(("localhost", LOCAL_APP_PORT),
                                 functools.partial(SpaHandler, directory=str(LOCAL_BUILD)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return f"http://localhost:{LOCAL_APP_PORT}"


def fixtures(*args):
    result = subprocess.run([sys.executable, str(FIXTURES), *args], capture_output=True, text=True)
    if result.returncode != 0:
        raise RuntimeError(f"screenshot-fixtures.py {' '.join(args)} failed: {result.stderr.strip()[:300]}")
    return result.stdout.strip()


def sign_in_local(page, role=()):
    email, password = fixtures("credentials", *role).split(" ", 1)
    page.goto(f"{APP_URL}/signin")
    time.sleep(PAGE_SETTLE_SECONDS)
    # Screenshot builds don't focus a field on open; Tab moves focus to Email.
    page.keyboard.press("Tab")
    set_editing_input(page, "email", email)
    page.keyboard.press("Tab")
    set_editing_input(page, "current-password", password)
    page.keyboard.press("Enter")
    page.wait_for_function("location.pathname.startsWith('/planner')", timeout=60_000)
    time.sleep(PAGE_SETTLE_SECONDS)


def set_editing_input(page, name, value):
    """Sets the focused Flutter web field's value as canary_test/test_login.py does, since keyboard.type mangles
    some characters."""
    selector = f'flt-text-editing-host input[name="{name}"]'
    page.wait_for_function(f"document.querySelector('{selector}')?.classList.contains('flt-text-editing')")
    page.evaluate("""([sel, val]) => {
        const el = document.querySelector(sel);
        Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(el, val);
        el.dispatchEvent(new Event('input', { bubbles: true }));
    }""", [selector, value])


def forget_remembered_state(page):
    """Helium remembers filters, the grade graph's settings and dropdown choices (PrefService's saved_* keys); each
    shot starts from the defaults, which match the shots, rather than what an earlier shot left."""
    return page.evaluate("""() => {
        const keys = Object.keys(localStorage).filter((key) => key.startsWith('saved_'));
        keys.forEach((key) => localStorage.removeItem(key));
        return keys.length;
    }""")


def enable_semantics(page):
    """Flutter web builds its accessibility tree, which the recipes find controls in, only once asked."""
    page.evaluate("() => document.querySelector('flt-semantics-placeholder')?.click()")
    time.sleep(1)


def click(page, name, role="button", exact=True):
    page.get_by_role(role, name=name, exact=exact).last.click()
    time.sleep(1)


def clear_hover(page):
    page.mouse.move(1, 1)
    time.sleep(0.5)


def wheel(page, x, y, dy):
    page.mouse.move(x, y)
    page.mouse.wheel(0, dy)
    time.sleep(1.5)


def goto(browser, route):
    browser.page.goto(f"{APP_URL}{route}")
    time.sleep(PAGE_SETTLE_SECONDS)
    enable_semantics(browser.page)


def navigate_in_app(browser, route):
    """Without reloading, so the screen behind a dialog route keeps its state."""
    browser.page.evaluate("""(route) => {
        history.pushState(null, '', route);
        dispatchEvent(new PopStateEvent('popstate'));
    }""", route)
    time.sleep(PAGE_SETTLE_SECONDS)
    enable_semantics(browser.page)


def bell_cleared(cleared):
    fixtures("apply" if cleared else "restore", "bell-cleared")


def planner_view(view):
    def setup(browser):
        goto(browser, f"/planner?view={view}")
    return setup


def week_view(browser):
    fixtures("apply", "unchecked-week-view")
    goto(browser, f"/planner?view=week&date={fixtures('term-date', str(TODAY_DAY))}")
    width, height = browser.viewport()
    # The week opens scrolled to the current time; start the shot's hours at the morning instead.
    wheel(browser.page, width / 2, height * 0.6, -5000)
    wheel(browser.page, width / 2, height * 0.6, WEEK_VIEW_MORNING_SCROLL)
    clear_hover(browser.page)


def todos(browser):
    """Filtered to two categories, with the filter menu over the list scrolled so Graded is at its top."""
    page = browser.page
    # Stored as shared_preferences does on the web: each value JSON-encoded, here a JSON string.
    page.evaluate("(state) => localStorage.setItem('saved_filter_state', JSON.stringify(JSON.stringify(state)))",
                  TODOS_FILTER_STATE)
    fixtures("apply", "unchecked-web-todos")
    goto(browser, "/planner?view=todos")
    click(page, "Filters")
    wheel(page, *TODOS_FILTER_MENU_POINT, TODOS_FILTER_MENU_SCROLL)
    clear_hover(page)


def edit_assignment(browser):
    fixtures("apply", "edit-assignment")
    goto(browser, "/planner?view=month")
    goto(browser, f"/planner/assignment/{fixtures('id', 'homework', 'Essay 7')}/details?scroll={EDIT_ASSIGNMENT_SCROLL}")


def reminders(browser):
    bell_cleared(False)
    goto(browser, "/planner?view=month")
    goto(browser, "/planner/notifications")


def external_calendars(browser):
    fixtures("apply", "external-calendar")
    goto(browser, "/planner?view=agenda")
    navigate_in_app(browser, "/planner/settings/external-calendars")


def grades_breakdown(browser):
    """The first class's breakdown, expanded and in view."""
    goto(browser, f"/grades?course={fixtures('id', 'course', 'Creative Writing')}")


def grade_calculator(browser):
    goto(browser, "/grades")
    page = browser.page
    click(page, "Grade Calculator")
    click(page, "Intro to Psychology", exact=False)
    click(page, "What Do I Need?", role="tab")
    # With semantics on, a Flutter text field is a real input in the semantics tree.
    desired = page.get_by_role("group", name="Desired class grade (%)").locator("input")
    desired.click()
    time.sleep(0.5)
    desired.evaluate("""(el) => {
        Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(el, '70');
        el.dispatchEvent(new Event('input', { bubbles: true }));
    }""")
    click(page, "Calculate")
    clear_hover(page)


def edit_note(browser):
    goto(browser, f"/notebook/{fixtures('id', 'note', 'A Study Session Template')}")


def resources(browser):
    goto(browser, "/resources")
    click(browser.page, "Digital Tools")
    click(browser.page, "Show All", role="menuitem")
    wheel(browser.page, *RESOURCES_LIST_POINT, RESOURCES_SCROLL)


def share_dialog(browser):
    fixtures("apply", "shared-class")
    goto(browser, "/classes")
    click(browser.page, "Share")
    click(browser.page, "Fall Semester", exact=False)
    click(browser.page, "Creative Writing", role="menuitem", exact=False)


def share_import(browser):
    fixtures("apply", "shared-class")
    token = fixtures("share-token", "Creative Writing")
    sign_out(browser.page)
    sign_in_local(browser.page, ["importer"])
    goto(browser, f"/share/{token}")


def sign_out(page):
    page.context.clear_cookies()
    page.evaluate("() => { localStorage.clear(); sessionStorage.clear(); }")


# Days into the example term (its first Monday): the run's today.
TODAY_DAY = 28
# Shots that show the bell's count; the rest are taken with it cleared.
BELL_SHOTS = {"month-view", "reminders"}
# Data a shot's setup changes, undone after its capture.
SHOT_STATES = ("edit-assignment", "shared-class", "unchecked-week-view", "unchecked-web-todos", "external-calendar")
# Helium's saved Planner filters (PrefService), set before the Todos shot opens.
TODOS_FILTER_STATE = {"filteredCourses": {}, "filterCategories": ["Essay 📝", "Quiz 💡"], "filterTypes": [],
                      "filterStatuses": [], "selectedExternalCalendars": []}

# Scroll offsets, in CSS px at the feature viewport.
WEEK_VIEW_MORNING_SCROLL = 474
TODOS_FILTER_MENU_SCROLL = 274
# A point in the open Todos filter menu, in CSS px at the Todos shot's viewport.
TODOS_FILTER_MENU_POINT = (726, 366)
RESOURCES_SCROLL = 260
# A point in the Resources list, in CSS px at the Resources shot's viewport.
RESOURCES_LIST_POINT = (PAGE_VIEWPORT_WIDTH // 2, 500)
EDIT_ASSIGNMENT_SCROLL = 455

# Each shot's screen, put in place once its page is open.
WEB_SETUPS = {
    "month-view": planner_view("month"),
    "week-view": week_view,
    "todos": todos,
    "edit-assignment": edit_assignment,
    "reminders": reminders,
    "external-calendars": external_calendars,
    "grades-breakdown": grades_breakdown,
    "grade-calculator": grade_calculator,
    "edit-note": edit_note,
    "resources": resources,
    "share-dialog": share_dialog,
    "share-import": share_import,
}


def restore_shot_states():
    """Undoes a shot's data before the next one, whose screen might show it."""
    for state in SHOT_STATES:
        fixtures("restore", state)


def restore_web_states():
    restore_shot_states()
    fixtures("restore", "bell-cleared")


def build_og_image():
    print(f"\n{BANNER}\nRebuilding the OG image and Play feature graphic from the laptop frame ...\n{BANNER}")
    subprocess.run(["npm", "run", "build-og-image"], cwd=WWW, check=False)
    subprocess.run([str(REPO / "bin/build-feature-graphic.sh")], check=False)


def sync_onboarding():
    print(f"\n{BANNER}\nSyncing onboarding screenshots from www ...\n{BANNER}")
    subprocess.run([str(REPO / "bin/sync-assets.sh")], check=False)


def main():
    if not WWW.is_dir():
        sys.exit(f"❌ www not found at {WWW}")
    global APP_URL, INTERACTIVE
    INTERACTIVE = "--interactive" in sys.argv
    if "--prebuilt" not in sys.argv:
        build_local_web()
    if "--build-only" in sys.argv:
        return
    if "SCREENSHOTS_RUN_DIR" not in os.environ:
        os.environ["SCREENSHOTS_RUN_DIR"] = tempfile.mkdtemp()
        print(f"Run state → {os.environ['SCREENSHOTS_RUN_DIR']}")
    if not (Path(os.environ["SCREENSHOTS_RUN_DIR"]) / "accounts.json").exists():
        print(fixtures("bootstrap"))
    APP_URL = serve_local_web()

    print(f"\n\n{BANNER}\n  Web screenshots\n{BANNER}")
    print(f"App           → {APP_URL}")
    print(f"Feature shots → {FEATURE_DEST}")
    print(f"Press shots   → {PRESS_DEST}")

    laptop_before = LAPTOP_DEST.stat().st_mtime if LAPTOP_DEST.exists() else None
    with sync_playwright() as playwright, tempfile.TemporaryDirectory() as local_profile:
        session = Session(playwright, local_profile)
        try:
            run_device(session, "Web: marketing site feature shots (1144x760 @1.8x)", FEATURE_DEST, capture_feature,
                       FEATURE_SHOTS)
            run_device(session, "Web: marketing site share shots (1144 wide @2x)", FEATURE_DEST, capture_share,
                       SHARE_SHOTS)
            run_device(session, "Web: press kit full-app shots (1440x840 @2x)", PRESS_DEST, capture_press, PRESS_SHOTS)
        except QuitRequested:
            print("Quitting.")
            session.close()
            return
        finally:
            restore_web_states()
        session.close()

    laptop_after = LAPTOP_DEST.stat().st_mtime if LAPTOP_DEST.exists() else None
    if laptop_after != laptop_before:
        build_og_image()
    sync_onboarding()


if __name__ == "__main__":
    main()
