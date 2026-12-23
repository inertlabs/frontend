#!/usr/bin/env python3
"""Fails on an integration test that sets a field's text instead of typing it.

Integration tests type through typeInto, pressKeys or pressChord (integration_test/helpers/test_app.dart), real
browser key presses, so a regression in how the app takes keystrokes fails a test.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCAN_DIR = ROOT / "integration_test"
SET_TEXT = re.compile(r"\b(enterText|updateEditingValue|showKeyboard)\s*\(|\.text\s*=[^=]")


def main() -> int:
    failures = []
    for path in sorted(SCAN_DIR.rglob("*.dart")):
        for number, line in enumerate(path.read_text().splitlines(), start=1):
            if SET_TEXT.search(line):
                failures.append(f"{path.relative_to(ROOT)}:{number}: {line.strip()}")

    if failures:
        print("Integration tests type with typeInto, pressKeys or pressChord, never set a field's text:")
        print("\n".join(failures))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
