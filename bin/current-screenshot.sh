#!/usr/bin/env bash
# Shows the screenshot a capture will replace in Preview, so it can be compared with the screen being captured.
#
#   bin/current-screenshot.sh open <png>    opens it (or says there isn't one yet)
#   bin/current-screenshot.sh close <png>   closes it, leaving any other Preview windows open

set -uo pipefail

action="$1"
path="$(cd "$(dirname "$2")" 2>/dev/null && pwd)/$(basename "$2")"

case "$action" in
  open)
    if [[ -f "$path" ]]; then
      open -a Preview "$path"
    else
      echo "    (no current screenshot to compare: $(basename "$path") is new)"
    fi
    ;;
  close)
    osascript -e "if application \"Preview\" is running then tell application \"Preview\" to close (every document whose path is \"$path\")" \
      >/dev/null 2>&1 || true
    ;;
esac
