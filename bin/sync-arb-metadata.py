#!/usr/bin/env python3
"""Rewrites every translation ARB in app_en.arb's key order, with each message's metadata copied from app_en.arb.

With --check, writes nothing and fails while any translation ARB is out of sync.
"""

import json
import sys
from pathlib import Path

L10N_DIR = Path(__file__).resolve().parent.parent / "lib" / "l10n"
TEMPLATE_ARB = L10N_DIR / "app_en.arb"


def read_arb(arb):
    return json.loads(arb.read_text(encoding="utf-8"))


def render_arb(entries):
    return json.dumps(entries, indent=2, ensure_ascii=False) + "\n"


def synced(template, translation):
    messages = [key for key in translation if not key.startswith("@")]
    ordered = [key for key in template if key in messages] + [key for key in messages if key not in template]
    entries = {key: value for key, value in translation.items() if key.startswith("@@")}
    for key in ordered:
        entries[key] = translation[key]
        if f"@{key}" in template:
            entries[f"@{key}"] = template[f"@{key}"]
    return entries


def main():
    check = "--check" in sys.argv[1:]
    template = read_arb(TEMPLATE_ARB)
    stale = []
    for arb in sorted(L10N_DIR.glob("app_*.arb")):
        if arb == TEMPLATE_ARB:
            continue
        expected = render_arb(synced(template, read_arb(arb)))
        if arb.read_text(encoding="utf-8") == expected:
            continue
        stale.append(arb.name)
        if not check:
            arb.write_text(expected, encoding="utf-8")
    if check and stale:
        print(f"Out of sync with app_en.arb, run make format: {', '.join(stale)}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
