#!/bin/bash
# e2e-test.sh — end-to-end verification that FunctionRows flips the live
# keyboard mode when the frontmost application changes.
#
# Strategy: drive real app activations with `open -a` (Terminal = override
# app, Finder = normal app) and read the live HIDFKeyMode parameter with the
# fkeymode helper. The test mutates the keyboard mode and the app's
# UserDefaults; both are restored at the end.
#
# Usage: Scripts/e2e-test.sh [path/to/FunctionRows.app]

set -u
cd "$(dirname "$0")/.."

APP_PATH="${1:-build/Build/Products/Release/FunctionRows.app}"
BINARY="$APP_PATH/Contents/MacOS/FunctionRows"
HELPER="/tmp/fkeymode-helper"
DOMAIN="dev.zack.FunctionRows"
FAILED=0

say()  { printf '\033[1m%s\033[0m\n' "$*"; }
pass() { printf '  \033[32mPASS\033[0m %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m %s — got %s, want %s\n' "$*" "$2" "$3"; FAILED=1; }

# --- Build the read/write helper ------------------------------------------
if [ ! -x "$HELPER" ] || [ Scripts/fkeymode.m -nt "$HELPER" ]; then
    clang -o "$HELPER" Scripts/fkeymode.m -framework Foundation -framework IOKit \
        || { echo "helper build failed"; exit 1; }
fi

read_mode() { "$HELPER"; }
set_mode()  { "$HELPER" set "$1"; }

# Poll readback until it equals $1 or we time out (~4s).
wait_for_mode() {
    local want="$1" got=""
    for _ in $(seq 1 40); do
        got="$(read_mode)"
        [ "$got" = "$want" ] && { echo "$got"; return 0; }
        sleep 0.1
    done
    echo "$got"
    return 1
}

# --- Snapshot state to restore later ---------------------------------------
ORIG_MODE="$(read_mode)"
BACKUP="/tmp/fr-defaults-backup.plist"
rm -f "$BACKUP"
defaults export "$DOMAIN" "$BACKUP" 2>/dev/null || true

APP_PID=""

cleanup() {
    [ -n "$APP_PID" ] && kill "$APP_PID" 2>/dev/null
    pkill -x FunctionRows 2>/dev/null
    # Restore the app's user defaults exactly as they were
    defaults delete "$DOMAIN" 2>/dev/null
    if [ -s "$BACKUP" ]; then
        defaults import "$DOMAIN" "$BACKUP" 2>/dev/null
        rm -f "$BACKUP"
    fi
    # Restore live keyboard mode
    set_mode "$ORIG_MODE"
    # Bring the terminal back forward
    open -a Terminal 2>/dev/null
}
trap cleanup EXIT

# --- Preconditions ----------------------------------------------------------
[ -x "$BINARY" ] || { echo "App binary not found at $BINARY — build first"; exit 1; }
pkill -x FunctionRows 2>/dev/null; sleep 0.3

say "== Configuring test rules: default=media(0), override=Terminal"
defaults write "$DOMAIN" FRDefaultMode -int 0
defaults write "$DOMAIN" FRIsEnabled -bool true
defaults write "$DOMAIN" FRRestoreOnQuit -bool true
defaults write "$DOMAIN" FROverrides -dict com.apple.Terminal Terminal
set_mode 0

say "== Launching FunctionRows"
"$BINARY" & APP_PID=$!
sleep 1.5
if ! kill -0 "$APP_PID" 2>/dev/null; then
    echo "App failed to launch"; exit 1
fi

say "== Test 1: activating Terminal (override) → expect function keys (1)"
open -a Terminal
got="$(wait_for_mode 1)"
[ "$got" = "1" ] && pass "override app flips to function keys" || fail "override app" "$got" "1"

say "== Test 2: activating Finder (no rule) → expect media keys (0)"
open -a Finder
got="$(wait_for_mode 0)"
[ "$got" = "0" ] && pass "normal app returns to media keys" || fail "normal app" "$got" "0"

say "== Test 3: re-activating Terminal → expect function keys (1)"
open -a Terminal
got="$(wait_for_mode 1)"
[ "$got" = "1" ] && pass "switching back re-applies override" || fail "re-override" "$got" "1"

say "== Test 4: SIGTERM → expect restore of launch mode (0)"
kill "$APP_PID"
sleep 1
got="$(wait_for_mode 0)"
[ "$got" = "0" ] && pass "restore-on-quit via SIGTERM" || fail "restore-on-quit" "$got" "0"
APP_PID=""
wait 2>/dev/null

say "== Test 5: inverted default (function=1) — Terminal override should now yield media keys"
defaults write "$DOMAIN" FRDefaultMode -int 1
set_mode 1
"$BINARY" & APP_PID=$!
sleep 1.5
open -a Terminal
got="$(wait_for_mode 0)"
[ "$got" = "0" ] && pass "override inverts with default" || fail "inverted override" "$got" "0"

say "== Test 6: Finder with inverted default → expect function keys (1)"
open -a Finder
got="$(wait_for_mode 1)"
[ "$got" = "1" ] && pass "default mode follows inverted setting" || fail "inverted default" "$got" "1"

say "== Test 7: paused (FRIsEnabled=false) — restart, expect no switching"
kill "$APP_PID" 2>/dev/null; sleep 0.7; APP_PID=""
defaults write "$DOMAIN" FRIsEnabled -bool false
set_mode 1
"$BINARY" & APP_PID=$!
sleep 1.5
open -a Terminal
sleep 1
got="$(read_mode)"
[ "$got" = "1" ] && pass "no switching while paused" || fail "paused mode" "$got" "1"
kill "$APP_PID" 2>/dev/null; APP_PID=""
wait 2>/dev/null

echo
if [ "$FAILED" = 0 ]; then
    printf '\033[32m\033[1mAll end-to-end tests passed.\033[0m\n'
else
    printf '\033[31m\033[1mSome tests FAILED.\033[0m\n'
fi
exit "$FAILED"
