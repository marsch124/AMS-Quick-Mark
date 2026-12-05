# AMS Quick Mark — specification

Version 0.2 (build 2), 5 December 2026. Native Mac app (macOS 15 or newer), menu bar only (no Dock icon). Bundle id `com.schabbauer.AMSQuickMark`, team D24ENP83QQ. Written from the code. The owner's interview answers (5 Dec 2026) are the source for 0.2.

## 1. Purpose

Mark a part of the screen (or a picture you have) with a few clean tools, and have the picture on the clipboard at once: key, drag, mark, Return. PNG only.

## 2. Capture

Five actions, each with a key that works in every app (Carbon hot keys, signature "AMSQ", ids 1–5 in the order of `CaptureAction.allCases`; no permission needed). All five can be changed in Settings › Keys (section 7).

| Action | Default key | What it does |
|---|---|---|
| Capture area | ⌃ ⌥ Q | dimmed screen, drag a rectangle |
| Capture window | ⌃ ⌥ W | dimmed screen, click a window: it is taken whole |
| Capture full screen | ⌃ ⌥ F | the screen the pointer is on, at once |
| Text capture | ⌃ ⌥ T | drag an area; the words in it are read (section 6) |
| Repeat last area | ⌃ ⌥ R | the last area or window frame again, at once |

- Menu bar icon (symbol "viewfinder") menu, in this order: the five actions (with their keys shown), a line, Open picture…, Recent pictures ▸, a line, Settings…, Quit AMS Quick Mark. The actions start 0.25 s after the click so the menu is not in the picture. The menu is built again every time it opens (so changed keys show).
- Permission: the Mac's Screen Recording permission (`CGPreflightScreenCaptureAccess`). If missing, the app asks the Mac once and shows a plain window ("Quick Mark cannot see the screen yet", buttons "Open System Settings" and "Cancel"). The same message shows if a picture cannot be taken.
- Overlay: one borderless window per screen at the screen-saver level, black at 35 %. Esc cancels. A hint stands in the middle ("Drag over the area to mark." / "Click a window to take it whole." / "Drag over the text to read." plus "Esc cancels.").
- Area: crosshair cursor; the chosen area is clear, edged in white. A drag under 5 × 5 points cancels. The drag stays on the screen where it started.
- Window: pointer cursor; the window under the pointer is clear and edged in light green (3 points). The list comes from `CGWindowListCopyWindowInfo` (on screen, layer 0, at least 40 × 30 points, front to back, this app's own windows left out). A click takes it with `SCContentFilter(desktopIndependentWindow:)`, size = frame × the screen's scale, no cursor, no shadow. A click on no window cancels.
- Full screen / area picture: ScreenCaptureKit display filter, `sourceRect` = the area, size = area × scale, no cursor. Retina gives 2 pixels per point; the picture is never scaled afterwards. The dimming leaves the screen 0.15 s before an area is taken.
- Aids while dragging (Settings › General, each a switch): size in pixels (on from the start; the label shows pixels = points × scale), crosshair lines (off), magnifier (off; a round loupe 96 points wide next to the pointer showing 24 × 24 points four times bigger with a small cross; needs a still picture of each screen, taken just before the overlay shows).
- The last area (area, window or full screen, not text) is stored (`lastArea`) for Repeat last area. With nothing stored it beeps.
- Open picture…: an open panel (images only; entitlement `files.user-selected.read-only`) or a picture dropped on the menu bar icon (a see-through view over the button that registers for file URLs; clicks still reach the button). The picture opens centred on the main screen at pixels ÷ scale points (Retina pictures at half the pixels), reduced to at most 90 % × 80 % of the visible screen; the file is never changed.
- A new capture while an editor is open: if that editor is finished (copied) or has no marks it closes and the new capture starts; otherwise the editor comes to the front.

## 3. Editor

- A borderless window exactly over the picture (same place, same size in points; may cover the menu bar for a full screen). Thin blue edge (not part of the picture). Level "floating".
- Toolbar: a separate rounded panel (790 points wide, not able to take the keys, so the editor keeps them), centred below the picture, above it when there is no room, inside it when there is no room either way. Three rows:
  1. Tools (icon, word, key): Select V, Arrow A, Rectangle R, Line L, Pen P, Text T, Counter N, Crop C; at the right Undo and Redo (purple; grey when there is nothing to step to).
  2. Options of the shown tool (below).
  3. What to do with the picture: Copy (full light-green button, Return), Send to iPhone, Save, "Drag picture" (light-green box), and at the right Close (Esc).
- The tool icons carry the tool's own colour (Arrow red, Rectangle orange, Line black, Pen green, Text blue, Counter pink, Crop indigo); the chosen tool has a tinted plate and an edge in its colour.
- After one mark the tool STAYS. Esc: drops a text being typed; else if Copy was pressed, closes; else leaves the tool (back to Select); else lets go of the selected mark; else closes the window.
- Colours: six (red, orange, yellow, green, blue, black). Each tool remembers its own colour (stored in the preferences, `colour.<tool>`): defaults Arrow red, Rectangle orange, Text blue, Line black, Pen green, Counter red. The chosen colour has a ring. With a mark selected the colour bar shows and changes THAT mark's colour.
- Thickness: three words, Thin 2 / Medium 4 / Thick 7 points (`Thickness`). Used by Arrow, Rectangle (outline), Line, Pen; for the Counter it sets the circle size (radius 10 / 13 / 18). With a mark selected it changes that mark.
- Options per tool (with a mark selected they change that mark; otherwise the next one):
  - Rectangle: See-through fill (the colour at 25 %), Rounded corners (radius = a quarter of the short side + 6, at most 18).
  - Line: Dashed (2.2 × / 1.8 × the width), end caps Plain / Dot / Bar (`Geometry.capShape`: dot radius 1.5 × width; bar 4 × width long, square to the line; on both ends).
  - Text: Background box (box in the colour, writing black on light colours and white on dark ones), Bold (on), Size follows picture (off), size S / M / L (14 / 18 / 28 points; with "follows picture" × the picture width ÷ 800, between 0.75 and 2.5; `TextSizing`).
  - Counter: style 1 2 3 / A B C, and a stepper "Next: n" (changes what the next circle carries, 1 to 999).
  - Crop: hint text and "Reset crop" when a crop exists.
- Arrow: drag tail to tip; shorter than 4 points in both directions draws nothing. Filled triangular head (`Geometry.arrowHead`); the shaft stops at the middle of the head.
- Rectangle: drag between two corners, any direction (`Geometry.box`).
- Line: straight, drag between the ends.
- Pen: freehand; points closer than 1.5 points are skipped; drawn as smoothed curves through the middle of each pair of points, round ends. Fewer than 2 points draws nothing.
- Text: a click starts a text box at that point, in the chosen colour, size and bold/box options; it runs to the right edge. Enter = new line. ⌘Return, a click outside, a switch of tool or Copy finishes it. Esc drops it. Empty text is dropped. While typing ⌘Z undoes the typing.
- Counter: a click puts a filled circle with its number or letter (white or black writing for contrast). Numbers go on 1, 2, 3 …; letters A … Z, AA … (`CounterSequence`). ⌘Z takes the circle away and gives the number back (the sequence is part of every undo step).
- Crop: with the Crop tool, drag a frame (at least 16 × 16 points, kept inside the picture); then its eight handles or edges can be dragged (`CropRule`). In Select, the picture's own edges (and the crop frame's) can be dragged inward without choosing Crop (a 5 point zone, when no mark is under the pointer). The crop is not destructive: the part outside the frame is shown darker (55 %) and cut away only in the finished picture. "Reset crop" and ⌘Z bring it back.
- Select (Esc or V): click a mark to select it (the topmost mark under the click: lines and outlines by their stroke ± 5 points, filled shapes, text and counters by area). A dashed blue frame shows it. Drag moves it. Handles: Arrow and Line, a round handle on each end; Rectangle, eight square handles to resize and a green round handle above it to turn it (snaps to straight within 4 degrees); Text, a green handle above to turn and a round handle at the bottom right that scales the font; Counter, a round handle at the right that scales the circle; Pen, move only. Delete or Backspace removes the selected mark; the arrow keys nudge it 1 point (⇧ 10). Moving, resizing, turning, recolouring and deleting are each one undo step.
- Undo ⌘Z / Redo ⇧⌘Z (Edit menu keys, also the toolbar buttons): every change (add, move, resize, turn, delete, recolour, option change, crop, counter number) is one step, up to 200.
- Keys with no modifier: A R L P T N C V pick the tool (also when the focus is not in a text).

## 4. After the marks: Copy, Send, Save, Drag, Recent

- Copy (button, Return or ⌘C): flattens (section 5), puts the PNG on the clipboard (the old clipboard is replaced), shows a green pill "Copied" with a tick for 1.4 s and plays the soft sound "Tink" (Settings switch, on). The window STAYS OPEN until Esc. The button then reads "Copied". Pressing Copy again copies again. If the setting "Also save a PNG in Pictures, Quick Mark" is on, Copy also saves.
- Send to iPhone: writes the PNG to a temporary file and opens it with the Mac app AMS Hand Over (`NSWorkspace.open(_:withApplicationAt:)`, bundle id `com.schabbauer.AMSHandOverMac`). If that app is not installed: the window "AMS Hand Over is not on this Mac" with the plain words that it must be installed first. A pill says "Sent to AMS Hand Over" or "Could not send".
- Save: always writes a PNG into `~/Pictures/Quick Mark/` (made when needed; real home folder, not the sandbox container) and shows "Saved in Pictures, Quick Mark". File name `Quick Mark yyyy-MM-dd at HH.mm.ss.png` (local time).
- Drag picture: the light-green box in the toolbar is a drag source (`NSDraggingSource`, copy). It carries one pasteboard item with the PNG data and a file URL to a PNG in the temporary folder, so Mail, Notes, Slack and Finder all accept it. The drag image is a thumbnail of at most 160 points.
- Recent pictures: every Copy stores the finished PNG in the app's Application Support › Recent folder, one file per editing session (copying again replaces it); only the newest five stay. The menu bar menu lists them (date and a small thumbnail); a click opens the picture again as a new picture to mark (marks already baked in).
- Setting "Thin edge and soft shadow round the finished picture" (off from the start): the PNG gets a see-through margin of 18 points, a 0.5 point edge in black at 25 % and a soft shadow.

## 5. Flattening

- `MarkDrawing.flatten`: a bitmap of the crop's pixel size (the whole picture without a crop) in the picture's colour space (sRGB if that fails); the captured picture is drawn 1:1, then the marks in points with a scale of pixels per point. The crop in pixels is `CropRule.pixelRect` (points × pixel/point, rounded, kept inside).
- Rules in the Core package: `Flatten.pixelSize` (points × scale rounded, at least 1), `Flatten.fileName`, `Thickness`, `TextSizing`, `CounterSequence`, `CropRule`, `Geometry`.
- The picture's pixel size is never changed; a picture opened from a file keeps all its pixels even when it is shown smaller.

## 6. Text capture

- Key ⌃ ⌥ T or "Text capture" in the menu: the area overlay (hint "Drag over the text to read."). The area is taken like any area (not stored as the last area).
- The words are read on this Mac with Apple's Vision (`VNRecognizeTextRequest`, accurate, language correction on). Language (Settings › General › Text capture): Automatic, English, Swedish, German. `TextCaptureRule.recognitionLanguages` gives the list: Automatic, or a language this Mac's reader does not list, gives an empty list and `automaticallyDetectsLanguage` is used; otherwise the code (en-US, sv-SE, de-DE).
- The text goes on the clipboard at once (soft sound if on) and shows in a small panel below the area: a green tick line "Copied to the clipboard", the words (selectable), buttons Copy (full colour), Translate to English / Swedish, Close (Esc). Nothing found: an orange "No words found in that area", nothing copied.
- Translate uses Apple's Translation framework (`translationTask`, macOS 15): the language is worked out with `NLLanguageRecognizer`; the target is English, or Swedish when the text already is English (`TextCaptureRule.translationTarget`). The translation replaces the shown words and goes on the clipboard; the line says "Translated to English/Swedish". If the Mac cannot translate (language not downloaded and no download wanted), an orange note says where to look. Languages the user can read: English, Swedish, German, Automatic.

## 7. Settings window

600 × 600 points, four pages in a segmented control, "Done" (full light green) at the bottom right (also Return and Esc; settings take effect at once). The foot shows "AMS Quick Mark 0.2 (2)".

- **General:** When you copy — soft sound and tick (on), also save a PNG in Pictures, Quick Mark (OFF since 0.2), thin edge and soft shadow (off). While you drag an area — size in pixels (on), crosshair lines (off), magnifier (off). Text capture — language picker. Screen Recording status (green tick or orange triangle with a button "Open System Settings").
- **Keys:** the five actions, each with a record-a-key box (click it, press the new keys; Esc leaves it as it was). A combination without ⌃, ⌥ or ⌘ is refused ("Use ⌃, ⌥ or ⌘ together with the key."); a combination another action already uses is refused ("… already starts …"; `KeyRule.conflict`). "Back to the standard keys". Changes are registered at once (`.keysChanged`) and the menu shows them.
- **How it works:** seven parts (Capture an area, Window or whole screen, Mark it, Select move crop, Read text, Copy send drag out, Keys), each a title, one picture (day and night; click for a bigger one) and exactly three one-sentence lines numbered like the numbered circles on the picture; then "Signs in this app". Pictures are real screens drawn from invented content by the demo hook (section 10) and live in `App/Resources/Guide/<name>-day.png` / `-night.png`.
- **What's new:** every version, newest first, in groups (New: tools, New: capture, New: after you are done, Changed, Fixed for 0.2).

## 8. Signs in this app

Listed in the guide (`GuideData.signs`): a tool's colour (and the colour its marks start in); ring round a colour; dashed blue frame with handles (selected mark); square handle (resize) and round handle (end point / size); green round handle (turn); white frame with darker picture outside (crop); numbered circle (Counter); green Copy button and "Copied" pill; purple Undo/Redo; light-green "Drag picture" box; thin blue edge round the picture; light-green frame while choosing a window; white crosshair lines and loupe; green tick (allowed / text copied); orange triangle or note (not allowed yet / to fix). The numbered circles in the guide are dark green (`Palette.badge`) and mean "line n".

## 9. Look

LIGHT GREEN is the app's colour (`Palette.app`, day 0.36/0.70/0.20, night 0.55/0.88/0.40): accent, main buttons (always full colour, also in a window that is not in front), headings. No teal. SF Symbols only inside the app (the app icon is hand-drawn: white arrow and rectangle on a flat light-green square, 1024 × 1024 RGB, no alpha, `Tools/make-icon.py`, background 127/199/82). Apple's standard text sizes, compact spacing.

## 10. Tests and checks

- `swift test --package-path Core`: one test per rule — arrow-head geometry, pixel size and file name, counter numbering and undo (and letters, start number), line cap geometry, crop rectangle (clamp, drag, pixels), text-capture language choice and translation target, key conflict (and unusable keys, text size). Seconds; GitHub runs it on every push (`.github/workflows/tests.yml`).
- Demo hooks (the app is sandboxed, so the folder must be one the app may write, for example under `~/Pictures`):
  - `"AMS Quick Mark" --demo <folder>`: takes a fixed area and a window with the real capture, opens the editor over a made-up picture, adds every kind of mark, checks counter undo/redo, crops, selects, presses Copy in code, and writes `demo.log`, `editor.png`, `toolbar.png`, `demo.png` (the flattened picture), the saved file, reads the made-up picture with the text reader (automatic and Swedish), shows the text panel (`text-panel.png`) and quits.
  - `"AMS Quick Mark" --guide <folder>`: draws the seven "How it works" pictures, day and night, from made-up content (nothing of the user's screen), plus `check-guide.png` (the How it works page as shown).
- Not pressed by hand in the build check: the global keys, the window-pick click, a real drag with the loupe, dropping a picture on the menu bar icon, dragging the picture into Mail/Slack, Send to iPhone (it would really send), and Translate (needs downloaded languages).

## 11. Not in 0.2

Double-click to edit a text again; turning a pen stroke or a counter; a Windows or iPhone version; GIF or video; uploading.
