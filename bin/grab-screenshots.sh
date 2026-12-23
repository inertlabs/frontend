#!/usr/bin/env bash
# Captures Helium marketing screenshots directly from the booted iOS Simulator
# or Android Emulator and frames each via fastlane frameit. The plain framed PNG
# goes to screenshots/framed/ (the device mockups and press kit come from there), and a
# captioned copy for the store listing (bin/caption-screenshot.sh) goes into the
# relevant fastlane directory:
#
#   ios/fastlane/screenshots/en-US/
#   android/fastlane/metadata/android/en-US/images/phoneScreenshots/
#   android/fastlane/metadata/android/en-US/images/tenInchScreenshots/
#
# Captions live in bin/screenshot-captions.csv, keyed by shot name.
#
# Filenames are prefixed with a 2-digit ordinal (01-, 02-, ...) matching each
# shot's position in the PHONE_SHOTS / TABLET_SHOTS arrays — fastlane uploads
# screenshots in alphabetical filename order, so the prefix preserves display
# order in the App Store and Play Store listings.
#
# Runs unattended against the local platform, built and started from a sibling
# platform checkout when there is one (make start-platform otherwise): it registers a
# fresh account with the example schedule (bin/screenshot-fixtures.py), then for each
# device boots the simulator or emulator, installs and launches Helium on it, signs in,
# puts each shot's screen in place (bin/screenshot-driver.py), captures, and shuts the
# device down after its shots, then runs the web capture (bin/grab-screenshots-web.py).
# The example schedule is dated from the day the account is created, so the run moves the
# Mac's clock to CAPTURE_DATE, the day the shots are set on, and back when it ends; it asks
# for the sudo password once, up front. Builds can't be signed with the clock moved, so
# Helium is built for web and every device, pointed at the local API, before the move.
#
# --interactive signs in the same way but leaves each shot's navigation to you: the script
# prompts at every step with the framed shot it will replace open in Preview to compare.
#
# To redo part of a run: SKIP_DEVICES="iphone ipad" skips those devices, ONLY_SHOTS="grades todos" captures only
# those shots on the rest, and SKIP_WEB=1 skips the web capture.
#
# Requires:
#   - xcrun simctl (Xcode CLT)        for iOS capture
#   - adb (Android Platform Tools)    for Android capture
#   - fastlane frameit                for device framing
#   - ImageMagick 7+ (magick)            for Pixel Tablet composite
#   - idb (brew install facebook/fb/idb-companion, fb-idb, which make screenshots installs into .venv) for iOS input
#   - hinge (brew install artemnovichkov/tap/hinge) to unfold the iPhone Duo
#   - Docker, for the local platform
#   - flutter, and the "iPhone 17 Pro" / "iPhone Duo" / "iPad Pro 13-inch (M5)"
#     simulators and Pixel_5 / Pixel_Tablet AVDs

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$REPO/bin/image-helpers.sh"

INTERACTIVE=false
[[ "${1:-}" == "--interactive" ]] && INTERACTIVE=true
# The day the shots are set on: the next first Monday of a month that is four weeks after the previous month's
# first Monday. The example term starts on the previous month's first Monday, so today is always its 28th day. The
# clock only ever moves forward: certificates issued since an earlier date would fail HTTPS on the whole Mac.
next_capture_date() {
  python3 - <<'PYTHON'
import datetime

def first_monday(day):
    first = day.replace(day=1)
    return first + datetime.timedelta(days=-first.weekday() % 7)

today = datetime.date.today()
month = today
while True:
    monday = first_monday(month)
    previous = first_monday(monday.replace(day=1) - datetime.timedelta(days=1))
    if monday >= today and monday - previous == datetime.timedelta(weeks=4):
        print(monday)
        break
    month = monday.replace(day=28) + datetime.timedelta(days=7)
PYTHON
}
CAPTURE_DATE="${CAPTURE_DATE:-$(next_capture_date)}"
# Certificates are renewed with about a month left, so a longer jump could find some expired.
MAXIMUM_CLOCK_JUMP_DAYS=35
LOCAL_API="http://localhost:8000"
PLATFORM_CONTAINERS=(platform-db-1 platform-cache-1 platform-storage-1 platform-api-1 platform-worker-1)
APP_ID="com.heliumedu.heliumapp"
IOS_BUILD="$REPO/build/ios/screenshots"
IOS_APP="$IOS_BUILD/Build/Products/Debug-iphonesimulator/Helium.app"
ANDROID_APK="$REPO/build/app/outputs/flutter-apk/app-debug.apk"
DRIVER="$REPO/bin/screenshot-driver.py"
FIXTURES="$REPO/bin/screenshot-fixtures.py"
IOS_DEST="$REPO/ios/fastlane/screenshots/en-US"
ANDROID_PHONE_DEST="$REPO/android/fastlane/metadata/android/en-US/images/phoneScreenshots"
ANDROID_TABLET_DEST="$REPO/android/fastlane/metadata/android/en-US/images/tenInchScreenshots"
FRAMED_ROOT="$REPO/screenshots/framed"
WEB_SCRIPT="$REPO/bin/grab-screenshots-web.py"
WEB_PYTHON="${WEB_PYTHON:-$REPO/.venv/bin/python}"
WORKDIR=$(mktemp -d)
SCREENSHOTS_RUN_DIR=$(mktemp -d)
export SCREENSHOTS_RUN_DIR
sudo_keepalive_pid=""
clock_restorer_pid=""

mkdir -p "$IOS_DEST" "$ANDROID_PHONE_DEST" "$ANDROID_TABLET_DEST" \
  "$FRAMED_ROOT/ios" "$FRAMED_ROOT/android-phone" "$FRAMED_ROOT/android-tablet"
# The sign-up shot stands in for the local platform's /info while the platform is stopped.
restore_local_platform() {
  local stand_in="$SCREENSHOTS_RUN_DIR/info-stand-in.pid"
  [[ -f "$stand_in" ]] || return 0
  kill "$(cat "$stand_in")" 2>/dev/null || true
  rm -f "$stand_in"
  docker start platform-api-1 >/dev/null
}
# Each step that left a shot as it was: "<device> <shot> <step>". Listed at the end, which then fails the run.
FAILED_STEPS=()
record_failure() {
  FAILED_STEPS+=("$1  $2  $3")
}

report_failures() {
  echo ""
  if (( ${#FAILED_STEPS[@]} == 0 )); then
    echo "✅ Every shot was captured."
    return 0
  fi
  echo "❌ ${#FAILED_STEPS[@]} failed; their shots were left as they were:" >&2
  printf '  %s\n' "${FAILED_STEPS[@]}" >&2
  return 1
}

# The run's accounts and state go with it; a failed step's screens stay for a look.
clean_up_run() {
  if [[ -d "$SCREENSHOTS_RUN_DIR/failures" ]]; then
    echo "Screens where a step failed: $SCREENSHOTS_RUN_DIR/failures"
  else
    rm -rf "$SCREENSHOTS_RUN_DIR"
  fi
  rm -rf "$WORKDIR"
}
trap 'trap "" INT TERM; restore_clock; stop_device; restore_local_platform; clean_up_run' EXIT

# ─── shot lists per device class ─────────────────────────────────────────
PHONE_SHOTS=(month-view grades edit-note todos agenda edit-assignment create-account)
TABLET_SHOTS=(month-view grades edit-note todos week-view classes)
# One shot per listing shows dark mode; the rest stay light.
DARK_SHOTS=(agenda week-view)
# Only this shot shows the notification bell's count; the rest are taken with it cleared.
BELL_SHOT=month-view

# ─── capture helpers ─────────────────────────────────────────────────────
# Captures from the booted simulator of the step's device, so several simulators
# can stay booted; `simctl io booted` would pick one of them arbitrarily. The
# Duo has two screens, so its shots come from the inner one.
capture_ios() {
  local out="$1"
  local device_slug="$2"
  if ! command -v xcrun >/dev/null; then
    echo "  ❌ xcrun not found; install Xcode Command Line Tools." >&2
    return 1
  fi
  local name
  name=$(device_target "$device_slug")
  local udids
  udids=$(xcrun simctl list devices booted | awk -v name="$name" '
    { line = $0; sub(/^[ \t]+/, "", line) }
    index(line, name " (") == 1 && /\(Booted\)/ && match(line, /\([0-9A-F-]{36}\)/) {
      print substr(line, RSTART + 1, RLENGTH - 2)
    }')
  local count
  count=$(printf '%s' "$udids" | grep -c . || true)
  if [[ "$count" -eq 0 ]]; then
    echo "  ❌ No booted $name simulator." >&2
    return 1
  fi
  if [[ "$count" -gt 1 ]]; then
    echo "  ❌ Multiple booted $name simulators; shut down all but one." >&2
    return 1
  fi
  if [[ "$device_slug" == "duo" ]]; then
    xcrun simctl io "$udids" screenshot --display=primary-1 "$out" >/dev/null 2>&1
  else
    xcrun simctl io "$udids" screenshot "$out" >/dev/null 2>&1
  fi
}

# Captures from the connected device of the step's kind (phone or tablet, by
# Android's own tablet flag), so a phone and a tablet emulator can both run.
capture_android() {
  local out="$1"
  local device_slug="$2"
  if ! command -v adb >/dev/null; then
    echo "  ❌ adb not found; install Android Platform Tools." >&2
    return 1
  fi
  local want_tablet=false
  [[ "$device_slug" == "pixel-tablet" ]] && want_tablet=true
  local kind="phone"
  $want_tablet && kind="tablet"
  local matches=()
  local serial characteristics is_tablet
  for serial in $(adb devices | tail -n +2 | awk '$2=="device"{print $1}'); do
    characteristics=$(adb -s "$serial" shell getprop ro.build.characteristics | tr -d '\r')
    is_tablet=false
    [[ "$characteristics" == *tablet* ]] && is_tablet=true
    [[ "$is_tablet" == "$want_tablet" ]] && matches+=("$serial")
  done
  if [[ ${#matches[@]} -eq 0 ]]; then
    echo "  ❌ No Android $kind emulator/device connected." >&2
    return 1
  fi
  if [[ ${#matches[@]} -gt 1 ]]; then
    echo "  ❌ Multiple Android ${kind}s connected; only run one." >&2
    return 1
  fi
  adb -s "${matches[0]}" exec-out screencap -p > "$out"
}

# ─── devices ─────────────────────────────────────────────────────────────
EMULATOR="${ANDROID_HOME:-$HOME/Library/Android/sdk}/emulator/emulator"
running_ios_udid=""
running_android_serial=""

device_target() {
  case "$1" in
    iphone)       echo "iPhone 17 Pro" ;;
    duo)          echo "iPhone Duo" ;;
    ipad)         echo "iPad Pro 13-inch (M5)" ;;
    pixel-phone)  echo "Pixel_5" ;;
    pixel-tablet) echo "Pixel_Tablet" ;;
  esac
}

simulator_udid() {
  xcrun simctl list devices available | awk -v name="$1" '
    { line = $0; sub(/^[ \t]+/, "", line) }
    index(line, name " (") == 1 && match(line, /\([0-9A-F-]{36}\)/) {
      print substr(line, RSTART + 1, RLENGTH - 2); exit
    }'
}

build_helium() {
  echo "Building Helium for the simulators and emulators ..."
  local defines=(--dart-define=PROJECT_API_HOST="$LOCAL_API" --dart-define=SCREENSHOTS=true)
  # arm64 only: Xcode 27's lipo rejects the two-architecture check a universal simulator build runs.
  (cd "$REPO" && flutter build ios --simulator --debug --config-only "${defines[@]}" &&
    xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug -sdk iphonesimulator \
      -destination "generic/platform=iOS Simulator" -derivedDataPath "$IOS_BUILD" ARCHS=arm64 build &&
    flutter build apk --debug "${defines[@]}") >"$WORKDIR/flutter-build.log" 2>&1 || {
    echo "❌ The build failed; see the log below." >&2
    tail -20 "$WORKDIR/flutter-build.log" >&2
    exit 1
  }
}

start_ios() {
  local name="$1"
  local udid
  udid=$(simulator_udid "$name")
  if [[ -z "$udid" ]]; then
    echo "  ❌ No '$name' simulator; create it in Xcode." >&2
    return 1
  fi
  xcrun simctl boot "$udid" 2>/dev/null || true
  running_ios_udid="$udid"
  open -a "Device Hub" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null &&
    xcrun simctl install "$udid" "$IOS_APP" &&
    xcrun simctl launch "$udid" "$APP_ID" >/dev/null
}

wait_for_android() {
  local avd="$1" serial attempt
  for attempt in $(seq 1 100); do
    for serial in $(adb devices | awk 'NR > 1 && $2 == "device" { print $1 }'); do
      if [[ "$(adb -s "$serial" emu avd name 2>/dev/null | head -1 | tr -d '\r')" == "$avd" ]] &&
        [[ "$(adb -s "$serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]; then
        echo "$serial"
        return 0
      fi
    done
    sleep 3
  done
  echo "  ❌ The $avd emulator did not boot." >&2
  return 1
}

start_android() {
  local avd="$1" serial
  "$EMULATOR" -avd "$avd" -no-snapshot-load -no-snapshot-save >/dev/null 2>&1 &
  serial=$(wait_for_android "$avd") || return 1
  running_android_serial="$serial"
  # An emulator boots on the Mac's clock, the shots' date, only with network time off; wiping an AVD turns it on.
  if [[ "$(adb -s "$serial" shell settings get global auto_time | tr -d '\r')" != 0 ]]; then
    adb -s "$serial" shell settings put global auto_time 0
    # Android saves settings a moment after they change.
    sleep 5
    adb -s "$serial" reboot
    adb -s "$serial" wait-for-disconnect
    serial=$(wait_for_android "$avd") || return 1
  fi
  adb -s "$serial" reverse tcp:8000 tcp:8000 >/dev/null
  # A fresh install: replacing the debug APK in place needs room for two copies, more than the tablet AVD has.
  adb -s "$serial" uninstall "$APP_ID" >/dev/null 2>&1
  adb -s "$serial" install "$ANDROID_APK" >/dev/null &&
    adb -s "$serial" shell am start -n "$APP_ID/.MainActivity" >/dev/null
}

start_device() {
  local target
  target=$(device_target "$1")
  echo "  Starting $target ..."
  case "$1" in
    iphone|duo|ipad) start_ios "$target" ;;
    *)           start_android "$target" ;;
  esac
}

stop_device() {
  if [[ -n "$running_ios_udid" ]]; then
    xcrun simctl status_bar "$running_ios_udid" clear 2>/dev/null || true
    xcrun simctl ui "$running_ios_udid" appearance light 2>/dev/null || true
    xcrun simctl shutdown "$running_ios_udid" 2>/dev/null || true
    pkill -f "idb_companion --udid $running_ios_udid" 2>/dev/null || true
    running_ios_udid=""
  fi
  if [[ -n "$running_android_serial" ]]; then
    adb -s "$running_android_serial" emu kill >/dev/null 2>&1 || true
    running_android_serial=""
  fi
}

# ─── framing ─────────────────────────────────────────────────────────────
# frameit operates on every .png in cwd, producing <name>_framed.png.
# Framefile.json forces specific device types so framing works regardless of
# which fastlane version maps the resolution to which device name (the Pixel
# 5's is also the iPhone 12 mini's).
write_framefile() {
  # The iPhone frames have no black; their darkest colors match the other frames.
  cat > "$WORKDIR/Framefile.json" <<'FRAMEFILE'
{
  "device_frame_version": "1794655124",
  "default": {
    "frame": "BLACK"
  },
  "data": [
    { "filter": "_iphone",      "force_device_type": "iPhone 17 Pro", "frame": "DEEP_BLUE" },
    { "filter": "_duo",         "force_device_type": "iPhone Duo Inner", "frame": "NIGHT_SKY" },
    { "filter": "_ipad",        "force_device_type": "iPad Pro (12.9-inch) (4th generation)" },
    { "filter": "_pixel-phone", "force_device_type": "Google Pixel 5" }
  ]
}
FRAMEFILE
}

device_dir_for() {
  case "$1" in
    "$IOS_DEST")            echo "ios" ;;
    "$ANDROID_PHONE_DEST")  echo "android-phone" ;;
    "$ANDROID_TABLET_DEST") echo "android-tablet" ;;
  esac
}

# Keeps the plain framed shot and writes its captioned store copy to dest.
finish_framed() {
  local framed="$1"
  local slug="$2"
  local dest="$3"
  local name
  name="$(basename "$framed")"
  local framed_dir
  framed_dir="$FRAMED_ROOT/$(device_dir_for "$dest")"

  if copy_if_changed "$framed" "$framed_dir/$name"; then
    echo "  ✓ $framed_dir/$name"
  else
    echo "  ⊜ $framed_dir/$name unchanged"
  fi
  if ! "$REPO/bin/caption-screenshot.sh" "$framed" "$dest/$name" "$slug"; then
    echo "  ❌ Captioning failed for $name" >&2
    rm -f "$framed"
    exit 1
  fi
  rm -f "$framed"
}

frame_and_move() {
  local raw="$1"
  local slug="$2"
  local dest="$3"
  local framed="${slug}_framed.png"
  local platform=ios
  [[ "$slug" == *_pixel-phone ]] && platform=android

  write_framefile
  (
    cd "$WORKDIR"
    fastlane frameit "$platform" >/tmp/frameit.log 2>&1
  ) || true

  if [[ -f "$WORKDIR/$framed" ]]; then
    rm -f "$raw"
    finish_framed "$WORKDIR/$framed" "$slug" "$dest"
  else
    echo "  ❌ frameit failed to produce $framed" >&2
    echo "    Check /tmp/frameit.log for details." >&2
    echo "    Run: make screenshots" >&2
    rm -f "$raw"
    exit 1
  fi
}

# Pixel Tablet — frameit's catalog has no modern Android tablet frame.
# Source frame: jamesjingyi/mockup-device-frames (Porcelain colorway),
# rotated to portrait and tinted dark to match the Pixel 5 phone frame.
PIXEL_TABLET_FRAME="$REPO/bin/frame-pixel-tablet.png"

composite_pixel_tablet() {
  local raw="$1"
  local slug="$2"
  local dest="$3"
  local framed="$WORKDIR/${slug}_framed.png"

  magick "$PIXEL_TABLET_FRAME" \
    \( "$raw" -resize 1731x2747! \) \
    -gravity northwest -geometry +200+200 -composite \
    "$framed"
  rm -f "$raw"
  finish_framed "$framed" "$slug" "$dest"
}

# ─── per-screenshot loop ─────────────────────────────────────────────────
prompt_and_capture() {
  local capture_fn="$1"
  local device_slug="$2"
  local frame_mode="$3"
  local dest="$4"
  local index="$5"
  local shot="$6"

  local prefix
  prefix=$(printf "%02d" "$index")
  local slug="${prefix}-${shot}_${device_slug}"
  local raw="$WORKDIR/${slug}.png"

  echo ""
  if ! $INTERACTIVE; then
    echo "  → ${shot}"
    if ! "$DRIVER" "$device_slug" "$(running_target)" setup "$shot"; then
      echo "  ❌ Couldn't set up '${shot}'; skipping it." >&2
      record_failure "$device_slug" "$shot" "setup"
      "$DRIVER" "$device_slug" "$(running_target)" teardown "$shot" || true
      return 0
    fi
    if ! $capture_fn "$raw" "$device_slug"; then
      echo "  ❌ Capture failed for $slug" >&2
      record_failure "$device_slug" "$shot" "capture"
    fi
    if ! "$DRIVER" "$device_slug" "$(running_target)" teardown "$shot"; then
      echo "  ❌ Couldn't undo '${shot}'; later shots may show its changes." >&2
      record_failure "$device_slug" "$shot" "teardown"
    fi
    [[ -f "$raw" ]] || return 0
    echo "  📸 captured $(basename "$raw")"
    frame_shot "$raw" "$slug" "$dest" "$frame_mode"
    return 0
  fi

  local is_dark=false
  [[ " ${DARK_SHOTS[*]} " == *" $shot "* ]] && is_dark=true
  if $is_dark; then
    echo "  🌙 Switch Helium to dark mode for this shot (Settings, moon icon)."
  fi
  if [[ "$shot" == "grades" ]]; then
    echo "  📊 Show the Grades dashboard with the Grade Calculator closed."
  fi
  local current="$FRAMED_ROOT/$(device_dir_for "$dest")/${slug}_framed.png"
  "$REPO/bin/current-screenshot.sh" open "$current"
  read -r -p "  → Navigate to '${shot}'. Press Enter to capture, 's' to skip, 'q' to quit: " reply
  "$REPO/bin/current-screenshot.sh" close "$current"
  case "$reply" in
    q|Q) echo "Quitting."; exit 0 ;;
    s|S) echo "  ↷ skipped"; return 0 ;;
  esac

  if ! $capture_fn "$raw" "$device_slug"; then
    echo "  Capture failed; skipping $slug"
    record_failure "$device_slug" "$shot" "capture"
    return 0
  fi
  echo "  📸 captured $(basename "$raw")"
  if $is_dark; then
    echo "  ☀️  Switch Helium back to light mode before the next shot."
  fi

  frame_shot "$raw" "$slug" "$dest" "$frame_mode"
}

frame_shot() {
  case "$4" in
    frameit)      frame_and_move "$1" "$2" "$3" ;;
    pixel-tablet) composite_pixel_tablet "$1" "$2" "$3" ;;
  esac
}

running_target() {
  echo "${running_ios_udid:-$running_android_serial}"
}

run_device() {
  local label="$1"
  local slug="$2"
  local capture_fn="$3"
  local frame_mode="$4"
  local dest="$5"
  shift 5
  local shots=("$@")

  echo ""
  echo "════════════════════════════════════════════════════════════"
  echo "  $label  (${#shots[@]} screenshots → $dest)"
  echo "════════════════════════════════════════════════════════════"
  if [[ " ${SKIP_DEVICES:-} " == *" $slug "* ]]; then
    echo "Skipping $label (SKIP_DEVICES)."
    return 0
  fi
  if $INTERACTIVE; then
    echo "The example schedule's reminders are shared by every device, so restore them if a previous device"
    echo "cleared them: the bell should show its count for '$BELL_SHOT'."
    read -r -p "Press Enter to start the $label ('s' to skip this device): " reply
    if [[ "$reply" == "s" || "$reply" == "S" ]]; then
      echo "Skipping $label."
      return 0
    fi
  fi
  if ! start_device "$slug"; then
    echo "  ❌ Couldn't start the $label; skipping it." >&2
    record_failure "$slug" "all" "start"
    stop_device
    return 0
  fi
  if ! "$DRIVER" "$slug" "$(running_target)" prepare; then
    echo "  ❌ Couldn't sign in on the $label; skipping it." >&2
    record_failure "$slug" "all" "sign-in"
    stop_device
    return 0
  fi

  local i=1
  for shot in "${shots[@]}"; do
    if [[ -n "${ONLY_SHOTS:-}" && " $ONLY_SHOTS " != *" $shot "* ]]; then
      ((i++))
      continue
    fi
    prompt_and_capture "$capture_fn" "$slug" "$frame_mode" "$dest" "$i" "$shot"
    if $INTERACTIVE && [[ "$shot" == "$BELL_SHOT" ]]; then
      echo "  🔔 Open the notification bell and clear the reminders, so the count is gone for the remaining shots."
    fi
    ((i++))
  done
  stop_device
}

# ─── local platform and account ───────────────────────────────────────────
# The clock is moved with sudo, so the password is asked for once, up front, and kept fresh for the run.
authorize_clock_change() {
  [[ "$(date +%F)" == "$CAPTURE_DATE" ]] && return 0
  local jump=$((($(date -j -f %F "$CAPTURE_DATE" +%s) - $(date +%s)) / 86400))
  if ((jump > MAXIMUM_CLOCK_JUMP_DAYS)); then
    echo "❌ The next capture date, $CAPTURE_DATE, is $jump days away; run again within $MAXIMUM_CLOCK_JUMP_DAYS days of it." >&2
    exit 1
  fi
  echo "The shots are set on $CAPTURE_DATE, so the run moves the Mac's clock there after building, and back after."
  sudo -v -p "Password to change the Mac's clock: " || exit 1
  while sudo -n true 2>/dev/null; do sleep 50; done &
  sudo_keepalive_pid=$!
}

move_clock_to_capture_date() {
  [[ "$(date +%F)" == "$CAPTURE_DATE" ]] && return 0
  echo "Moving the Mac's clock to $CAPTURE_DATE ..."
  local network_time_before
  network_time_before=$(sudo -n systemsetup -getusingnetworktime 2> >(grep -v '### Error:-99' >&2) | awk '{ print tolower($NF) }')
  start_clock_restorer "$network_time_before"
  sudo -n systemsetup -setusingnetworktime off >/dev/null 2> >(grep -v '### Error:-99' >&2)
  sudo -n date "$(date -j -f '%F %T' "$CAPTURE_DATE $(date +%T)" +%m%d%H%M%Y.%S)" >/dev/null
}

# sudo's cached password expires the moment the clock jumps forward, so the clock is set back by a root process
# started before the move. It waits for the run to end (or 6 hours, should the run be killed outright).
start_clock_restorer() {
  local network_time_before="$1"
  clock_restore_signal="$WORKDIR/restore-clock"
  sudo -n bash -c "
    for _ in \$(seq 1 10800); do [[ -e '$clock_restore_signal' ]] && break; sleep 2; done
    systemsetup -setusingnetworktime '$network_time_before' >/dev/null 2>&1
    sntp -sS time.apple.com >/dev/null 2>&1" &
  clock_restorer_pid=$!
}

restore_clock() {
  if [[ -n "$clock_restorer_pid" ]]; then
    echo "Setting the Mac's clock back ..."
    touch "$clock_restore_signal"
    wait "$clock_restorer_pid"
    clock_restorer_pid=""
    if [[ "$(date +%F)" == "$CAPTURE_DATE" ]]; then
      echo "❌ The clock is still on $CAPTURE_DATE; turn on System Settings > General > Date & Time > Set time and date automatically." >&2
    fi
  fi
  [[ -n "$sudo_keepalive_pid" ]] && kill "$sudo_keepalive_pid" 2>/dev/null
  sudo_keepalive_pid=""
}

wait_for_capture_date() {
  move_clock_to_capture_date
  if [[ "$(date +%F)" != "$CAPTURE_DATE" ]]; then
    echo "❌ The Mac's clock reads $(date +%F), not $CAPTURE_DATE." >&2
    exit 1
  fi
  if ! wait_for_platform_clock; then
    echo "Restarting Docker Desktop so the local platform picks up the Mac's date ..."
    docker desktop restart >/dev/null &&
      docker start "${PLATFORM_CONTAINERS[@]}" >/dev/null
    if ! wait_for_platform_clock || ! wait_for_platform; then
      echo "❌ The local platform's clock doesn't follow the Mac's; restart Docker by hand, then run again." >&2
      exit 1
    fi
  fi
}

# Docker Desktop's VM follows the Mac's clock on its own a little after it changes.
wait_for_platform_clock() {
  local drift
  for _ in $(seq 1 24); do
    drift=$(($(docker exec platform-api-1 date +%s 2>/dev/null || echo 0) - $(date +%s)))
    ((drift <= 300 && drift >= -300)) && return 0
    sleep 5
  done
  return 1
}

wait_for_platform() {
  for _ in $(seq 1 60); do
    curl -sf "$LOCAL_API/status/" >/dev/null && return 0
    sleep 2
  done
  return 1
}

start_platform() {
  local platform_repo="$REPO/../platform"
  if [ -d "$platform_repo/.git" ]; then
    echo "Building and starting the local platform checkout ..."
    make -C "$platform_repo" build-docker || exit 1
    (cd "$platform_repo" && docker compose up -d) || exit 1
  else
    make -C "$REPO" start-platform || exit 1
  fi
  if ! wait_for_platform; then
    echo "❌ The local platform didn't come up." >&2
    exit 1
  fi
}

prepare_local_account() {
  wait_for_capture_date
  echo "Registering a fresh account with the example schedule ..."
  "$FIXTURES" bootstrap || exit 1
}

# ─── go ──────────────────────────────────────────────────────────────────
authorize_clock_change
"$WEB_PYTHON" "$WEB_SCRIPT" --build-only || exit 1
build_helium
start_platform
prepare_local_account
echo "iOS shots    → $IOS_DEST"
echo "Pixel phone  → $ANDROID_PHONE_DEST"
echo "Pixel tablet → $ANDROID_TABLET_DEST"
echo "Workdir      → $WORKDIR (cleaned on exit)"

run_device "iPhone 17 Pro"    "iphone"       capture_ios     "frameit"      "$IOS_DEST"            "${PHONE_SHOTS[@]}"
run_device "iPhone Duo"       "duo"          capture_ios     "frameit"      "$IOS_DEST"            "${PHONE_SHOTS[@]}"
run_device "iPad Pro 13\" M5" "ipad"         capture_ios     "frameit"      "$IOS_DEST"            "${TABLET_SHOTS[@]}"
run_device "Pixel 5"          "pixel-phone"  capture_android "frameit"      "$ANDROID_PHONE_DEST"  "${PHONE_SHOTS[@]}"
run_device "Pixel Tablet"     "pixel-tablet" capture_android "pixel-tablet" "$ANDROID_TABLET_DEST" "${TABLET_SHOTS[@]}"

echo ""
echo "════════════════════════════════════════════════════════════"
echo "Capture done. Copying device mockups and press shots ..."
echo "════════════════════════════════════════════════════════════"
"$(dirname "${BASH_SOURCE[0]}")/scale-for-appstore.sh"

if [[ -z "${SKIP_WEB:-}" ]] && ! "$WEB_PYTHON" "$WEB_SCRIPT" --prebuilt "$@"; then
  record_failure "web" "all" "capture"
fi
report_failures || exit 1
