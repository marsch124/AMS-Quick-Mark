#!/bin/bash
# Builds AMS Quick Mark from nothing, puts it in ~/Applications and starts it.
# Always signed with the same certificate, so the Mac keeps its "may see the screen" permission.
set -e
cd "$(dirname "$0")/.."
xcodegen generate >/dev/null
rm -rf build
xcodebuild -project AMSQuickMark.xcodeproj -scheme "AMS Quick Mark" -configuration Release -derivedDataPath build build 2>&1 | grep -E "error:|BUILD"
pkill -TERM -x "AMS Quick Mark" 2>/dev/null || true
for _ in 1 2 3 4 5 6; do pgrep -xq "AMS Quick Mark" || break; sleep 0.5; done
pkill -KILL -x "AMS Quick Mark" 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/AMS Quick Mark.app"
ditto "build/Build/Products/Release/AMS Quick Mark.app" "$HOME/Applications/AMS Quick Mark.app"
open -g "$HOME/Applications/AMS Quick Mark.app"
sleep 1
pgrep -lx "AMS Quick Mark" && echo "Running" || echo "warning: not running"
