#!/usr/bin/env python3
"""Fails on a raw Flutter widget in lib where Helium has its own version.

Each rule names the raw widget, the Helium replacement, and the files allowed to use the raw widget, with how many
times each may.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCAN_DIR = ROOT / "lib"
PRESENTATION = "presentation/"

SCROLL_VIEW_INSET_HELPERS = {
    PRESENTATION + "ui/layout/helium_full_screen_scroll_view.dart": 1,
    PRESENTATION + "ui/layout/responsive_center_card.dart": 1,
    PRESENTATION + "ui/dialogs/helium_menu.dart": 1,
}
SCROLL_VIEW_CLEAR_OF_BOTTOM_EDGE = {
    PRESENTATION + "ui/dialogs/base_dialog_state.dart": 1,
    PRESENTATION + "core/dialogs/whats_new_dialog.dart": 1,
    PRESENTATION + "features/settings/views/settings_screen.dart": 1,
    PRESENTATION + "features/courses/dialogs/grade_scale_dialog.dart": 1,
    PRESENTATION + "features/grades/dialogs/grade_calculator_dialog.dart": 1,
    PRESENTATION + "features/grades/dialogs/grade_projection_tab.dart": 1,
    PRESENTATION + "features/planner/widgets/planner_filter_menu.dart": 1,
}
SCROLL_VIEW_ABOVE_TAB_BAR = {
    PRESENTATION + "features/grades/views/grades_screen.dart": 1,
    PRESENTATION + "features/planner/views/planner_screen.dart": 1,
}

RULES = [
    (
        "SingleChildScrollView",
        "HeliumFullScreenScrollView (or HeliumFullScreenScrollView.insetOf), so the last item clears the iPhone home "
        "indicator; allow-list a file only if it can never reach the screen's bottom edge",
        {**SCROLL_VIEW_INSET_HELPERS, **SCROLL_VIEW_CLEAR_OF_BOTTOM_EDGE, **SCROLL_VIEW_ABOVE_TAB_BAR},
    ),
    (
        "DropdownButtonFormField",
        "HeliumDropdown",
        {PRESENTATION + "ui/components/helium_dropdown.dart": 1},
    ),
    (
        "DropdownButton",
        "HeliumDropdown",
        {
            # The page-header group switcher: its menu carries Edit, Share and Add Group, not form options.
            PRESENTATION + "ui/components/group_dropdown.dart": 1,
        },
    ),
    (
        "ElevatedButton",
        "HeliumElevatedButton",
        {PRESENTATION + "ui/components/helium_elevated_button.dart": 1},
    ),
    (
        "CheckboxListTile",
        "HeliumCheckboxListTile",
        {PRESENTATION + "ui/components/helium_checkbox_list_tile.dart": 1},
    ),
    (
        "showModalBottomSheet",
        "showHeliumBottomSheet",
        {PRESENTATION + "ui/dialogs/helium_bottom_sheet.dart": 1},
    ),
    (
        "showMenu",
        "showHeliumMenu",
        {PRESENTATION + "ui/dialogs/helium_menu.dart": 1},
    ),
    (
        "IconButton.outlined",
        "HeliumIconButton.outlined",
        {PRESENTATION + "ui/components/helium_icon_button.dart": 1},
    ),
    (
        "TextFormField",
        "HeliumTextFormField (or HeliumPasswordField)",
        {
            PRESENTATION + "ui/components/helium_text_form_field.dart": 1,
            # A borderless read-only field inset in its own bordered strip beside the sign-in provider badges.
            PRESENTATION + "ui/components/account_email_field.dart": 1,
            # The text half of a combined field: its arrow buttons sit in the field's suffix.
            PRESENTATION + "ui/components/spinner_field.dart": 1,
            # Autocomplete's field: it opens the options list on tap and closes it on a tap outside.
            PRESENTATION + "ui/components/searchable_dropdown.dart": 1,
        },
    ),
    (
        "TextField",
        "HeliumTextFormField (or HeliumSearchField)",
        {
            # The note editor's find bar: a borderless field in its own bordered strip beside its match controls.
            PRESENTATION + "ui/components/quill_search_bar.dart": 1,
        },
    ),
    (
        "QuillEditor",
        "HeliumQuillEditor",
        {PRESENTATION + "ui/components/helium_quill_editor.dart": 1},
    ),
]


def _constructor_call(name: str) -> re.Pattern:
    return re.compile(r"(?<![\w.])" + re.escape(name) + r"\b(?=\s*(?:<|\(|\.(?!styleFrom\b)[a-z]\w*\s*\())")


def main() -> int:
    sources = {
        path.relative_to(SCAN_DIR).as_posix(): path.read_text(encoding="utf-8")
        for path in sorted(SCAN_DIR.rglob("*.dart"))
    }
    failures = []
    for raw, replacement, allowed in RULES:
        pattern = _constructor_call(raw)
        for relative, text in sources.items():
            count = len(pattern.findall(text))
            if count > allowed.get(relative, 0):
                failures.append(f"lib/{relative}: {count} raw {raw}; use {replacement}")

    if failures:
        print("Use the Helium version of each raw widget below, or add the file to the rule's allow list in "
              "bin/check-helium-widgets.py with the reason:")
        print("\n".join(failures))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
