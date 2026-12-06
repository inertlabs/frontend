#!/usr/bin/env python3
"""Fails on any ARB message the app doesn't read, and on any translation of a message English no longer has."""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIB_DIR = ROOT / "lib"
L10N_DIR = LIB_DIR / "l10n"
TEMPLATE_ARB = L10N_DIR / "app_en.arb"


def message_keys(arb):
    return {key for key in json.loads(arb.read_text(encoding="utf-8")) if not key.startswith("@")}


def unread_keys(keys):
    source = "\n".join(
        path.read_text(encoding="utf-8") for path in LIB_DIR.rglob("*.dart") if L10N_DIR not in path.parents
    )
    read = set(re.findall(r"\.([a-z]\w*)\b", source))
    return sorted(keys - read)


def main():
    keys = message_keys(TEMPLATE_ARB)
    failed = False

    unread = unread_keys(keys)
    if unread:
        failed = True
        print(f"{TEMPLATE_ARB.name}: {len(unread)} message(s) the app doesn't read:", file=sys.stderr)
        print("\n".join(f"    {key}" for key in unread), file=sys.stderr)

    for arb in sorted(L10N_DIR.glob("app_*.arb")):
        if arb == TEMPLATE_ARB:
            continue
        stale = sorted(message_keys(arb) - keys)
        if stale:
            failed = True
            print(f"{arb.name}: {len(stale)} message(s) {TEMPLATE_ARB.name} no longer has:", file=sys.stderr)
            print("\n".join(f"    {key}" for key in stale), file=sys.stderr)

    if failed:
        return 1
    print("Messages OK: the app reads every message, and every translation has one in English.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
