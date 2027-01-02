# Device checks

These are the checks the simulator can't do. Unless a check says it has passed, it has only run in the simulator or in tests. Work through a section, then report the results in a [GitHub issue](https://github.com/owaisazmal/OwlLuna/issues) with what it asks you to keep.

You need:

- Two iPads on one test Apple Account with iCloud Drive on (the sync checks delete notebooks for good), ideally one with Face ID and one with Touch ID.
- An Apple Pencil Pro for squeeze and hover. Double-tap also works with an Apple Pencil (2nd generation).
- iPadOS 18 or later, and iPadOS 26 for the calligraphy pen and the study guide. CI doesn't run on iPadOS 18, so try the main paths on iPadOS 18 too.
- A keyboard with a trackpad, a display with a USB-C to HDMI adapter or an Apple TV, a Mac with Xcode 27, and an iPhone that films at 240 fps.
- For the iPhone checks, an iPhone on iOS 18 or later, ideally an iPhone Duo.
- For the Mac checks, a Mac on macOS 26 or later with a trackpad and a camera, signed in to the same test Apple Account.

Names are spelt as the app spells them. In the editor, ⋯ is More, + is Add, the arrow out of a box is Export, and the title menu opens from the notebook's title. More keeps most things on cards of their own, written here as ⋯ › View › Fit Width. Keep a screen recording of every check, and film your hand with a phone where it matters. Write the build, the iPadOS version and the Pencil beside every result.

## Before you start

TestFlight is a Release build: no launch arguments, no profiling, and Console hides IDs and errors as `<private>`. Run from Xcode (Debug) for launch arguments and full logs in Xcode's console, after setting up signing ([README › Build from source](../README.md#build-from-source)). Product › Profile builds Release into Instruments. Use one build per section.

Evidence:

- Console: pick the iPad, Start, and search `subsystem:com.owais.OwlLuna category:<name>` with the category a check names. The app only logs errors, plus two sync notices. For iCloud itself, also stream `bird` and `cloudd`.
- Instruments: os_signpost shows Launch, Open to first ink, Save, Thumbnail, OCR page, Export and Cover render.
- sysdiagnose: hold both volume buttons and the top button for a second. Ten minutes later it is in Settings › Privacy & Security › Analytics & Improvements › Analytics Data, beside `OwlLuna-…` crash logs and `JetsamEvent-…` memory kills. For sync, install Apple's iCloud logging profile first (developer.apple.com/bug-reporting/profiles-and-logs).
- Xcode builds only: Window › Devices and Simulators › OwlLuna › ⋯ › Download Container. `AppData/Library/Application Support/` holds `sync-state.json`, `expired-trash.json`, `Library/`, `Arriving/` and `Deleting/`.

Fixtures, Debug only (Edit Scheme › Run › Arguments): `-seedLibrary N`, `-seedLongPDF` (300 pages), `-seedReplay`, `-seedHandwriting`, `-seedStudy`. Seeds only fill an empty library, and without `-storageRoot <name> -resetStorage` that is the real one, which syncs: answer Not Now to the iCloud question, or use an iPad outside the sync sitting. Settings › Backup › Back Up Library… carries a seeded library to a TestFlight iPad.

Heavy stand-in, any build: write a full page on the default paper, about 150 strokes. ⋯ › Select Ink Across Pages, drag corner to corner, tap the ink and Duplicate, drag the copy over and tap Done. Repeat until there are about 600 strokes, then ⋯ › Duplicate Page to 30 pages or more (past the 24 the ink cache keeps).

The exact heavy fixture (100 pages of 500 strokes) only exists as a unit test. Run it on the iPad:

```bash
TEST_RUNNER_OWLLUNA_PERF=1 xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'platform=iOS,name=<your iPad name>' -only-testing:OwlLunaTests/PerformanceBaselineTests/testV2MemoryScrollingHeavyInk
```

It prints two `PERF v2 memory` lines. Swap in `testV2StrokeEndHeavyNotebook`, `testV2OpenHeavy` or `testV2PageOperationsHeavy` for the other heavy timings.

## iCloud sync

Passed on real iCloud in October 2026, on two iPads with one Apple Account: Sync 1, 4, 5 and 7, and the lock and folder in Sync 3. A pass now downloads only what changed (CHANGELOG, 1.0.0-build.3), so run Sync 1, 5, 7 and 8 again with Sync 14.

Setup: iPads A and B on the same build and test account, iCloud Drive on, 2 GB free in iCloud, automatic time, the logging profile, and Console on `category:sync`. First turn sync off in OwlLuna everywhere and delete OwlLuna's data in Settings › your name › iCloud. B starts without the app. Run the checks in order (about four hours) and write down the time at each step.

"Sync A": on A, tap Library, then Settings › iCloud › Sync Now, wait for "Last synced" with the time now, and screenshot that line. "Sync A, then B" leaves a minute between. The library's iCloud plate is tomato for trouble and cobalt for conflicted copies. At the first failure, take a sysdiagnose on both.

### Sync 1. First sync

Passed, October 2026.

1. On A, answer "Keep a copy of your notebooks in iCloud?" with Sync with iCloud.
2. Make "Sync 1" with a word on two pages and a photo, "Sync 2" to "Sync 4" with a word each, and four quick notes. Sync A.
3. On B, install the app, tap Sync with iCloud, wait two minutes and Sync B.

Expect: A shows "Syncing … of 8 notebooks", then "Uploading …", and "Not uploaded yet" under covers until they're up. B copies nothing before you answer, then has all eight, whole, with nothing "still downloading" after five minutes. A second pass says "Everything is up to date". No conflicted copy.

### Sync 2. A notebook open on the other iPad

1. On A, open "Sync 1" and go to the Home Screen. On B, write "from B" in it and Sync B. A minute later, go back to OwlLuna on A.
2. With "Sync 1" open on both, write "live A" on A and wait, then "live B" on B. Then write on A without stopping for a minute.
3. On A, Record Audio (a notebook being recorded isn't sent) and write "from A". On B, write "B again".
4. On A, stop recording and tap Keep Both. Tap Library on both, and Sync A, then B.

Expect: A shows "from B" in place within seconds. Live lines reach the other iPad within about half a minute, in place, with no banner or copy, and B catches up at least every half minute while A writes. In step 3 A says "This notebook was changed on another device too…", with no Keep Both until the recording stops. Keep Both keeps B's version as "Sync 1 (conflicted copy)", and B shows A's writing within half a minute. Blank pages on B are a known gap when both send within seconds; write down the time.

### Sync 3. Lock, favourite, folder, tag and sticker

The lock and folder passed in October 2026.

1. On A, Lock… "Sync 2", Favourite "Sync 3", put "Sync 3" in a New Folder "Trip" with a Spine Colour, tag "Sync 4" with "device-check", and add a sticker from a photo (+ › Sticker… › My Stickers › From Photo…). Sync A, then B.
2. On B, rename "Trip" to "Trip 2". Sync B, then A.

Expect: B has the lock (asking for Face ID or Touch ID), the favourite, the coloured folder, the tag and the sticker, and A gets the rename. A lock is never lost.

### Sync 4. Delete and restore

Passed, October 2026. On A, delete "Sync 4", and Sync A, then B. On B, restore it from Recently Deleted, and Sync B, then A. On A, delete it and sync, then Delete Permanently and sync again.

Expect: it waits in B's Recently Deleted, comes back on both with its tag, and at the end goes everywhere for good.

### Sync 5. Offline, and a notebook changed on both

Passed, October 2026.

1. On A, in Airplane Mode with Wi-Fi off, write "A offline" in "Sync 3", rename "Trip 2" to "Trip offline", make "Made offline", and Sync A.
2. On B, write "B online" in "Sync 3", change the folder's colour, Sync B, and wait five minutes.
3. Bring A online, wait two minutes, then Sync A, B and A again.

Expect: step 1 reports no failure ("iCloud can't be reached right now…" is fine), and nothing reaches B in step 2. Then both have "Sync 3" and its conflicted copy, one line each, "Trip offline" in B's colour, and "Made offline". No "Sync stopped".

### Sync 6. Many deletes at once

A pass that would remove more than three notebooks, or over half the library, removes none and asks.

1. On A, in Airplane Mode, delete the four quick notes and empty Recently Deleted. Go online and Sync A.
2. Tap the plate ("4 notebooks weren't deleted") › Keep, and Sync A.
3. Repeat step 1, then Delete on the card and confirm. Sync A, then B.

Expect: step 1 deletes nothing on B and says "4 deletions held back". Keep brings the notes back with their writing. After step 3 they are in B's Recently Deleted, and B never asks.

### Sync 7. A large upload

Passed, October 2026. On A, Import PDF… with 200 pages or more, record 20 minutes into it, write on a few pages and Sync A. Sync B every minute and turn A's Wi-Fi off for 30 seconds partway.

Expect: A shows "Not uploaded yet" until done, then "Everything is up to date", and carries on after the break. B only shows the notebook once all of it is there, recording included. Record both times; there is no target yet.

### Sync 8. Files iCloud hasn't brought down

1. Sync A, then B. Delete the app on B, reinstall it and tap Sync with iCloud. Open a notebook as soon as it appears, and Sync B until "Everything is up to date".
2. Optional, overnight: fill B until iPadOS warns about storage, leave it to evict files, free the space and Sync B.

Expect: every notebook comes back whole, with folders, tags, favourites, locks and stickers, and only appears once whole; no `.icloud` placeholder is ever copied. Nothing is deleted on A. After step 2 every notebook still opens whole.

### Sync 9. The last notebook, reopened at launch

On A, open "Sync 1" and shut A down from Settings (not the app switcher). On B, write "while A was off" in it and Sync B. Start A, wait a minute and open OwlLuna.

Expect: A opens in "Sync 1" with B's line within about four seconds of the splash, with no banner or copy. If it starts in the library, the window wasn't restored; try again.

### Sync 10. A clock that runs fast

On B, set the clock ten minutes ahead, Lock… "Made offline", and Sync B, then A. On A, Remove Lock…, and Sync A, then B. Set B's clock back.

Expect: "Made offline" ends unlocked on both.

### Sync 11. Recently Deleted kept for different lengths

1. Settings › Recently Deleted › Keep Deleted Notebooks For: 7 days on A, 90 days on B.
2. On A, delete "Sync 1 (conflicted copy)". Sync A, then B.
3. Set A's date eight days ahead, reopen OwlLuna, check Recently Deleted, and Sync A, then B. Set the date back and reopen.

Expect: it leaves A's Recently Deleted, stays in B's, and never comes back to A.

### Sync 12. A folder list that can't be read (optional, needs a Mac)

On a Mac with the test account, copy `~/Library/Mobile Documents/iCloud~com~owais~OwlLuna/Sync/folders.json` aside and replace its contents with `not json`. Two minutes later, Sync A. Then tap the plate › Replace, confirm, and Sync A, then B.

Expect: "Folders aren't syncing", with folders untouched and notebooks still syncing until you choose Replace. Then the plate clears and both keep all their folders.

### Sync 13. Another Apple Account (optional)

On B, sign in to a second test account, open OwlLuna and tap Turn Off Sync. Sign back in to the first and turn Sync with iCloud on, choosing Sync with This Account if asked.

Expect: "A different Apple Account is signed in" before anything is copied, then syncing as before with the library intact.

### Sync 14. What sync keeps on the iPad

1. Screenshot Settings › General › iPad Storage on both. Sync each twice, two minutes apart, and screenshot again.
2. On A, write on page 100 of Sync 7's notebook and Sync A. Time Sync B until it arrives, then check the page, the PDF and the recording.
3. In B's Console, write down the count in "files were the same but dated differently", if any.
4. On A, in Airplane Mode, write in "Sync 1" and time Sync A. Go online and Sync A, then B.
5. Optional: set A's date 13 months ahead, Sync A, set it back, reopen OwlLuna, and Sync A, then B.

Expect: step 1 logs "took … files off the device", about one per picture, PDF, recording and transcript, and storage drops by about the PDF and recording (write down which figure moved). Step 2 is far quicker than Sync 7, and nothing downloads twice. Either result in step 3 passes; a count means iCloud changes file dates. The offline pass takes 15 seconds at most. After step 5 the delete markers from Sync 4 and 6 are gone and none of those notebooks returns. No "couldn't evict" lines.

### Sync 15. Smart shelves and the tray's pens

1. On A, tag "Sync 3" with "device-check" and make a New Smart Shelf for it. On B, add a pen in a new colour. Sync A, B, then A.
2. Rename the shelf on B, and make a second shelf on A. Sync B, A, then B.
3. Pick B's pen on A, then remove it on B. Sync B, then A.
4. Delete the second shelf on A. Sync A, then B.

Expect: shelves, renames and deletes reach both, none doubles or comes back, and the pen sits in the same tray slot. After step 3 A holds the pen that took its place. The tray syncs as one list, so the later change wins.

To finish, compare the two libraries notebook by notebook.

## Tool tray

1. Tap New Pen at the end of the tray.
2. For each kind (Pen, Fineliner, Fountain Pen, Calligraphy Pen, Pencil, Highlighter, Crayon, Watercolour): write lightly and hard, tilt to shade, write at both ends of Width, and write over ink at low Opacity.
3. Hover the tip over the page, and write at 5×. Repeat step 2 on Chalkboard paper, and with Settings › Appearance › Dark.
4. With pen and highlighter on the page, rub with Eraser › Whole Strokes, then Part of a Stroke at a narrow and a wide width, undoing each rub.
5. Highlight over a PDF's print, a picture and your own writing, with the ruler too. Switch between a pen, the highlighter and the eraser. Turn on Eraser › Highlighter Only and rub across a highlight with writing under it, in both eraser kinds.
6. With a trackpad or mouse, click the pen in hand so Pen Options opens, close it, go to the Home Screen and come back. Do it again leaving the pointer resting on the pen. Then with an Apple Pencil, tap the pen in hand, close Pen Options with the Pencil held just over the pen, and leave and come back.
7. On Kraft, on Charcoal and over a PDF, write in white and in a light colour and highlight a line of it. Take the eraser, then rub across the highlight and the writing with a finger and with the Pencil, hand resting on the page, in both eraser kinds. Do the same in the Zoom Window, going from the lasso to the eraser and back.
8. With an Apple Pencil that hovers, open Customise Tools, add Study Tape and close the card with the tip held just over the tray. Do the same with Handwriting to Text, then tap it on and off. Tap Sticker and close the drawer. Lift the Pencil well away after each.
9. On a page with no highlight, draw one and tap Undo at once, ten times over. Do it again zoomed in.

Expect: each kind looks like its picture in the roll and marks even at the thinnest Width. Low opacity is fainter, never darker. Ink keeps up with the tip, doesn't change on lift, and is sharp at 5×. Swatches match the ink in light, dark and on Chalkboard. The calligraphy pen only appears on iPadOS 26. Whole Strokes takes exactly the strokes touched, Part of a Stroke cuts only under the width shown, one Undo restores one rub, and erasing never scrolls. Print under a highlight stays as dark as beside it, also while the stroke is drawn, and a highlight is always under the pens' ink. Nothing blinks or changes shade when the tool changes: light ink keeps its colour with the eraser in hand on every paper. A highlight goes under the eraser at the same moment as the writing, and nothing rubbed comes back at lift. Highlighter Only takes highlighter and leaves the writing. After coming back, every pen is in its own slot and no pen is left highlighted. Once the Pencil is away, no button in the tray is left grey, and a shortcut that is on has one clean blue frame. An undone highlight is gone at once.

## Moving the tool tray

1. Hold the tray for half a second with a finger, between two buttons and then on a pen, and slide it to each side, to the top and back to the bottom. Do it again with the Pencil, and with a mouse or trackpad.
2. At each place take up a pen, open its options, turn on Shapes and draw one. Write right beside the tray for a minute, with your hand resting on the page and then on the tray itself.
3. Hold a pen without moving and let go, then the eraser. Swipe quickly along the pens with eight of them in the tray.
4. With the tray at a side: turn the iPad, open a second notebook beside this one, open the zoom window, open a whiteboard, and go through Focus Mode, Select Ink, Find and Present.
5. With the tray at the top, on an iPad that shows apps in windows: slide it away from there, once with the app filling the screen, once in a smaller window and once in Focus Mode.
6. Move it from Customise Tools › Tray Position, with VoiceOver on too. Close the app and open it again.
7. With a keyboard and two notebooks side by side, catch ink in the first and then in the second, slide the tray to a side and press ⌘X.

Expect: it lifts with a tick and stays under the finger, the nearest place is mustard, and a slide never takes a pen or presses a button. A hand resting on the tray while you write does nothing. At 100% no page lies under a tray at a side or at the top, and nothing drifts sideways. The page you were reading stays where it was. Holding a pen without moving opens its options, holding the eraser takes it, and a swipe scrolls the pens. The window never moves in place of the tray. ⌘X cuts the ink caught last, in the second notebook.

## Zoom and its lock

1. Pinch in and out and watch the figure after the title. Tap it and pick 100%, then 25%, 90% and 500%.
2. Write a line at 100%, pinch, write another, pick 100% again and write a third.
3. Close the lock. Pinch, scroll with two fingers, turn the iPad, turn pages one at a time, open and close a whiteboard, present and come back. Pick another value while it is locked.
4. Leave the notebook locked, close the app, and open the notebook again. Then unlock it and pinch. Do the same with a notebook that is only a whiteboard.
5. On an iPhone held upright and in a narrow window, do the same from ⋯ › View. Then set a larger text size, open a notebook with a long title and look at the bar. Do it again in one of the accessibility sizes.
6. On an iPad that shows apps in windows, make the window narrower bit by bit. Do it again with a whiteboard open after some pages, and once more while recording.
7. On the oldest iPad and iPhone you have, scroll fast at 25% through a long notebook full of ink.

Expect: the figure follows the fingers and never makes the bar jump. The first and third lines are the same size to the eye and in an export. Locked, only a picked value or Fit Width and Fit Page change the zoom, and the notebook opens at it again. The values are dark on light by day and light on dark at night. The title and the zoom never touch a button, in any window or text size, and where the zoom has no room it is in ⋯ › View. No button gives way to a plain "…" that opens nothing. With larger text a title is never cut short for the zoom. At 25% the scroll keeps up with the finger.

## Undo wheel

1. Write three lines of small writing with an Apple Pencil Pro. Hold Undo with a finger and drag left without lifting, then right. Do it again with the Pencil.
2. Lift, turn the wheel itself back and forth, fast and slowly, then write on the page with the Pencil.
3. Squeeze for the ink dish and hold its Undo with the Pencil, hand resting on the page. Drag back and lift.
4. With Draw With › Pencil and Finger, bring the wheel out, go back some steps and tap the page with a finger.
5. Do step 1 on a page of about 600 strokes, and on an iPhone.
6. On an iPad with windows on, hold Undo in Select Ink and drag.

Expect: the writing goes and comes back with the wheel, a step for each rib, and never flickers or lags far behind. The Pencil Pro, or the iPhone, ticks for each rib. A resting hand doesn't close the wheel. Where only the Pencil draws, the first stroke in step 2 is kept and puts the wheel away. The tap in step 4 puts it away and leaves no dot, and Redo still works. In step 6 iPadOS may move the window instead, and the wheel stays out.

## Even Colour

Use a notebook with a ruled page, an imported PDF page and a Chalkboard page. Do the whole check in Light, then steps 2 and 3 with Settings › Appearance › Dark.

1. Open the highlighter's options and turn on Even Colour. Close and reopen the card, then leave the notebook and come back. Open a pen's options.
2. On each page, with an Apple Pencil and then a finger: highlight a line of print, cross it twice with the same highlighter, then with another colour and with a broader highlighter, and scribble back and forth over one spot. Then draw twenty short highlights as fast as you can, each across the last.
3. Rub across the highlights, and across writing that lies on one, with Eraser › Part of a Stroke, slowly and with pauses, then with Whole Strokes, undoing and redoing each rub. Do it with a finger and with the Pencil. Catch highlights with the lasso and move, recolour and delete them.
4. Zoom to 5× and scroll with highlights on screen. Open the zoom window and highlight in it.
5. Turn Even Colour off and on with highlights on screen.
6. With it on, look at the page in the page list and on the notebook's cover, and export it as PDF, Image, SVG and Time-lapse.

Expect: the switch is off at first, stays as it was left, and only the highlighter's card shows it. With it on, lines from one highlighter show no crossing, a later colour covers an earlier one, and print under a highlight stays as dark as beside it. On Chalkboard and in Dark the highlights have the colours they have with the switch off. While a stroke is drawn, a crossing with an older highlight is darker and evens out when the tip lifts, with no blink, and no stroke is lost however fast they follow. What an eraser takes goes as it passes, a highlight at the same moment as the writing on it, and stays gone when it lifts, and one Undo restores one rub. Turning the switch changes the page at once, without a flash and without the notebook counting as changed. The page list, the cover and every export match the page.

## Line Smoothness

The shapes and the timing were set on finger strokes made in the simulator. Nothing here has been tried with an Apple Pencil. Use a notebook with a ruled page and a whiteboard.

1. Settings › Apple Pencil › Line Smoothness. Slide the knob to each stop, tap a stop, and write on the slip with the Pencil. With Draw With › Apple Pencil Only drag a finger down the slip, then with Pencil and Finger write with it. Slide the knob with writing on the slip, then tap Clear.
2. At each stop write a line of your usual handwriting with the pen and with the fineliner, small and large: printed capitals (M, W, Z, V, E, N) and joined writing (e, l, o, a, n, u, 8). Then the fountain pen, the pencil and the highlighter.
3. At Sharper and at Roundest write as fast as you can for a minute with your palm on the glass, dotting i's and crossing t's. Then tap Undo ten times and Redo ten times.
4. With a stop other than Standard: rest half a second at the end of a line, circle a word and hold, scribble over a word with Scribble to Erase on, write along the ruler, write in the zoom window, write at 5×, and write on a whiteboard.
5. Film step 3 at 240 fps, on a 120 Hz iPad if you have one.

Expect: the knob settles on a stop and the readout names it. The writing on the slip changes with the knob, and under Apple Pencil Only a finger scrolls Settings across the slip. At Standard nothing changes at lift. At Sharper corners come out square and loops stay loops. At Rounder and Roundest corners are rounded, more at Roundest, and letters stay readable. A line changes once, just after the tip lifts, with no frame in which the stroke is missing, and the pencil and the highlighter never change. No stroke is lost however fast you write: count the strokes written against the page. One Undo takes one whole stroke and Redo brings back the reshaped one. In step 4 a held line straightens from what was drawn, the loop and the scribble work as at Standard, a ruled line stays straight, and the zoom window and the page show the same ink. Note which letters come out wrong at each stop, and whether the change at lift is too late or too early to look right.

Tunable (`LineSmoothing.shape`, `LineSmoothing.Reach`, `CanvasRest`): Sharper takes a turn of 50° or more for a corner and moves no point more than 3 pt. Rounder and Roundest start rounding 5 and 8 pt from a corner. The canvas is given the reshaped stroke 30 ms after it lands, or 200 ms after the touches lift.

## Lasso

The simulator has no Pencil, so only fingers have tried the lasso.

1. ⋯ › Draw With › Apple Pencil Only. Write three lines, take the lasso and draw round one with the Pencil, your hand resting on the page.
2. Pinch in and out, scroll with one finger away from the line, and tap ⋯ › View › Fit Width.
3. Drag the line with the Pencil, and while you hold it scroll and pinch with the other hand. Then hold it near the foot of the page until the next page comes up, and drop it there. Undo.
4. Drag the line with a finger, and while you hold it scroll with another finger. Tap away from it, take a pen, and scroll with one finger at once.
5. Repeat steps 1 to 3 with Pencil and Finger: draw the lasso with a finger and scroll with two.
6. Tap the caught line and Cut. Tap bare paper with the Pencil and Paste, on this page and on another notebook's. Copy a drawing in Notes and paste it here, then copy ink here and paste it in Notes.
7. Catch a line. Drag a corner tab, a side bar and the knob with the Pencil, your hand resting on the page, then with a finger. Zoom out and do the same to one short word.
8. Catch a few lines written with different pens, the highlighter and the pencil among them. Tap them and open Colour: tap a blot, then Custom Colour and slide both strips. Open Width: slide the knob to each end, then tap and hold − and +. Undo each change. Repeat on Chalkboard, in Dark Mode, and with a whole page of writing caught.

Expect: the line stays caught through every scroll and zoom, and the bar keeps its count. Held ink stays under the tip while the pages move and lands on the page it is dropped on, and one Undo puts it back. A finger on the caught line moves it, and anywhere else it scrolls. Scrolling works the moment a drag ends. The resting hand never draws a lasso, moves the line or scrolls, and no keyboard comes up. Pasted ink lands where the Pencil tapped, already caught. A drawing from Notes comes in as ink after iPadOS asks to allow the paste, and ink copied here is a drawing in Notes. A tab resizes the line in proportion and its strokes grow with it, a bar stretches it and its strokes stay as thick, and the knob turns it, settling on the quarter turns. The box stays turned with the ink, each drag is one Undo, the short word can still be moved from inside its box, and the resting hand works no handle. A blot colours every caught stroke at once, the highlighter stays see-through and the pencil as faint as it was. The ink follows the Custom Colour strips and the Width knob without blanking, and keeps up on a whole page. Pencil, crayon and watercolour may shimmer while the knob moves and are steady once it is let go. The box fits the new lines, the ink stays caught, and a tap or a whole slide is one Undo.

## Pasting a picture

The simulator's test puts its own picture on the clipboard, so iPadOS's question about another app's picture has only been seen on a device.

1. Take a screenshot, tap its thumbnail, and choose Done › Copy and Delete. In a notebook, hold a finger on bare paper and tap Paste Here.
2. Hold again and tap Paste as Page Before, then Paste as Page After. Undo each.
3. With Pencil and Finger, hold a finger on bare paper. Then rest the Pencil's tip on the page for a second, and hold a finger on a picture.

Expect: the card opens under the finger only while a picture or ink is copied. iPadOS asks to allow the paste, once for each picture copied. The picture lands where the finger was, picked up and ready to move. As a page it fills a page of its own shape before or after the page held, and one Undo takes it away. The held finger leaves no dot. The Pencil opens no card, and a hold on a picture picks it up as before. On a Mac the pointer opens none either, and ⌘V pastes.

## Palm rejection and latency

Palm rejection:

1. ⋯ › Draw With › Apple Pencil Only. Write a paragraph with your hand on the glass, low on the page and near the tray, lifting the palm mid-word.
2. Draw a line and rest the Pencil at its end with the palm down. Draw another without resting.
3. Repeat with Pencil and Finger, scrolling with two fingers while the palm is down. Then write left-handed with Settings › Input › Left-Handed on.
4. On iPadOS 27, write over handwriting with the palm down. Then hold one finger still on handwriting, and then a thumb.

Expect: the palm never draws, scrolls, presses the tray or counts as a rest, and only the rested line straightens. Count stray marks per page on a phone video. In step 4 the palm never opens the Select All and Insert Space menu, and one finger or a thumb held still does. A tester confirmed the palm part on an iPad Air (5th generation) with iPadOS 27 in build 6, November 2026.

Latency, on a 120 Hz iPad Pro (and a 60 Hz iPad if you can): film fast zigzags at 240 fps in Apple Notes, then in OwlLuna with the Pen on a blank page, a heavy stand-in page, at 5×, with Handwriting to Text on, while recording, and in the zoom window. Count frames from tip to ink, five times per clip.

Expect: within one frame (about 4 ms) of Notes on the same iPad, with no stutter on lift. In a 60-second Time Profiler trace on the heavy page, nothing at stroke end on the main thread comes near 4 ms (the simulator measured 0.12 ms).

## Pencil gestures

### Double-tap and squeeze

1. Set OwlLuna's Settings › Apple Pencil › Double-Tap and Squeeze to System Setting.
2. With iPadOS set to switch to the eraser, double-tap twice. Set it to the last tool, use pen A then pen B, and double-tap.
3. With squeeze set to the palette, squeeze over the page, near its edge, near the tray, and with the tip high up.
4. Try each OwlLuna choice for both: Switch to Eraser, Undo, Redo, Select Ink, Show or Hide Tools, Tool Palette at the Pencil, Zoom Window.
5. Try them in focus mode, while presenting, with a sheet open, and in a read-only notebook.

Expect: one action each time, never the system's picker or palette: the eraser and back, then pen A. The ink dish opens centred under the tip, on the pages and clear of the tray (mid-page if the tip is too high), and a tap outside closes it. Focus mode works; the other places do nothing.

### Finger taps

1. Write a few lines with the Pencil, tap the page with two fingers twice, then with three fingers twice.
2. Write a long line with the side of your hand on the page, lifting and landing it as you go. Tap with two fingers just as the Pencil lifts.
3. Set Settings › Finger Gestures › Double-Tap to Show or Hide Tools. Double-tap bare paper, a picture, a link and a checklist box. Set Draw With to Pencil and Finger and double-tap bare paper again.
4. Swipe left and right with three fingers.
5. On a late page of a long notebook, tap the status bar, then just over the title and just over Undo, with a finger and with the Pencil. Turn on Settings › Finger Gestures › Tap Status Bar to Scroll to Top and tap the status bar again.

Expect: each two-finger tap undoes one step and each three-finger tap redoes one, leaving no mark and no system Undo bar. The resting hand never undoes anything, and nor does the tap as the Pencil lifts. The double-tap shows and hides the tools on bare paper only; elsewhere a tap does what it always did, and with fingers drawing it only draws. Note what the three-finger swipes do. The taps at the top leave the pages where they are until the setting is on, and then go to the first page.

### Scribble and loop

Only test strokes have been recognised so far. Scribble to Erase is off by default. Before turning it on, draw repeated narrow, tilted oval loops over earlier ink, lifting and starting again several times: all the ink should stay. Check that the regular eraser still removes ink and Undo restores it. Then turn on Settings › Apple Pencil › Scribble to Erase and Circle and Hold to Select for the checks below.

1. Scribble back and forth about six times over a word. Do it on 20 words, undoing each.
2. Loop round two words, hold half a second, lift and drag. Do it 20 times. Then loop once more and tap Undo in the bar.
3. Holding each time, box a formula and draw a triangle round a word, 20 of each. Loop a word as roundly as you can and tap Keep Circle, then Undo twice.
4. Write "mmm", "www", loops and cross-hatching, and loop a word without holding. Scribble with the highlighter, crayon and watercolour.

Expect: a scribble erases only what it covers, and Undo brings it back. A held loop selects, the bar counts the strokes, and the loop leaves no ink. Undo gives the loop back as drawn and leaves Select Ink. A held box or triangle round ink straightens instead of selecting. Keep Circle leaves a circle; Undo gives back the loop, a second Undo removes it. Step 4 never erases or selects. Count hits per 20, and whether misses were too strict or too loose.

Tunable (`ScribbleRecognizer`, `LoopRecognizer`, `PencilGestures.keepsFigure`): a scribble needs 5 turns, a length of 4 times its diagonal, and half a stroke under it. A loop's ends meet within 30% of its size or 20 pt, then rest 0.45 s. One that straightens into three or four sides is kept as a shape.

### Draw and hold

With Settings › Apple Pencil › Straighten Shapes on:

1. Draw a line and rest half a second before lifting. Draw one without resting.
2. Resting each time: a circle, ellipse, rectangle, triangle, pentagon, three-piece zigzag, a line with a hook at its end, a line with a barb either side of its tip, and a rectangle round some writing. Undo twice after each.
3. Rest on a shape under 24 pt, and on one in the zoom window. Write a page with your usual pauses.
4. Turn on Shapes (tray › Customise Tools › Shortcuts in the Tray). Drag out each shape fast and slow, with each pen at its usual and thinnest width, then with a finger under Draw With › Apple Pencil Only and Pencil and Finger. Tap Undo on the strip, then Shapes, and write.

Expect: only rested shapes straighten, into the kind drawn. Undo gives your stroke back, and a second Undo removes it. The hook and the barbs both make an arrow with a barb either side. Step 3 stays as drawn, and no L or tick becomes an arrow. Dragged shapes start under the point where the tip came down, even drawn slowly and small, and follow the tip, about as wide as the pen writes; a finger scrolls under Apple Pencil Only and draws under Pencil and Finger. One Undo removes a dragged shape. Count straightened holds per 20, and mistakes in handwriting.

Tunable (`ShapeSnap`, `TouchRests`, `ShapeRecognizer`): rest 0.45 s within 6 pt, taken within 2 s of lifting. Smallest shape 24 pt. A closed stroke that runs on past its start is cut there, if the rest stays within a quarter of its size. Three or four sides must fit at least as well as an ellipse. An arrow's hook is up to a third of the line, or barbs up to half, turned back 10° to 65°.

### Ticks in an Apple Pencil Pro

Needs an Apple Pencil Pro and an iPad that supports it, with Straighten Shapes and Circle and Hold to Select on. The ticks have never been felt: the simulator has no Pencil.

1. Draw a slanted line, a circle and a rectangle, and lift as soon as each ticks. Do each 20 times.
2. Draw a line nearly level, then one nearly upright, and rest.
3. Loop round two words and rest until it ticks, then lift.
4. Rest at the end of a wavy line, a shape under 24 pt and a stroke along the ruler. Rest with the eraser, and with Straighten Shapes off. Write a page with your usual pauses.
5. Lasso a straightened line and drag one end slowly all the way round.

Expect: one tick about half a second into the rest, felt before you lift, and every stroke that ticked straightens or selects. Level and upright lines give a second, lighter tick just after the first. Step 4 is silent, apart from a pause on a stroke that would straighten if lifted there. The dragged end ticks once each time it settles level, upright or at 45°. Count strokes that ticked and stayed as drawn, and the other way round. Note whether the two ticks can be told apart, and whether a quick flick away after the tick loses the hold.

Tunable (`ShapeSnap.holdDuration`, `PageStackController.pencilRested`): the tick comes at 0.45 s, the second 0.12 s after it.

## Zoom window

In a ruled notebook, ⋯ › View › Zoom Window.

1. Write in the strip until you reach the tinted band, then rest. Write ten lines at each size (Zoom In, Zoom Out).
2. Write a word across into the band without stopping. Rest at the end of a line and at the foot of a page.
3. Drag the outline's tab, and try Move Back Along the Line, Move Along the Line, Next Line and Bring the Zoom Area to This Page.
4. Repeat step 1 with Settings › Input › Left-Handed on.

Expect: the window moves 0.8 s after your last stroke in the band, never mid-word, keeping your last words in view, and goes on to the next line, then the next page. Left-Handed puts the buttons on the left; the band stays right. For each size, write down how many of ten moves felt late, early or right, with your hand and speed.

Tunable (`ZoomWindow`): rest 0.8 s, band the last 30% of the window, move 55% of its width, window 30, 42 or 60% of the page.

## Handwriting to Text

So far it has only read a test's block letters. Turn on tray › Customise Tools › Shortcuts in the Tray › Handwriting to Text, and tap the shortcut.

1. On a ruled page, write a sentence in print, one joined-up, and both small on Narrow Ruled, dotting i's and crossing t's after each word.
2. Carry a sentence onto the next line. Undo once after a word is set. Turn the shortcut off mid-line.
3. ⋯ › Select Ink Across Pages round some writing › Turn into Text. Fix a word, Copy, then Replace Handwriting.

Expect: a sentence becomes one text box in the pen's colour, onto the next line, with dots and crosses in the text. One Undo gives back the ink. Turning the shortcut off sets what was waiting. The first word isn't much slower than the rest. Count wrong words per 20 for print, joined-up and small.

Tunable (`InkTyping`): rest 1.0 s, reading from 0.4 s. Aim for about one second from lift to text. On Debug, compare `-inkTypingPause 0.8` and `1.4`.

## Typing in a text box

The simulator's keyboard and a pointer on a knob are stand-ins, so the strip over a real keyboard and the size knob have only been tried there.

1. Add a text box near the foot of a page and type four lines. On the strip over the keyboard hold +, turn on Bold, and pick a typeface, a list and a colour. Tap More.
2. Type a word with a Japanese or Chinese keyboard and tap Bold before choosing it.
3. Repeat step 1 with a keyboard attached, with the on-screen keyboard floating, and on iPadOS 18.
4. Tap Done, select the box and open Text Style. Slide the size knob with a finger, then with the Pencil. Hold +. Tap Undo.
5. With VoiceOver, swipe up and down on Size, on the card and on the strip.
6. With a keyboard attached, type in a box and choose More › Delete Page. Press ⌘Z, ⌘A and ⌘X, then Esc. Do the same with Rename… in the title's menu.

Expect: the line being typed stays above the strip. Every control leaves the caret where it was. A card takes the keyboard's place, and the keyboard comes back when it closes. The half-typed word stays marked and is bold once chosen. With a keyboard attached nothing of the system's covers the strip. The knob doesn't jump when picked up, the box grows as it slides, and one Undo takes back the whole slide or the whole hold. VoiceOver moves the size a point a swipe. Behind a card the box keeps its words, and after Esc typing goes on at the caret.

## PDF text

Import PDF… a one-column PDF, a two-column paper and a scanned PDF with no text. Turn on Settings › Apple Pencil › Snap Highlighter to PDF Text.

1. ⋯ › Select › Select PDF Text. Drag across words, tap a word, then Select All on This Page. Copy into Notes. Highlight in each Highlight Colour.
2. In the two-column paper, drag along a line into the margin.
3. Tap Done. Draw roughly along a line with the Highlighter, wavy and across two lines. Undo once, then erase a highlight.
4. Repeat on the scanned PDF.

Expect: the selection follows the Pencil letter by letter, stays in its column, and copies in reading order. A snapped stroke is straight, line height, no wider than the letters and on the right line, and nothing snaps with the setting off. The first Undo gives your stroke back. The scanned PDF works within a second of a page showing, though a selection may stop a letter off.

## Camera scan

Use three printed sheets (small print, a table, a creased page), in good and dim light.

1. In a notebook, + › Scan Documents… and scan the three. Undo, then redo.
2. In the library, New › Scan Documents… with two sheets.
3. A minute later, search the library for a printed word, open it, and ⌘F for it.
4. Import PDF… a scanned book of about 100 pages and write in it at once. Later, search for a word near its end.

Expect: the prompt reads "OwlLuna uses the camera to scan paper into your notebooks." Pages go in after the current one, upright, cropped and sharp (up to 2,400 px), and one Undo removes them all. The library scan becomes its own notebook. Search and Find reach printed words. The book stays smooth to write in while its pages are read (each is an "OCR page" signpost).

## PDFs from Files and other apps

Use a readable PDF, a locked one and a broken one (a text file renamed `.pdf`), in On My iPad, iCloud Drive and a third-party provider if one is installed.

1. In Files, share the readable PDF, then choose OwlLuna, and choose New Notebook on the card. Repeat from Safari's share sheet on a PDF it is showing and choose a notebook, then from Mail and choose Another Notebook… and one found by search.
2. Share two PDFs at once into a notebook. Share one with a notebook open in the editor and choose that notebook, then with another open and choose a different one. Share one more and tap away from the card. Try the card in a narrow Split View window and on a folded iPhone Duo.
3. In Split View with Files, drag a PDF onto the shelf of a folder, then two at once onto All notebooks, then one into Recently deleted. Do the same from the Files sidebar's Recents.
4. Drag a PDF from Files onto OwlLuna's icon in the Dock, with the app closed, then with it open on a notebook.
5. Share the locked PDF, type a wrong password, then the right one. Share the broken one.
6. After each, look at the file in Files and at Xcode's Download Container: `Documents/Inbox` and `tmp/com.owais.OwlLuna-Inbox` must be empty.
7. Import a textbook that has a table of contents. Tap the page ribbon, then Contents. Fold and unfold chapters, tap one, and open Contents again from a page deep in a chapter. Try it on an iPhone too.

Expect: OwlLuna is offered where PDFs are shared. A shared PDF, or one dropped on the icon, brings a card under the bar naming the file: New Notebook first and checked, then the four notebooks opened last with their covers and page counts, and Another Notebook… when there are more. New Notebook makes a notebook named after the file, in the folder on show. A notebook chosen gets the pages after its last page, in the order the PDFs came, and the slip's Open goes to the first new page; the notebook on show in the editor goes straight there. Tapping away imports nothing. With no notebooks there is no card. A drop on a shelf takes it everywhere but Recently deleted, saying where it is going, and makes notebooks as before. Every way in has the same progress and notices as Import PDF. Dropped on the icon with the app closed, the splash goes at once and the card shows. The original is never changed or moved, and nothing stays in either inbox. Contents is a tab only for a PDF that came with some. It opens with the chapter you are in unfolded and marked, a tap goes to that page, and on an iPhone the tabs sit under the bar.

Sharing from Files to OwlLuna on the iPad Pro 11-inch simulator (iOS 27.0) made the notebook, emptied the inbox and left the file in Files. The card has only had a stand-in share (`-sharePDF`) on the simulator. The drops haven't been tried outside unit tests.

For [issue 26](https://github.com/owaisazmal/OwlLuna/issues/26), also try an iCloud PDF whose download was removed, the same offline, and a retry once it can be reached.

## SVG export

Use a notebook with a ruled page of handwriting in every ink, some of it highlighted, an imported PDF page, a page with a photo, a sticker, a text box and study tape, and a whiteboard.

1. Export › This Page › SVG… with Paper On, then No Paper. Export › Whole Notebook › SVG… for a run of pages. In the library, hold the notebook and choose Export as SVG.
2. Share the files to Files and AirDrop them to a Mac. Open one in Safari and in Quick Look, then in a drawing app such as Inkscape, Affinity or Figma.
3. In the drawing app, select one written line, recolour it and move it. Move a picture and a text box. Hide the paper.
4. Export a long notebook of dense handwriting, some of it in fountain pen.

Expect: one file a page, named and numbered like the PNGs, that looks like the page. Each stroke is one object, in the order written, with pencil, highlighter, crayon and watercolour as flat shapes. The highlighter darkens what is under it where the app blends, and is see-through where it doesn't. No Paper leaves the background clear but keeps an imported PDF page and a photo page. The long export keeps moving and can be cancelled.

The files have only been opened in Chrome and Quick Look on a Mac, never in a drawing app or on a device.

## Backup and restore

1. Make a notebook with ink and a picture, then Settings › Backup › Back Up Library…. Save to Files, first in On My iPad, then in iCloud Drive. Repeat with a third-party storage provider if one is installed.
2. Close Settings, reopen it and choose Restore from a Backup…. Each saved backup must be selectable. Restore each one: the existing notebook stays as it is, without an extra copy.
3. In Files, duplicate a backup and change the copy's extension to `.data`. Restore it too: it must be selectable and recognised by its contents. Try an older `.scribebackup` if one is available.
4. Change the notebook's ink and restore the original backup. The earlier notebook comes back as a copy beside the edited one, with its picture and ink intact.
5. Choose a PDF or text file for restore. It reports that the file isn't an OwlLuna backup and leaves the library unchanged.

Expect: backups are never greyed out solely because Files reports a generic type. With several notebooks, a row of ticks counts them during a backup and a restore. Repeat after updating an existing installation, and with an iCloud backup that Files has removed from local storage. Keep screenshots of the picker and each restore result, with the storage provider and file extension.

## Notebook files

1. Make a notebook with ink, a picture, a recording and a flashcard. Hold it in the library and choose Export as OwlLuna Notebook, then Share. Send it to the second iPad by AirDrop, and save it to Files as well.
2. On the second iPad accept the AirDrop. OwlLuna opens and a slip reads Added “Title” with Open. Open it: the ink, the picture and the flashcard are there and the recording plays.
3. On the first iPad, open the saved file in Files and choose Share › OwlLuna. The slip reads "1 notebook was already here."
4. Select three notebooks and choose Export › As OwlLuna Notebooks. On the second iPad, with a shelf on show, choose New › Import Notebooks… and pick the file. All three stand on that shelf.
5. Change one of them on the second iPad and import the same file again. The file's version comes in beside it, titled "(imported)".
6. Delete a notebook, then import its file: it comes back out of Recently Deleted. With iCloud sync on, wait for both iPads to sync. It must stay on the shelf on both.
7. Choose a whole-library backup in New › Import Notebooks…. It is refused, with a line pointing to Settings › Backup.
8. Lock a notebook and export it as a notebook file. It asks to unlock first.
9. Open a notebook file on an iPhone, and on a Mac by double-clicking it in Finder.

Expect: nothing in the library is ever replaced, a file that arrives while a notebook is open leaves it open, and the copy AirDrop hands over is gone from the app's inbox afterwards. Keep a screenshot of each slip.

## Folders inside folders

1. In the sidebar, hold a folder until it lifts and drop it on the one next to it, quickly and then slowly. Drop it on the top edge of a row at the top level to take it out again, and undo that.
2. Open the folder. Drop a notebook on one of its cases, then one case on another.
3. Hold New and choose New Folder Inside. Then use New Folder in the sidebar and choose a place under Inside.
4. On an iPhone, do step 1 in the list of shelves, then go down through three cases and back up with the plate at the top left. On a folded Duo, open a folder and hold New.
5. On a Mac, do steps 1 and 2 with the pointer.

Expect: every drop lands. While a folder is held over a row, the row has a cobalt outline if the folder would go inside, or a dashed mustard line at the edge it would go beside. A case has the outline for what it would take. A new folder's case is in sight as soon as it is made, and Back returns through each folder to the list.

The drags and Back have run on the iPad Pro 11-inch and iPhone 17 simulators (iOS 27.2). The Duo's New and the Mac haven't been tried.

## Face ID

1. Touch and hold a notebook › Lock…, allowing Face ID.
2. Open it, go to the Home Screen and back, and check the app switcher.
3. Fail Face ID or Touch ID, then use the passcode. Cancel once.
4. Reach it by a link, Open Another Notebook Beside… and Open Another Notebook in a Tab….
5. Export as PDF, then Settings › Backup › Back Up Library….
6. Record Audio in it, pull down Notification Centre, then go to the Home Screen.
7. Remove Lock…, then lock it from its title menu while it is open, once with Face ID or Touch ID and once with the passcode.
8. Remove Lock…, open it in one window, lock it from the library of a second, and go back to the first.
9. Remove Lock…. With the iPad's passcode off, try Lock… again.

Expect: the prompt reads "OwlLuna uses Face ID to open the notebooks you have locked." Every way in asks once, and a refusal keeps you out. Coming back shows "“Title” is locked" with Unlock, and the app switcher never shows the pages. Export and backup ask first. The recording survives Notification Centre and is saved at the Home Screen. Locked from its own menu, it stays open until you leave it. Locked from the second window, it is behind its lock in the first. Without a passcode: "To lock notebooks, set a passcode on this iPad in Settings first."

## Translation

Remove a downloaded Translate language first, such as German. Select some English handwriting with ⋯ › Select Ink Across Pages › Turn into Text, then Translate › German, allowing the download, and Show Original. Offline, translate into a language not downloaded, then decline a download.

Expect: lines translated one by one, kept as lines, under "Translated into German on this iPad." Show Original brings the reading back. Offline or declined, it says it couldn't translate and keeps the original. "Translating…" never hangs.

## Calendar prompt

On a fresh install, with events today (one all day) and over ten on another day:

1. + › Today's Events, and Don't Allow.
2. Allow access in Settings › Privacy & Security › Calendars, then + › Today's Events again.
3. Turn on Settings › Daily Journal › Print Today's Events, and open the next day's page (⌘T in the library).
4. If you can, repeat steps 1 and 2 in Spanish, French or German.

Expect: the prompt reads "OwlLuna reads today's events to print them on a page when you ask it to…", translated where set. A refusal says "OwlLuna isn't allowed to read your calendar…" and leaves the toggle off. Allowed, today's events print as text, all-day first, at most ten lines then "+ N more", and the journal page starts with them.

## Transcription

On an iPad that transcribes English on the device (Settings › Recordings › Transcription Language lists only those), with a two-minute and a 60-minute recording of speech:

1. In Airplane Mode, Recordings › Transcript › Transcribe the short one, timed.
2. Tap three lines, then Replay with Ink. Search the library for a spoken word.
3. Transcribe the long one, timed.
4. In the sheet's Language menu, pick a language Settings leaves out, if offered.

Expect: it works offline and most words are right. Lines break at sentences, pauses or sixteen words. A tapped line plays within about a second of where it was said, and Replay with Ink marks the line being said. The hour is covered with rising times, not evenly spread ones. Search names the recording. Step 4 says "This iPad can't transcribe … on the device…". Keep both times.

## Recording in the background

Set a passcode and Auto-Lock at 2 minutes, use two notebooks (one locked), and play speech throughout.

1. Record until the iPad locks itself, then five minutes more. Record and lock with the top button. Record, then use another app for two minutes.
2. With Stage Manager, record in one window while another plays a recording and tries Record Audio. Close the recording window.
3. Unlock the locked notebook, record for three minutes, then lock the iPad.
4. Record and take a call or ask Siri. Record and close the cover. Record, lock, then take a call.
5. Record, then swipe OwlLuna away (or stop it from Xcode).

Expect: in step 1 the indicator shows, no notice appears, the iPad locks as usual, and recordings run their full length without gaps. In step 2 the other window can neither play nor record while the first carries on, and closing the first leaves "Recording stopped at … when its window was closed." Step 3 keeps the iPad awake, then "… when the notebook locked." Step 4 gives "… when another app needed the microphone" and "… when the iPad's cover was closed", keeps the audio up to the call, and shows no save error. Step 5 gives "… when OwlLuna quit" and plays to the cut. Every recording shares as `.m4a`, and none lists as 0:00.

## Voice notes

With speech playing, on a page of handwriting:

1. Choose + › Voice Note. Write a line while it records, and tap the label after about twenty seconds.
2. Tap it, tap it again, and once more. Let it play to its end.
3. Hold it: move it, resize and turn it, then Rename, Share Audio…, Duplicate and Delete. Undo twice.
4. Start a note and lock the iPad for a minute. Start another and swipe OwlLuna away, then open the notebook.
5. Start Record Audio, then try + › Voice Note and tap a note.
6. Play a note and ask Siri the time, then tap the note.
7. With iCloud sync on and a second device showing its library, record a note of a minute and close the notebook.

Expect: the label lands in the middle of the page already recording, its wave rising and falling with the voice and its time running, and the bar's record button shows the same time. A tap stops it and the wave of the whole note stays. A tap plays it, the next holds it and the next goes on, with the wave filling as it plays. The shared file is an `.m4a` with the note's name. In step 4 the first note runs its whole length; the second is on its page when the notebook opens, with a flat wave, and plays to the cut. In step 5 Voice Note is greyed out and a notice says a note can't play while a recording is being made. In step 6 the note shows as held where Siri stopped it, and the tap carries on. In step 7 the note plays on the second device as soon as the notebook shows it.

A voice note has only been recorded with a stand-in that writes silence (`-fakeMicrophone`), so the microphone, the wave's levels, a locked iPad, Siri and a second device are untested.

## Study guide

On iPadOS 26 with Apple Intelligence, use a page of handwritten lecture notes and a 30-page notebook or long PDF.

1. ⋯ › Study › Study Guide…, Write From › the page. Time Summary and Practice Questions.
2. Add to Page, and Save N as Flashcards.
3. Write From › Whole Notebook on the long one, timed. Then a transcribed recording.
4. Open it on an iPad without Apple Intelligence.

Expect: the points match the notes, the answers are in them (write down anything made up), and the long notebook finishes. Without Apple Intelligence it explains why. Look out for "These notes are too long…" and "…wouldn't write about these notes." Notes go in pieces of 3,200 characters (`StudyGuide.chunkLimit`). If the output is nonsense, check library search finds the page's words.

## Flashcards

Use a notebook with study tape over a word of handwriting and over a line of a PDF, on an iPad and an iPhone.

1. ⋯ › Study › Flashcards…, Make Cards from Study Tape. Open a card, Change Area, drag an edge and a corner, Done, Save.
2. Study. Tap the tape on a tape card, tap again, then Show Answer. Answer one card Again and the rest Good.
3. Read the slip at the end. Turn Settings › Writing History › Keep Writing History off and study again.
4. Study a tape card made by an older build, and one whose question and answer were swapped.
5. With VoiceOver on, Show Answer on a tape card and on a written one.

Expect: a new card shows the whole line the tape is on and the lines that run on from it. The frame can't leave the tape out, and the card changes only on Save. The tape peels off in place and goes back, and other cards turn over. Print on a PDF card can still be read on the iPhone (write down the size if not). The slip counts each card once, and today's square is ticked and underlined. With the history off the slip has no week. An older card peels the same way, and a swapped one fades. VoiceOver reads the answer once.

Only tried in the simulator. VoiceOver's focus after the answer was read in code, not heard.

## Control Center

Add OwlLuna's Quick Note and Today's Page controls (Control Center › + › Add a Control). Tap Quick Note with OwlLuna closed, and again just after writing in a notebook. Tap Today's Page from the library, and with two windows open. Set the Action button, if any, to a control and press it.

Expect: each opens one quick note or today's page. Writing is saved first, and the front window opens it.

## Stickers from photos

+ › Sticker… › My Stickers › From Photo… with a pet, a person, a mug, a screenshot and a busy landscape. Enlarge each at 5×.

Expect: "Cutting Out…", then the subject with a white die-cut edge, no halo or background, nothing cut off, within a few seconds (write down how many). The landscape gives "No Subject Found" › Use Whole Photo.

## Spotlight

With Settings › Search › Find Notebooks in Spotlight on, write an unusual handwritten word and an unusual typed word in a notebook with a PDF, and wait a minute. Search Spotlight for the title, each word, a PDF word, and a locked notebook's title, and tap a result. Then rename and search, delete and search, and turn the setting off and search.

Expect: results show the title, "Notebook, N pages" and the cover, and open the notebook. Locked notebooks never show. Only current names show, deleted ones go, and with the setting off nothing shows.

## Tabs

Shortcuts, with three tabs and a keyboard (⌘F never reached the app in the iPadOS 27 simulator):

1. ⇧⌘], ⇧⌘[, ⌃Tab, ⇧⌃Tab, then ⌘W until one notebook is left, and ⌘W again.
2. ⌘F, a word, ⌘G, ⇧⌘G, Esc. ⌘F in the library.
3. Open a notebook and, without touching the screen, press ⌘Z, ⌘N and ⌘F.
4. Press ⌘Z in a notebook, open another in a tab, and press ⌘W. Then ⌘W in Find, Focus Mode and Present.

Expect: each works once. ⌘W closes tabs, never the window, then goes to the library. ⌘F opens the find bar, or the library's search. Step 3 needs no tap first.

Dragging, with four tabs: drag tabs to the end and the middle with a finger, then a pointer. Hold a tab for Move Left, Move Right, Close Other Tabs and Open Beside. Drop one on the page. Visit the library, then restart the iPad. Expect tabs to land where dropped with no "+" badge or copy, the shown tab to stay shown, the page not to scroll or take the drop, and the order to survive the restart.

In an iPad window, with two tabs: make the app a window, tile it, and fill the screen again. Expect the first tab beside the window's buttons in a window and at the margin in full screen.

Two windows, in Split View and then Stage Manager:

1. Window 1 opens X. Window 2 opens Y and leaves the Open Another Notebook in a Tab… picker up.
2. Window 1 opens Z, then window 2's picker taps Z. Window 2's library taps X.
3. Write in both and change the pen in one. Close one window from the app switcher.

Expect: a notebook open in one window is brought forward there, never opened twice. The pen is shared, both windows save, and the other window carries on.

Place, with two tabs: in the first, pinch in, scroll partway down and to one side, switch to the second tab and back. Repeat at Fit Page (⌘9), on an open whiteboard, in single flow, after turning the iPad while the other tab is on show, and after a visit to the library. Expect each tab back at the same zoom with the same part of the page in view, with no jump from the top of the page. A link to a page in the first tab still opens at that page.

Many tabs, on an Xcode build: open twelve heavy, PDF and photo notebooks as tabs. For 30 minutes, step through them with ⇧⌘], write, undo, record for five minutes and leave the app twice, writing down memory every five minutes. Expect no crash or `JetsamEvent`, no blank tab, undo kept per tab, and memory levelling off. With twelve open, Open Another Notebook in a Tab… is greyed out. Keep an Allocations trace.

## Resizing the editor

Only checked in the simulator and in tests. Use a written notebook of several pages with two tabs open, and scroll to the lower half of page 3.

1. Loop and hold round some ink so it selects, then Done. Press ⌘F, then Esc. On a PDF page choose Select PDF Text, then Done. Do it again with One Page at a Time, and in each of two notebooks one above the other.
2. Turn the iPad to landscape and back, at 1× and pinched to 5×.
3. Hold a tab for Open Beside, then drag the divider slowly, then quickly, as far as it goes both ways.
4. With Stage Manager on, resize the window by its corner.
5. Repeat steps 2 to 4 while typing in a text box, with the zoom window open, and with a Find match showing.

Expect: step 1 moves nothing as the bars and tabs go and come back. A turn or a resize keeps what you were looking at in view at the same zoom, and turning back puts it where it was. The text box, the zoom window's outline and the match stay where they were on the page and in view. The divider drag stays smooth; ink may look soft while it moves and is sharp a moment after you stop. Keep Animation Hitches for 30 seconds of dragging the divider.

## Second screen

So far only checked with a stand-in window. Connect a display (mirroring, Stage Manager off) and use a notebook with Presenter Notes… on three pages and study tape on one.

1. ⋯ › Present › Start Presenting (⌥⌘↩). Draw the laser and change its Laser Colour.
2. Pinch, turn pages with the arrows, the space bar and the bar, and lift the tape.
3. Hide and show the panel with Notes and Next Page. Tap Done.
4. Present, then unplug and replug the display.
5. With Stage Manager on, try step 1 again and write down what happens.
6. ⋯ › Present › Whole Page. Without presenting, write a few lines with the Pencil, highlight, erase, undo, type in a text box and zoom in. Do the same with Page as I See It, scrolling from one page to the next.
7. Switch to another notebook's tab, take a photo with Add › Take Photos…, then go back to the library.
8. Lock the notebook, open it, then pull down Control Center and go to the Home Screen and back.
9. Leave the iPad alone for longer than its Auto-Lock time.

Expect: the display shows only the page, on black, centred, following zoom and lifted tape, with a smooth laser and fading tail. Notes, the next page and the clock stay on the iPad. After Done it mirrors again, and unplugging doesn't stop the presentation or crash. In step 6 each line follows the Pencil and doesn't blink as it lands, writing feels as quick as with no display, and Whole Page never zooms. The tabs and the camera don't show on the display, the library does. A locked notebook leaves it black until it is unlocked, and the iPad stays awake.

## One page at a time

Only checked in the simulator and in tests. Use a written notebook of ten pages, with ⋯ › View › One Page at a Time.

1. Write a page with your palm down, right up to the left and right edges, lifting the palm mid-word.
2. Swipe left and right with a finger: a short drag, a long one past the side, and a flick.
3. Pinch to 3×, pan to the right side, then swipe again from there.
4. ⌘F a word on another page. Open the zoom window and write until it reaches the foot of the page.

Expect: the Pencil and a resting palm never turn a page. A short drag springs back, and a long swipe or a flick turns one page. Zoomed in, the first pan stops at the side and only the next swipe from there turns. Find and the zoom window go to the page they need.

## Edge to Edge

Only checked in the simulator and in tests. Use a 13-inch iPad if you have one, with a notebook of 4:3 grid pages and one of A4, and turn on ⋯ › View › Edge to Edge.

1. At 100%, write for a minute right up to both edges of the page, with your palm half off the side of the iPad.
2. Scroll up and down fast, then try to push the page sideways with one finger and with two.
3. Do both again with One Page at a Time, then swipe to turn the page.
4. On a 4:3 page go through Focus Mode, Fit Page and Present. Put the tray at a side, and turn the iPad.
5. Turn Edge to Edge off and on again at 100% and at 300%, halfway down a page.
6. Lasso a word that touches the edge of the page, and resize it.

Expect: at 100% the page goes from one side of the screen to the other, or to the tray, and never moves sideways. The Pencil writes to the very edge, and a palm there leaves no mark and turns no page. A 4:3 page that is presented fills a 13-inch screen. Turning it off and on keeps the zoom and the line you were reading. Handles beyond the edge come into sight when you zoom out a little.

## Selecting pages

Only checked in the simulator and in tests. A Shift-click and Escape have never been tried with a real keyboard. Use a notebook of 30 pages or more.

1. Open the page navigator, hold a page and tap Select. Tap a few more pages, then one of them again.
2. Drag a selected page onto a page further on, holding near the foot of the grid until it scrolls.
3. Move › To the Start, To the End, and After Page… with a number. Then Duplicate, Tags… and Delete, with one Undo after each.
4. With a keyboard or on a Mac: Shift-click a page some way from the one ticked last, then ⌘A, Delete, ⌘Z and Escape.
5. Repeat step 1 at the largest text size and on an iPhone.

Expect: a tap ticks a page and never opens it. The selected pages travel as one stack with their count and land together, in their order, where the mustard rule shows. Move leaves them selected and the grid scrolls to them. Each action is one Undo, and deleting the page on show leaves the editor on the page that took its place. Shift-click ticks the whole run, and Escape stops selecting with the navigator still open. At large text every row has a box, and on an iPhone the foot bar shows symbols.

## Menus, errors and Undo

Only checked in tests, which press a button the way VoiceOver does and send the keys from inside the app. Neither VoiceOver nor a real keyboard has been tried.

1. With VoiceOver on, choose another order from Sort, then New › New Folder… and Cancel. In a notebook choose ⋯ › Delete Page, then Cancel.
2. Import PDF… a text file renamed to .pdf, and choose OK. Then a locked PDF, with a wrong password first.
3. With a keyboard attached, delete a notebook, open one you haven't changed since, and press ⌘Z. Press it again with the page navigator open, and with "Delete this page?" on the screen. Go back to the library and press it there. Delete another notebook, choose a shelf with the arrow keys, and press ⌘Z, then ⌘F.
4. On an iPhone with a keyboard, go back to the list of places, delete a folder and press ⌘Z. Then choose a place with the arrow keys and Return.
5. In the library open Sort, then Settings, and press ⌘Z, ⌘F, ⌘N and ⌘T in each. Close them, hide the sidebar, and press ⌘, and ⌘F. Hold ⌘ on the shelf and read the list of shortcuts.

Expect: each menu and notice closes, what you chose is done once, and VoiceOver goes on to what is in front. It says that the password didn't work. In the notebook ⌘Z leaves the deleted notebook alone, and in the library it brings it back, as it does the folder. ⌘F goes to the library's search, and ⌘, opens Settings with the sidebar hidden too. Behind Sort and Settings nothing changes, and the list names each shortcut once.

## Whiteboards

A board has only been laid out at 5× in the simulator, never written on with a Pencil.

1. New › Whiteboard. Write at 1× and small at 5×.
2. Pinch out to 0.15×, drag several screens away and to a corner, and write there at 1× and 5×.
3. Whiteboard › Show Everything, then Actual Size. Pan and pinch with the tools showing.
4. Back to Pages, and reopen the board.
5. Multiply the ink (Select Ink Across Pages, tap the ink, Duplicate) to several thousand strokes. Pan, pinch, Show Everything, reopen.
6. Export › This Page › Time-lapse Video…. ⌘F a word written far out. Present the board on a display.

Expect: ink lands under the tip and is sharp at any distance, with no blank tiles or jumps. Show Everything fits all the ink within about a second, and the board reopens quickly where you left it. Memory levels off. The time-lapse shows all the ink in order, at most twenty seconds. Find brings the word into view, and the display shows the inked area with the laser. Keep Animation Hitches for 30 seconds of panning and Allocations for a minute.

## iPhone

Only checked in the simulator, on an iPhone Duo (iOS 27.1 folded, iOS 27.2 folded and opened), an iPhone 17, an iPhone 17 Pro and an iPhone 18 Pro Max. Use an iPhone signed in to the same test Apple Account as the iPads, and an iPhone Duo if you can.

1. Write with a finger. Scroll and pinch with two fingers, then rest the side of your hand on the page while writing.
2. On a folded Duo, use the column on the right: change shelves from its tabs, make a notebook from New, and in the editor take each pen, the eraser and the lasso, Undo, Add and More. Tap the title and the page count at the top of the page. From Tools, turn the Ruler on and off, then pick Shapes and draw a rectangle from the column beside the rail. Turn the phone on its side, once each way, and scroll the column to every pen, the eraser, the lasso and Tools.
3. Unfold the Duo with a notebook open. Hold it sideways, zoom all the way out and scroll between pages with two fingers, then hold it upright and use Tools and Shapes from the band, then fold it again. Do the same in the library, choosing a folder from the tabs both ways. Do it once more with Find open.
4. In a notebook, add a whiteboard, open More › Whiteboard › Whiteboard Guide, tap Done and at once tap beside the closing sheet. Do it opened and folded.
5. On another iPhone, go back from the shelf with the plate at the top left and choose the same place again. Turn the phone to landscape in the library and the editor.
6. Write a page on the iPhone and let it sync to an iPad, then the other way. Open Settings and read the notes under iCloud, Recordings and Search.
7. On a Duo with iOS 27.2 or later, write with an Apple Pencil (USB-C), then with a finger, then look at Settings › Input.
8. On the smallest iPhone you have, ideally an iPhone SE or a mini, go through the library, a notebook, the tool tray, More and Settings, upright and on its side. Select a text box, open the zoom window, and on a fresh install read the tip on the first whiteboard. At the largest text size select tape, a voice note and a text box, crop a picture, do the same in Focus Mode, and follow a link to another page and to another notebook. Rename the voice note, and turn the iPhone with half the name typed. Use Select Ink, Circle and Hold, Present and Replay at that size too, and Select Ink with the iPhone set to French. Move the tray to a side and select tape.
9. Look at the library's bar at the default text size, at the largest, and with the iPhone set to German. Tap Sort, Select and New each time.
10. At each of those settings tap Select and choose notebooks, on the small iPhone and a folded Duo too. Use Favourite, Tags, Move, Lock, Export and Delete, upright and on its side. Tap the count and the paper between and beside the buttons, and with the library scrolled, the paper just under the search field.

Expect: a finger draws from the first launch, two fingers never draw, and a resting hand makes no marks. On the small iPhone every control can be reached and nothing is cut off, and the half-typed name is still there after the turn. The library's bar always has Sort, Select and New, with Shelf or List beside them or in Sort's menu as View As. While notebooks are selected, the count and all six actions stand on a strip at the foot of the screen with no "…" button, and the undo slip sits above it. A tap on the count, the strip's paper or the paper under the search field does nothing, and the strip's paper reaches the foot of the screen. After the Pencil's first stroke only the Pencil draws, and Draw With is back in Settings. Nothing in the column sits under the camera or the status bar, and menus open beside it. With Find open, the keyboard stays through every turn and fold. The Tools plate turns mustard while the Ruler, Shapes or Handwriting to Text is on, and the shapes stand beside the rail, or under the band upright. Unfolding keeps the page and shelf you were on. Opened, the editor's buttons and tools stand in the column on the right when sideways and in a row across the top when upright, with the title over the page and the Pages column beside it, and scrolling never freezes. Opened, the library has no sidebar: its tabs stand in the column when sideways and hang from the band when upright. The guide names the column or the band, and the notebook stays open after the tap beside its sheet. The same notebook opens on both devices with its pages and ink. Notes say iPhone, never iPad, and until a Pencil is used Settings has no Draw With, Double-Tap or Squeeze.

## Mac

Not yet run as a signed build, so iCloud and the App Group haven't been tried on a Mac. First build it once from Xcode with your account, for My Mac (Mac Catalyst), so it gets its iCloud and App Group profiles.

1. In a window and in full screen, click every button in the library's and the editor's bars, including those beside the traffic lights. Drag the window by an empty part of a bar, and resize it.
2. Right-click a notebook, a shelf in the sidebar, a tab, a page in the page navigator and a sticker.
3. Write with the trackpad and with a mouse. Pinch to zoom, and scroll with two fingers.
4. Open New Notebook, Settings, Change Cover, Tags…, the export options, the study guide and a deck. Read the notes under Appearance, iCloud, Recordings, Search and Daily Journal in Settings.
5. Import PDF… from Finder, and drag a PDF from Finder onto the shelf. Export a notebook as a PDF, then drag one from the library onto the Desktop.
6. Record Audio, Take Photos and + › Today's Events, allowing each. Lock a notebook and open it.
7. Turn on Sync with iCloud. Write a page on the Mac and let it reach an iPad, then the other way. Add the Continue Writing widget to the desktop and click it.

Expect: the traffic lights sit level with the bar's buttons in a window and go in full screen, and every button takes its click, even at the very top of the window. A right-click opens the menu a held tap opens on the iPad, at once. The pointer draws from the first launch, two-finger scrolling never draws, and Settings has no Draw With, Double-Tap or Squeeze. No sheet crashes or opens empty. Notes and messages say Mac, never iPad, and point to System Settings. Files from Finder come in with no permission error, and the dragged notebook lands as a PDF. Write down whether the export's share sheet can save the PDF in a folder. The microphone, camera and calendar each ask once, and the lock asks for Touch ID or the Mac's password. The same notebook opens on both with its pages and ink, and the widget shows the notebook you last wrote in.

## Performance

None of these has been measured on a device yet: the simulator can't see hitches or graphics memory.

Scroll hitches, on a 120 Hz iPad Pro with Animation Hitches: flick for 30 seconds through 500 notebooks (`-seedLibrary 500`), the 300-page PDF and the heavy stand-in, each also at 5×. Expect a hitch time ratio under 5 ms per second, Apple's "good", and no visible hitch as pages load or a pinch ends. On Debug, `-framePacing` shows long frames for comparison.

Memory at 5×: keep both `PERF v2 memory` lines from the heavy fixture's test, then take Allocations while scrolling the heavy stand-in and the PDF, at 1× and 5×, for three minutes each. Expect memory to level off with no warning or `JetsamEvent`. The simulator's heavy figures were 516 MB scrolling and 520 MB at 5×.

Undo budget: undo keeps 48 MB divided by the heaviest page's saved ink, between 20 and 200 steps (`UndoBudget`).

1. From Download Container, take a heavy page's `ink/<page id>.pkdrawing` size and work out its step count.
2. In Allocations, make ten strokes more than that, a second or two apart, between two marked generations.
3. Undo until it greys out, counting. Repeat with 30 strokes on a light page.

Expect: the heavy count matches step 1 and the first ten strokes stay; all 30 light ones undo. Memory grows by at most about twice the count times the file size; more means the budget should use a drawing's size in memory.
