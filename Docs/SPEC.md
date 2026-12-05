# AMS Quick Mark — specification

Version 0.1 (build 1), 5 December 2026. Native Mac app (macOS 15 or newer), menu bar only (no Dock icon). Bundle id `com.schabbauer.AMSQuickMark`, team D24ENP83QQ. Written from the code.

## 1. Purpose

The owner uses only two or three tools of a screenshot annotator: an arrow, a box and some text. Quick Mark does exactly that, fast: key, drag, mark, Return. The picture is on the clipboard at once.

## 2. Capture

- Start: the key ⌃ ⌥ Q (Carbon hot key, signature "AMSQ", id 1; works in every app, no permission) or "Capture" in the menu bar menu (0.2 s later, so the menu is not in the picture).
- Permission: the Mac's Screen Recording permission. Checked with `CGPreflightScreenCaptureAccess`. If missing, the app asks the Mac once (so it appears in the list) and shows a window in plain words: "Quick Mark cannot see the screen yet" with the path in System Settings and the buttons "Open System Settings" and "Cancel". The same message shows if the picture cannot be taken.
- Overlay: one borderless window per screen at the screen-saver level, dimmed black at 35 %. A hint "Drag over the area to mark. Esc cancels." stands in the middle. Crosshair cursor. While dragging the chosen area is clear, edged in white, with its size in points ("520 × 320") in a small black label.
- The drag stays on the screen where it started. A drag smaller than 5 × 5 points, or Esc, cancels.
- Picture: after 0.15 s (the dimming leaves the screen) ScreenCaptureKit (`SCScreenshotManager.captureImage` with a display filter, `sourceRect` = the area, size = area × the screen's scale, no cursor). Retina screens give 2 pixels per point; the picture is never scaled afterwards. (`CGWindowListCreateImage` is no longer available in the macOS SDK.)
- While an editor is open, the key brings that editor to the front instead of starting a second capture.

## 3. Editor

- A borderless window exactly over the marked area (same place, same size in points). Thin blue edge (not part of the picture). Level "floating".
- Toolbar: a separate small rounded panel (not able to take the keys, so the editor keeps them), centred below the area; above it when there is no room below; inside the area when there is no room either way; always inside the screen. Contents, left to right: Arrow (A), Box (B), Text (T), four colours, Undo, Cancel, Done.
- Tools, each with its own colour in the toolbar: Arrow red, Box orange, Text blue. The chosen tool has a tinted plate and an edge in its colour. Keys A, B, T switch the tool (also when the focus is not in a text).
- Colours: red (first), yellow, blue, black. The chosen colour has a ring. It is used for the next mark; a mark keeps its colour.
- One stroke width: 4 points.
- Arrow: drag from tail to tip. A drag shorter than 4 points in both directions draws nothing. Filled triangular head at the tip (`Geometry.arrowHead`); the shaft stops at the middle of the head.
- Box: drag between two corners, any direction (`Geometry.box`); outline only, slightly rounded corners (2 points).
- Text: a click starts a text box at that point, bold system font 18 points, in the chosen colour; it runs to the right edge of the area. Enter = new line. ⌘Return, or a click outside the box, or a switch of tool, or Done, finishes it. Esc drops the text being typed (and does not cancel the whole editor). Empty text is dropped. ⌘Z while typing undoes the typing.
- Undo (button or ⌘Z): takes the last mark away; while a text is being typed it drops the text. Grey when there is nothing to undo.
- Cancel (button or Esc): closes the editor, nothing copied or saved.
- Done (button, Return, or ⌘C): flattens, copies, saves, closes. Done is a full-colour green button, also when its window is not in front.

## 4. Flattening and saving

- `MarkDrawing.flatten`: a bitmap of the captured picture's own pixel size in the picture's colour space (sRGB if that fails); the picture is drawn 1:1, then the marks in points with a scale of pixels per point.
- Rules in the Core package (`Flatten`): stroke width 4, text size 18, pixel size = points × scale rounded (at least 1), file name "Quick Mark yyyy-MM-dd at HH.mm.ss.png" in local time.
- Clipboard: the PNG as one pasteboard item of type PNG (the old clipboard is replaced).
- File: when Settings › General › "Also save a PNG" is on (on from the start), the PNG goes into `~/Pictures/Quick Mark/` (the folder is made when needed). A failure to save is logged; the clipboard still has the picture.

## 5. Menu bar and windows

- Menu bar item (symbol "viewfinder"): Capture (⌃ ⌥ Q), a line, Settings…, Quit AMS Quick Mark. The menu ends with Settings…, then Quit with the app's name.
- An invisible main menu holds the Edit items (Undo, Cut, Copy, Paste, Select All) so ⌘Z, ⌘C and friends reach the editor and the text being typed. In the editor ⌘C is Done.
- Opening the app again (for example from Alfred) opens Settings.

## 6. Settings window

560 × 560 points, three pages in a segmented control, "Done" at the bottom right (also Return and Esc; settings take effect at once, so there is nothing to cancel). The foot shows "AMS Quick Mark 0.1 (1)".

- **General:** the capture key ⌃ ⌥ Q (fixed in 0.1); the switch "Also save a PNG in Pictures, Quick Mark"; the Screen Recording status (green tick "The Mac allows…" or orange triangle "The Mac does not allow it yet" with a button "Open System Settings").
- **How it works:** three parts (Mark an area, Draw on it, Done), each one picture (day and night; a placeholder shows until the real pictures are in `App/Resources/Guide/<name>-day.png` and `-night.png`) and three one-sentence lines; then "Signs in this app".
- **What's new:** every version, newest first.

## 7. Signs in this app

Red = Arrow; orange = Box; blue = Text; ring round a colour = the colour for the next mark; green = Done and "allowed"; purple Undo; thin blue edge round the picture = where the area ends; orange triangle = not allowed yet. The same list is in the guide (`GuideData.signs`).

## 8. Look

SF Symbols only inside the app (the app icon is hand-drawn: white arrow and box on flat blue, 1024 × 1024 RGB, no alpha, `Tools/make-icon.py`, wired into `App/Resources/Assets.xcassets/AppIcon.appiconset`). Apple's standard text sizes, compact spacing. No teal.

## 9. Tests and checks

- `swift test --package-path Core`: one test for the arrow-head geometry, one for pixel size and file name. Runs in seconds; GitHub runs it on every push (`.github/workflows/tests.yml`).
- Demo hook (no key presses needed): `"AMS Quick Mark" --demo <folder>` captures a fixed area, opens the editor, adds an arrow, a box and a text, presses "Done" in code and writes `demo.log`, `demo.png`, `editor.png`, `toolbar.png` and the saved file into the folder, then quits.

## 10. Not in 0.1

Changing the key; more tools; moving or editing a mark after it is drawn; a Windows or iPhone version.
