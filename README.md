# AMS Quick Mark

A small Mac helper for marking screenshots: press ⌃ ⌥ Q, drag a rectangle over any part of the screen, and the area opens in place with three tools (Arrow, Box, Text), four colours, Undo, Cancel and Done. Done copies the marked picture to the clipboard and saves a PNG in `~/Pictures/Quick Mark/`. Mac only, menu bar app.

**Build and install:** `Tools/install.sh` builds Release, copies it to `~/Applications` and starts it. It needs the Screen Recording permission (System Settings › Privacy & Security › Screen & System Audio Recording). Rule tests: `swift test --package-path Core`. Check without key presses: `"AMS Quick Mark" --demo <folder>` runs capture, editor, three marks and Done once and writes `demo.log` and the pictures there.

**Specification:** `Docs/SPEC.md`. App icon: `python3 Tools/make-icon.py`.

Version 0.1, 5 December 2026.
