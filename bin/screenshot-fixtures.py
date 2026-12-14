#!/usr/bin/env python3
"""
Local data for the marketing screenshots: a fresh account on the local Docker platform (make start-platform) with
the example schedule a new registration gets, and the per-shot changes the screenshots need, each undone after.

  bin/screenshot-fixtures.py bootstrap            Register, verify and set up fresh accounts; prints their emails
  bin/screenshot-fixtures.py credentials [importer]  Prints "<email> <password>"
  bin/screenshot-fixtures.py id course|note|homework <title>
  bin/screenshot-fixtures.py term-date <days>     The date <days> into the example term
  bin/screenshot-fixtures.py share-token <class>  The class's share link token
  bin/screenshot-fixtures.py apply|restore <state>  Idempotent; see STATES

Two accounts, both with the example schedule: the student every shot shows, and the importer the share-import shot
opens a shared class as. The example schedule's U.S. Holidays calendar is switched off; the External Calendars shot
switches it on and adds MIT's public events feed, switched off, beside it, so it shows one of each. Their generated
credentials, cached tokens and per-shot state live in the run's directory, SCREENSHOTS_RUN_DIR (make screenshots
makes one per run), and only ever reach the local platform, which can't send email. Bootstrap deletes every earlier
screenshots account by email. Only stdlib, so it runs on the system Python.
"""

import base64
import datetime
import json
import os
import secrets
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
API = "http://localhost:8000"
API_CONTAINER = "platform-api-1"
# The importer's email shows in the share-import shot.
IMPORTER_EMAIL = "contact@heliumedu.com"
STUDENT_EMAIL_PREFIX = "screenshots-"
STUDENT_EMAIL_DOMAIN = "@heliumedu.test"
TIME_ZONE = "America/Chicago"
SETUP_COMPLETE = 2
SETUP_TIMEOUT_SECONDS = 180
THROTTLE_RETRIES = 5
EXTERNAL_FEED_ATTEMPTS = 3
EXTERNAL_FEED_RETRY_SECONDS = 10
TOKEN_MINIMUM_REMAINING_SECONDS = 120
HOLIDAYS_CALENDAR = "U.S. Holidays"


class FixtureError(Exception):
    pass


if "SCREENSHOTS_RUN_DIR" not in os.environ:
    sys.exit("❌ SCREENSHOTS_RUN_DIR isn't set; make screenshots sets it to the run's directory.")
RUN_DIR = Path(os.environ["SCREENSHOTS_RUN_DIR"])
ACCOUNTS_FILE = RUN_DIR / "accounts.json"
TOKENS_FILE = RUN_DIR / "tokens.json"
STATE_FILE = RUN_DIR / "state.json"


def request(method, path, body=None, token=None):
    """Waits out the platform's rate limits (registration is limited per email), so a rerun soon after one works."""
    data = json.dumps(body).encode() if body is not None else None
    for _ in range(THROTTLE_RETRIES):
        req = urllib.request.Request(f"{API}{path}", data=data, method=method)
        req.add_header("Content-Type", "application/json")
        if token:
            req.add_header("Authorization", f"Bearer {token}")
        try:
            with urllib.request.urlopen(req) as response:
                raw = response.read()
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as e:
            if e.code != 429:
                raise FixtureError(f"{method} {path} → {e.code}: {e.read().decode()[:300]}") from e
            time.sleep(int(e.headers.get("Retry-After", 60)) + 1)
    raise FixtureError(f"{method} {path} is still rate-limited.")


def load_account(role="student"):
    if not ACCOUNTS_FILE.exists():
        raise FixtureError("No screenshots accounts; run bootstrap first.")
    return json.loads(ACCOUNTS_FILE.read_text())[role]


def token(role="student"):
    """Reused until it's about to expire: the platform allows only a few sign-ins a minute, and the app being
    photographed signs in too."""
    tokens = json.loads(TOKENS_FILE.read_text()) if TOKENS_FILE.exists() else {}
    access = tokens.get(role)
    if access and jwt_expiry(access) - time.time() > TOKEN_MINIMUM_REMAINING_SECONDS:
        return access
    account = load_account(role)
    access = request("POST", "/auth/token/", {"email": account["email"], "password": account["password"]})["access"]
    tokens[role] = access
    TOKENS_FILE.write_text(json.dumps(tokens))
    return access


def jwt_expiry(access):
    payload = access.split(".")[1]
    return json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))["exp"]


def verification_code(email):
    script = (
        "from django.contrib.auth import get_user_model\n"
        f"print(get_user_model().objects.get(email={email!r}).verification_code)\n"
    )
    result = subprocess.run(
        ["docker", "exec", API_CONTAINER, "python", "manage.py", "shell", "-c", script],
        capture_output=True, text=True, check=True,
    )
    return result.stdout.strip().splitlines()[-1]


def wait_for_setup(access):
    deadline = time.time() + SETUP_TIMEOUT_SECONDS
    while time.time() < deadline:
        if request("GET", "/auth/user/", token=access)["settings"]["setup_state"] == SETUP_COMPLETE:
            return
        time.sleep(3)
    raise FixtureError("The example schedule didn't finish importing; is the worker running?")


def whats_new_version():
    source = (REPO / "lib/core/whats_new_service.dart").read_text()
    marker = "currentWhatsNewVersion = "
    return int(source.split(marker, 1)[1].split(";", 1)[0])


def delete_previous_accounts():
    script = (
        "from django.contrib.auth import get_user_model\n"
        "from django.db.models import Q\n"
        f"get_user_model().objects.filter(Q(email__startswith={STUDENT_EMAIL_PREFIX!r}, "
        f"email__endswith={STUDENT_EMAIL_DOMAIN!r}) | Q(email={IMPORTER_EMAIL!r})).delete()\n"
    )
    subprocess.run(["docker", "exec", API_CONTAINER, "python", "manage.py", "shell", "-c", script],
                   capture_output=True, check=True)


def register(email):
    password = secrets.token_urlsafe(18)
    request("POST", "/auth/user/register/", {"email": email, "password": password, "time_zone": TIME_ZONE})
    code = verification_code(email)
    query = urllib.parse.urlencode({"email": email, "code": code, "welcome-email": "false"})
    access = request("GET", f"/auth/user/verify/?{query}")["access"]
    request("POST", "/auth/user/setup/", token=access)
    wait_for_setup(access)
    request("PUT", "/auth/user/settings/", {
        "time_zone": TIME_ZONE,
        "getting_started_due": False,
        "whats_new_version_seen": whats_new_version(),
    }, token=access)
    return {"email": email, "password": password}


def term_start(access):
    groups = request("GET", "/planner/coursegroups/", token=access)
    if len(groups) != 1:
        raise FixtureError(f"Expected the example schedule's one term, found {len(groups)}.")
    return datetime.date.fromisoformat(groups[0]["start_date"])


def bootstrap():
    delete_previous_accounts()
    accounts = {
        "student": register(f"{STUDENT_EMAIL_PREFIX}{secrets.token_hex(4)}{STUDENT_EMAIL_DOMAIN}"),
        "importer": register(IMPORTER_EMAIL),
    }
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    ACCOUNTS_FILE.write_text(json.dumps(accounts))
    STATE_FILE.unlink(missing_ok=True)
    TOKENS_FILE.unlink(missing_ok=True)
    access = token()
    set_holidays_shown(access, False)
    print(" ".join(account["email"] for account in accounts.values()))


def all_homework(access):
    return request("GET", "/planner/homework/", token=access)


def find_homework(access, title):
    matches = [h for h in all_homework(access) if h["title"] == title]
    if len(matches) != 1:
        raise FixtureError(f"Expected one assignment titled {title!r}, found {len(matches)}.")
    return matches[0]


def find_note(access, title):
    matches = [n for n in request("GET", "/planner/notes/", token=access) if n["title"] == title]
    if len(matches) != 1:
        raise FixtureError(f"Expected one note titled {title!r}, found {len(matches)}.")
    return matches[0]


def homework_path(access, homework):
    course = next(c for c in request("GET", "/planner/courses/", token=access) if c["id"] == homework["course"])
    return f"/planner/coursegroups/{course['course_group']}/courses/{course['id']}/homework/{homework['id']}/"


def patch_homework(access, title, changes):
    homework = find_homework(access, title)
    before = {key: homework[key] for key in changes}
    request("PATCH", homework_path(access, homework), changes, token=access)
    return {"title": title, "before": before}


def restore_homework(access, change):
    homework = find_homework(access, change["title"])
    request("PATCH", homework_path(access, homework), change["before"], token=access)


def uncheck_assignments(access, assignments):
    """Marks each (title, class) assignment incomplete, returning the ids to mark complete again."""
    homework = all_homework(access)
    unchecked = []
    for title, course_title in assignments:
        course_id = find_course(access, course_title)["id"]
        matches = [h for h in homework if h["title"] == title and h["course"] == course_id]
        if len(matches) != 1:
            raise FixtureError(f"Expected one assignment titled {title!r} in {course_title!r}, found {len(matches)}.")
        request("PATCH", homework_path(access, matches[0]), {"completed": False}, token=access)
        unchecked.append(matches[0]["id"])
    return unchecked


def check_assignments(access, homework_ids):
    for homework in all_homework(access):
        if homework["id"] in homework_ids:
            request("PATCH", homework_path(access, homework), {"completed": True}, token=access)


def dismiss_due_reminders(access):
    due = request("GET", "/planner/reminders/?sent=true&dismissed=false", token=access)
    for reminder in due:
        request("PATCH", f"/planner/reminders/{reminder['id']}/", {"dismissed": True}, token=access)
    return [reminder["id"] for reminder in due]


def undismiss_reminders(access, reminder_ids):
    for reminder_id in reminder_ids:
        request("PATCH", f"/planner/reminders/{reminder_id}/", {"dismissed": False}, token=access)


def find_course(access, title):
    matches = [c for c in request("GET", "/planner/courses/", token=access) if c["title"].startswith(title)]
    if len(matches) != 1:
        raise FixtureError(f"Expected one class titled {title!r}, found {len(matches)}.")
    return matches[0]


def course_path(course):
    return f"/planner/coursegroups/{course['course_group']}/courses/{course['id']}/"


def share_course(access, title):
    course = find_course(access, title)
    request("PATCH", course_path(course), {"share_enabled": True}, token=access)
    return title


def unshare_course(access, title):
    request("PATCH", course_path(find_course(access, title)), {"share_enabled": False}, token=access)


def add_external_calendar(access):
    calendar_id = add_mit_events(access)
    set_holidays_shown(access, True)
    return calendar_id


def add_mit_events(access):
    """The platform fetches the feed to check it, so an outage on MIT's side is waited out."""
    for attempt in range(1, EXTERNAL_FEED_ATTEMPTS + 1):
        try:
            return request("POST", "/feed/externalcalendars/", {
                "title": "MIT Events",
                "url": "https://calendar.mit.edu/calendar.ics",
                "color": "#024b35",
                "shown_on_calendar": False,
            }, token=access)["id"]
        except FixtureError as e:
            if "not reachable" not in str(e) or attempt == EXTERNAL_FEED_ATTEMPTS:
                raise
            time.sleep(EXTERNAL_FEED_RETRY_SECONDS)


def remove_external_calendar(access, calendar_id):
    request("DELETE", f"/feed/externalcalendars/{calendar_id}/", token=access)
    set_holidays_shown(access, False)


def set_holidays_shown(access, shown):
    calendar = next(c for c in request("GET", "/feed/externalcalendars/", token=access)
                    if c["title"] == HOLIDAYS_CALENDAR)
    request("PATCH", f"/feed/externalcalendars/{calendar['id']}/", {"shown_on_calendar": shown}, token=access)


# Each state: how to apply it (returning what restoring needs) and how to restore it.
STATES = {
    # The assignment the phone shot edits: complete with a grade, so the form's grade field shows.
    "edit-assignment": (
        lambda access: patch_homework(access, "Essay 7", {"completed": True, "current_grade": "90/100"}),
        restore_homework,
    ),
    # Only the first shots show the bell's count (Month view; Reminders on the web); the rest are taken with the due
    # reminders dismissed.
    "bell-cleared": (dismiss_due_reminders, undismiss_reminders),
    # The External Calendars shot: live feeds, so no other shot shows their events.
    "external-calendar": (add_external_calendar, remove_external_calendar),
    # The share shots: one class shared, its link opened by the importer.
    "shared-class": (lambda access: share_course(access, "Creative Writing"), unshare_course),
    # The shots with some finished work left unchecked, as (title, class).
    **{f"unchecked-{shot}": (lambda access, assignments=assignments: uncheck_assignments(access, assignments),
                             check_assignments)
       for shot, assignments in {
           "phone-todos": [("Homework 4", "Fundamentals"), ("Short Stories 3", "Creative Writing"),
                           ("Quiz 3", "Intro to Psychology"), ("Essay 5", "Creative Writing")],
           "tablet-todos": [("Chapters 3-4", "Intro to Psychology"), ("Quiz 2", "Intro to Psychology"),
                            ("Essay 3", "Creative Writing"), ("Project 1", "Fundamentals"),
                            ("Reading (Chapters 5-8)", "Creative Writing"), ("Chapters 5-6", "Intro to Psychology"),
                            ("Midterm", "Fundamentals"), ("Case Study 2", "Intro to Psychology"),
                            ("Quiz 4", "Fundamentals"), ("Midterm", "Intro to Psychology"),
                            ("Essay 4", "Creative Writing")],
           "duo-todos": [("Reading (Chapters 5-8)", "Creative Writing"), ("Chapters 5-6", "Intro to Psychology"),
                         ("Midterm", "Fundamentals"), ("Midterm", "Intro to Psychology"),
                         ("Essay 4", "Creative Writing")],
           "agenda": [("Essay 5", "Creative Writing"), ("Project 2", "Fundamentals"), ("Homework 5", "Fundamentals")],
           "week-view": [("Homework 5", "Fundamentals"), ("Quiz 3", "Intro to Psychology")],
           "web-todos": [("Quiz 2", "Intro to Psychology"), ("Quiz 4", "Fundamentals")],
       }.items()},
}


def saved_states():
    return json.loads(STATE_FILE.read_text()) if STATE_FILE.exists() else {}


def apply_state(name):
    saved = saved_states()
    if name in saved:
        return
    saved[name] = STATES[name][0](token())
    STATE_FILE.write_text(json.dumps(saved))


def restore_state(name):
    saved = saved_states()
    if name not in saved:
        return
    STATES[name][1](token(), saved.pop(name))
    STATE_FILE.write_text(json.dumps(saved))


def term_date(day_offset):
    return (term_start(token()) + datetime.timedelta(days=day_offset)).isoformat()


def main(args):
    match args:
        case ["bootstrap"]:
            bootstrap()
        case ["credentials", *role] if role in ([], ["importer"]):
            account = load_account(*role)
            print(account["email"], account["password"])
        case ["share-token", title]:
            print(find_course(token(), title)["share_token"])
        case ["id", "course", title]:
            print(find_course(token(), title)["id"])
        case ["id", "note", title]:
            print(find_note(token(), title)["id"])
        case ["id", "homework", title]:
            print(find_homework(token(), title)["id"])
        case ["term-date", day_offset]:
            print(term_date(int(day_offset)))
        case ["apply", state] if state in STATES:
            apply_state(state)
        case ["restore", state] if state in STATES:
            restore_state(state)
        case _:
            print(__doc__.strip(), file=sys.stderr)
            return 2
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except FixtureError as e:
        print(f"❌ {e}", file=sys.stderr)
        sys.exit(1)
