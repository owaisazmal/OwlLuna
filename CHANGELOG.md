# Changelog

All notable changes to OwlLuna are listed here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Each TestFlight build has its own section, such as 1.0.0-build.3 for build 3 of 1.0; the build that goes to the App Store also gets a section with the version alone.

## [Unreleased]

### Added

- Pages can go from one side of the screen to the other. With Edge to Edge, in More › View, nothing is left beside the page at Fit Width, so you write on the whole width without zooming in and the page can't drift sideways. Fit Page and Present leave no margin either, and the gaps above and between pages stay. Turning it on or off keeps your zoom and your place. The choice is kept on each device. (Issue 66)
- 4:3 pages, the shape of a 13-inch iPad's screen held upright, in grid and every other paper. Choose 4:3 as the page size of a new notebook, in the paper drawer or in Settings. With Edge to Edge, a 4:3 page you present fills a 13-inch screen. (Issue 92)

### Fixed

- Turning an iPhone or iPad keeps the top of the first page in view when you are scrolled all the way up. It showed the middle of the page instead, also after Find had gone to the first lines and was closed.
- On an iPad, one tap on Go in Go to Page takes you there. The first tap only put the number pad away.
- At the largest text sizes, the bookmark beside the page number fits its ribbon. It was cut off at both sides.
- With two notebooks side by side and a sheet or a card open in one, ⌘Z and ⌘X no longer change the word in the other's Find field.
- With a sheet or a card open over Find, ⌘Z and ⌘X no longer change the word in its field.
- The editor and every sheet show waiting as the app's own thread, as the library does. They showed the system's spinner, or its bar.
- With a sheet or a card open over a text box you are typing in, ⌘Z and ⌘X no longer change its words, and typing goes on where the caret was.
- What you are typing in a text box is there when you duplicate or export the page, or delete it and press Undo. The words you had just typed were missing.
- With "Your latest changes aren't saved yet" or the card for a PDF from another app open, shortcuts no longer change the notebook behind it.
- When two things go wrong at once, you are told of each in turn. An error that came as another's card closed was never shown.
- If something goes wrong while a menu is open, what you choose in it is still done. It was dropped.
- After an error over an open sheet or card, the notebook's shortcuts go on working and later errors are shown. Both stopped until you opened the notebook again.
- Esc on the card that asks for a PDF's password no longer leaves the import waiting with nothing on screen. The card stays until you choose Skip or Unlock.
- In an iPad window with several notebooks open in tabs, the first tab starts beside the window's own buttons. They covered its name.
- With one page at a time, the page stays where it is when Focus Mode or Find begins or ends, and when tabs or a second notebook come or go. It went back to its top.
- With two notebooks one above the other, the pages of both stay where they are when Focus Mode or Find begins or ends in one. The keyboard no longer puts the notebooks side by side.
- At the end of the last page, the pages stay where they are as Focus Mode begins and ends. They slid down under the tools and stayed there.
- A page you go to or fit in Focus Mode, Find or Select Ink has its top in view when the bar comes back. It was left under the bar.
- After you add a page taller than the others, you can zoom out until all of it shows straight away. That only worked once the view had changed, such as after a turn.
- On an iPhone, in a narrow iPad window and at the largest text sizes, the tip on your first whiteboard shows both its buttons whole. They read "…" or were off the screen.
- On an iPhone, the bar over a selected text box or picture no longer covers the bookmark and the page number. They make way where it would reach them, and come back when you tap Done.
- On an iPhone, the zoom window's title stays on one line, so the strip under it is whole. Where the title doesn't fit, the page number stands alone. It pushed part of the strip off the screen, or all of it on a small iPhone and at the largest text sizes.
- At the largest text sizes, the icons in menus no longer run into the words.
- On a folded iPhone Duo held sideways, the Back button is clear of the camera and every pen can be reached. The pens, the eraser, the lasso and Tools scroll there.
- On an iPhone Duo, Find's field keeps the keyboard when you turn, fold or unfold the phone.
- With VoiceOver, choosing something in a menu closes the menu, and so does a button on a question or an error. They stayed open, and OK on an error did nothing at all.
- When something goes wrong in the library while you have a notebook open, you are told over the notebook, and it stays on the screen. It went away until you tapped OK. If a sheet or a card is open, you are told once you close it.
- ⌘Z in a notebook no longer undoes your last change in the library, where you couldn't see it. It did when the notebook had nothing left to undo, and with the page navigator open.
- With a question or an error on the screen, such as "Delete this page?", ⌘Z leaves what is behind it alone.
- On an iPhone at large text sizes, the bar over something you selected, or over a picture you are cropping, fits the screen with its Done button whole. It ran off the sides, the one over tape most of all. So did the bars in Present and Replay.
- Select Ink's Done button is always on the screen. On an iPhone it was off the side in French and Spanish, and at large text sizes, where an upright iPad had the same fault. What to do is now said on two or three lines where one is too long, and Keep Circle is shown as a circle where its name doesn't fit.
- On an iPhone, the bar over something you selected no longer covers the button that leaves Focus Mode, which moves under it.
- On an iPhone, Back to Page 1, shown after you follow a link, keeps clear of the bookmark and the page number. With a long notebook title it also ran off both sides, and now the title is shortened.
- On an iPad at the two largest text sizes, the zoom window's writing strip is whole, also when you change the text size while it is open. Its foot was cut off.
- In the library, shortcuts do nothing while a menu, a card, a sheet or an error is open. ⌘Z, ⌘F, ⌘N and others still worked on the shelf behind it.
- With a keyboard attached, ⌘F goes to the library's search after you choose a shelf with the arrow keys or close a notebook on an iPad, and on an iPhone Duo unfolded and held sideways. It did nothing then.
- An error about a PDF from another app stays until you tap OK, also when the notebook under it closes. Files that couldn't be imported are all named when you pick more in the meantime, and the second of two errors about flashcards is shown too.

## [1.0.1-build.13] - 2026-12-30

### Added

- Put the tool tray where you want it. Hold it anywhere and slide it to the top, the bottom or either side of the editor: the four places are stitched out while it moves, the nearest one turns mustard, and it stays where you let go. At a side it stands upright, and the page makes room for it there and at the top. Customise Tools has Tray Position, which moves it without a drag. The place is kept on each device. (Issue 82)
- The zoom, in per cent, stands after the notebook's title. Tap it and pick a value from 25% to 500%, so a page goes back to exactly 100%, where it fills the width. The lock beside it keeps the zoom from changing when you pinch, and a notebook stays locked at its zoom until you unlock it. Where the bar has no room, as on an iPhone held upright, both are in More › View. (Issue 73)

### Changed

- Holding a pen in the tray opens its options when you let go rather than while you hold, because holding and sliding now moves the tray.

### Fixed

- A locked notebook asks for Face ID, Touch ID or the passcode whenever you open it. It could open without asking if you had locked it from the library while it was still being saved after closing, while it was in a tab behind another, or while it was open in a second window that was off the screen. So could one of two locked notebooks tapped at the same moment. A notebook you are writing in still stays open as you lock it, until you leave it.
- Undoing a highlight just after drawing it always takes it off the page. With no other highlight on the page and the device busy, it could stay in sight until you drew the next one, though the notebook no longer had it.
- While a recording is replayed with its ink, letting go of the position slider takes the sound there, and the bar and the page follow it again. On iOS 27 they mostly stayed where the slider was dragged, while the sound played on from its old place.
- In the Recordings list, the position of a recording that is playing can be dragged all the way, forwards and back. The drag stopped after a short way, and dragging back also pulled the row open on its Delete button.
- On an iPad, a tap on a greyed-out button does nothing. It used to press a live button within a finger's width: with nothing left to undo, another tap on Undo redid a step, and a tap on a greyed-out Redo undid one. The same happened in the ink dish and the writing calendar, and in menus, where a tap on a greyed-out row ran the one next to it. In the link card, a tap at the edge of the page you are on linked to the page beside it, and in the sticker drawer, a tap at the edge of the tile that is cutting out a photo put the sticker beside it on the page.
- Present opens on the page you are reading. When you had scrolled most of the way down a page, it could open on the next one.
- On an iPhone held upright, the whole Find bar stays on the screen: it was wider than the screen as soon as it showed a count or "No matches", and Done was cut off. Once something is found, the arrows and the count stand on a small board of their own over the keyboard, in reach of your thumb.
- Holding the page ribbon opens only Go to Page. The page navigator used to open as well, after you let go.
- In an iPad window, a notebook's title no longer runs under the buttons beside it.
- On an iPhone held upright, the notebook's title stays in the editor's bar while you record and in larger text. On some iPhones it was squeezed or left out, and an iPhone SE on its side could lose it too. In larger text Redo may make way for it while you record; hold Undo to redo.
- On an iPad with a whiteboard open, the editor's bar keeps its buttons and the notebook's title in split view and in smaller windows. Add, Record, Export, More and those between them gave way to a "…" that opened nothing. Where they don't all fit, Back to Pages now drops its words first, and after that the buttons left out are in More. In the smallest windows, and on a small iPhone, Redo makes room for the button that stops a recording, and a held Undo still redoes.
- Leaving Focus Mode, Find, Select Ink or Present no longer cuts off the top of the page. The first page, and any page you had presented, came back a bar's height too high.
- When pages wider than the others are added, such as a presentation's slides, or deleted, all the pages are fitted to the screen's width again at once. They ran off its side, or stayed small, until the device was turned or the notebook opened again.
- With two notebooks side by side, the keyboard works in the one you are using. When a card such as Rename closed in the other notebook, both were unlocked or Find ended, ⌘X, ⌘V and the arrow keys could act in the other one. After you added a sticker or a picture from a notebook's bar, ⌘Z could undo a step in the one beside it. Closing one of the two hands the keyboard to the one that stays, and a card that closes over Find leaves it in Find's field. While one has a sheet or a card open, keys no longer change the other behind it: ⌘Z undid a step there, ⌘N added a page, and ⌘W closed it.
- With notebooks open in tabs, ⌘W closes the tab you are in. It closed the whole window if you had pressed any key before opening the second notebook, and in Find, Focus Mode and Present.

## [1.0.1-build.12] - 2026-12-27

### Added

- Simplified and Traditional Chinese, in the app, its widgets, Siri phrases and permission messages. The translations have not yet been checked by native speakers.
- Settings › About has Rate on the App Store, which opens OwlLuna's page there with the review form.
- After a notebook has been closed on three different days, going back to the library asks once for a rating on the App Store. It asks at most once a version and not again within four months, and iOS shows it at most three times a year.
- Voice notes on the page. Add › Voice Note puts a small label on the page and starts recording; keep writing, and tap the label to stop. A tap plays it where it lies and the next tap pauses it, with its wave filling as it plays. Hold it to move, resize or turn it, to name it, or to share its audio. A voice note belongs to its page: it is undone, duplicated, deleted and synced with it, shows in thumbnails and exports as its label, and is not in the Recordings list. Voice Note can also be a shortcut in the tool tray. (Issue 78)
- An open folder shows the folders inside it, as cloth slipcases ahead of its notebooks. Each has its name, how many notebooks it holds, and the first few showing over its edge. Tap one to open it, hold it for the folder's menu, or drop a notebook or another folder on it. The line under a folder's name says what it is inside and leads back there, and an iPhone's Back returns the way you came. (Issue 75)
- New Folder asks what the folder goes inside, and in an open folder New has New Folder Inside. Until now only holding a folder in the sidebar offered that. (Issue 75)
- Write while a second screen shows only the page. More › Present has Second Screen: Mirror iPad, as before; Page as I See It, which follows your zoom; or Whole Page, which stays whole however far you zoom in. The iPad keeps the editor with all its tools, and the audience sees the page, each line as it is drawn and the words as they are typed. Presenting with the laser follows the same choice. The iPad stays awake while its page is up, and a locked notebook leaves the second screen black until it is unlocked. (Issue 77)
- Apple Pencil Pro ticks when you have rested it long enough at the end of a stroke for Straighten Shapes, or for Circle and Hold to Select, so you know you can lift. A line that will come out level or upright gives a second, lighter tick, and dragging the end of a straightened line with the Pencil ticks as it settles level, upright or at 45°. A stroke that would stay as drawn gives none. (Issue 67)
- In the sidebar, drop a folder on another to put it inside, or on the edge of a row to put it beside that one, at any level. Undo puts it back. (Issue 75)
- Hold Undo or Redo to bring out a wheel, and drag without lifting: left goes back through your steps and right goes forward, with the page following. A mustard rib marks where you began. Let go and the page stays as it is, with the wheel still out to turn again until you tap or write on the page. A step on a page that isn't showing brings that page up. It works on every Undo and Redo: in the editor's bar, the ink dish, the Shapes strip and Select Ink. With a keyboard, ← and → turn it and Escape puts it away, and VoiceOver opens it from the button's actions. A tap still takes one step. (Issue 88)

### Changed

- A new logo: an owl in round glasses on a red pencil, in front of a full moon. The app icon has it in all six colours, each with its own pencil, and Settings › About shows it too.

### Fixed

- Undo and then Redo could leave a page blank, and it was saved blank. It could happen to a change made with the lasso, the Shapes strip, Handwriting to Text or Highlight Text, once the page had been off screen while many others were looked at, or after the device ran short of memory. Redo now puts back what was there.
- A notebook opened again just as it was closing, from a tab behind the bar or as its window went away, could be taken for closed. iCloud sync or a second window could then change it under the editor, and a page could lose its ink. It now stays open, with its undo steps.
- If the notebook beside it couldn't be saved on the way back to the library, a notebook iCloud sync had just updated could stay open as its old version, and what was written in it after that was lost. The new version now opens.
- A button in the tool tray no longer stays highlighted when a card or a sheet opens while an Apple Pencil or a pointer is over it. A grey square could stay on Study Tape, Handwriting to Text or Sticker, or land beside the button after a shortcut was added, until something else was clicked. The same goes for every other button that opens a card or a sheet. A shortcut that is on also keeps a clean blue frame under the Pencil or the pointer, where the frame was drawn twice. (Issue 87)
- A cover or a page's thumbnail drawn at the same moment as others could come out partly in their colours, and was kept that way: a seam across a cover's cloth, or half a page's lines in another paper's colour. A PDF's slides with see-through shapes could look like that in the editor too. Each is now drawn apart from the rest, and thumbnails saved before are drawn again.
- Zooming all the way out or in, far down a long PDF or notebook, no longer makes the pages vanish for a moment as you let go. After a zoom out from close up, a slow PDF also fills the screen sooner.
- The request for a rating could come up over Face ID's own prompt, and after a notebook that failed to open, was never unlocked or was closed with changes it couldn't save. It now comes only after a notebook was open and closed saved, with the library in front and nothing over it.
- In Chinese, the lists and sentences the app puts together are joined the way the language does. Sync notices, backup and notebook-file reports, a pen's description and what VoiceOver reads for a day in the writing calendar had English commas and spaces in them.
- In French, VoiceOver read This Week's days as "sur lundi et mercredi". It now reads them after a comma.
- A notebook that iCloud couldn't sync and the library couldn't name has a sentence of its own in each language. It was put together in English word order.
- iCloud sync waits for a placed picture's file before it takes in a notebook that names it, as it does for a page's ink. The notebook could arrive without the picture, and writing in it then took the picture away on every device. A device that still has the file now keeps it and puts it back, and one that 1.0.0 left without it takes it from iCloud once it is there. A file that is on no device any more holds its notebook back for a day at most: the notebook then comes without it, and takes the file if it turns up later, when its pages and cover in the library are drawn again. Only a notebook with newer writing of its own on this device goes on waiting, so that writing is never sent over a version whose picture may still come.
- A recording or voice note that a call, Siri or another app's sound stopped from playing shows as paused, and one tap carries on. It went on showing as playing.
- A notebook whose cover is its first page could get a blank page for a cover after iCloud sync had changed the notebook: in the widget, in Spotlight, and at times in the library, where it then stayed. The page is now drawn first, a blank page is never kept as a cover, and covers left blank are drawn again.
- On the New Notebook screen VoiceOver joins a paper's kind and colour the way each language does. The starters ran the two names together in German, French and Spanish, "Papier Gepunktet Elfenbein" for one, as did the cover's preview in German; they now say "in", "couleur" and "color" before the colour.

## [1.0.0] - 2026-12-20

The first release on the App Store, for iPad and iPhone. It is build 11, so what it holds is in [1.0.0-build.11] and the builds before it.

## [1.0.0-build.11] - 2026-12-12

### Added

- Settings › Apple Pencil has Scribble Sensitivity under Scribble to Erase, shown while that switch is on: Stricter, Standard or Easier. Easier erases with a shorter, looser scribble that turns back four times and covers a third of a stroke; Stricter wants seven turns over two thirds of it. Standard is as before. (Issue 71)

### Fixed

- On a small Mac window the editor's title ran under Undo. It now ends in an ellipsis clear of the buttons, and steps aside when not even its chip fits.
- The page number is back in the middle of the page's ribbon. After Focus Mode, Find or another mode that hides the ribbons, the ribbon could come back shorter, with "of 3" sitting on its notch.
- On an iPad held upright with the sidebar showing, build 10 opened the library without its search field and put a button in the bar that opened nothing. Hiding the sidebar and showing it again brought the field back and moved Shelf or List into Sort's menu. An iPad's bar is as it was in build 9; an iPhone's keeps build 10's shortening.
- On an iPhone the actions for selected notebooks could be out of reach. A small iPhone kept Delete behind a "…" button, and at larger text sizes Favourite, Tags, Move, Lock and Export were gone from the bar altogether. An iPhone now shows them on a strip of the app's own at the foot of the screen, with the count above, at every text size and in every language. An iPad's bar is as it was.
- On the folded iPhone Duo, Select All and Done could push the library off the left edge while selecting, in French at large text for one. Select All is its symbol there when the words don't fit beside the search field.
- On the folded iPhone Duo, a tap high on the search field, Sort or Select scrolled the library to its top instead of pressing. iOS keeps the top of that screen for its tap that scrolls to the top, so the row now starts just under it. A tap above the row still scrolls the library up, and now stops at the top; it used to go past it and leave a gap.
- In the library on an iPhone, a tap on the paper just under the search field pressed whatever had scrolled underneath, a notebook or a card. The row of Search, Sort and Select on the folded iPhone Duo did the same. The paper round them now stops a tap.
- On an iPhone the list's sort tabs broke their names in the middle, "Open-ed" for one, at larger text sizes and in German at the default size. They keep one row while whole names fit, and stand in a column when they don't.
- With the eraser in hand, white ink on Charcoal vanished and every other colour went almost black, until a pen was picked again. On Kraft and the other coloured papers, and over a PDF or a photo, light ink darkened the same way. Ink now keeps its colour with the eraser in hand, on a page with highlights too.
- With Even Colour on, a highlight could stay on the page after a finger's eraser had already rubbed out the writing on it. It now goes as the eraser passes.
- A highlighter's line on Charcoal shows on the page as it does in the page's thumbnail and in an export. It was all but lost in the dark paper.
- A scanned page could come up with the writing of the page before it drawn over the scan. With One Page at a Time, any page with no ink of its own did the same when turned to from a written page of another size, and so could a page jumped to in the stack. A page now shows only its own ink.

## [1.0.0-build.10] - 2026-12-09

### Added

- Add › Page Before Current adds a page in front of the one you are on, with the same ruling, colour and size, and goes to it. In the page navigator, a page's card has Insert Page Before above Insert Page After. Undo takes the page away.
- Search finds handwriting that was read a letter or two wrong. When nothing on the shelf has the words exactly, the library looks again for whole words one letter off, or two in longer words, and marks the near word in each page's snippet. Find in Notebook does the same when nothing matches.
- A shape the lasso holds on its own can be changed by its points. Lasso a line, arrow, rectangle, triangle, circle or ellipse drawn from Shapes or by holding the pen at the end of a stroke, and square tabs stand on its ends, corners or rim in place of the box's handles. Drag a line's end to change its length and direction, a rectangle's corner to resize it (it stays a rectangle, the opposite corner kept), a triangle's corner on its own, or a circle's rim to change its radius. While you drag, a tag shows the length and angle, the size or the radius, in centimetres or inches, and a line's end settles level, upright or at 45° when it comes near. Rectangles, triangles and ellipses keep the knob that turns them. Each drag is one Undo, and VoiceOver can step a tab. Hand-drawn ink, and more than one stroke, keep the box.
- A notebook, or several, can be saved whole to one file and brought into OwlLuna on another device. Hold a notebook and choose Export as OwlLuna Notebook, or choose Select and then Export › As OwlLuna Notebooks. In the editor it is Export › OwlLuna Notebook…. The file holds every page with its ink, pictures, recordings and flashcards. To bring one in, open it with OwlLuna from Files or AirDrop, or choose Import Notebooks… in the library's New menu. Nothing in the library is replaced: a notebook that differs from the one you have comes in beside it as a copy, and one waiting in Recently Deleted is put back on the shelf.
- Settings shows how far a backup or a restore has got. Under the Backup rows a line counts the notebooks, such as "Restoring 4 of 8 notebooks", over a row of ticks that fill in as it goes. With a single notebook the row keeps its small busy mark.

### Changed

- A scan, or a PDF of scanned pages, can be searched much sooner after it's added. Each page gets a quick reading first and its careful reading after, as before.
- The library comes up sooner after a launch, and a notebook opens sooner, most of all the first one after a launch.
- After a pinch out on a large whiteboard, its ink is drawn sharp straight away. Before, it could stay blank or blurred for a few seconds.
- A notebook left open when the app closed is ready to write on sooner at the next launch.
- With notebooks selected in the library, Export as PDFs is now Export, which offers As PDFs and As OwlLuna Notebooks.
- Backing up a large library takes about half the time. The backup file is a little larger: about 1% for a library of PDFs, recordings and pictures, and up to a third for one of handwriting alone. Backups made by earlier builds restore as before.

### Fixed

- On Chalkboard, and on light paper that Dark Mode shows dark, pen colours are named as they are written there. Ink is written lighter or darker on those pages, so Green wrote light green, Light Green wrote dark green and Light Blue wrote dark blue under the old names. The names now follow the ink: Light Green, Green, Dark Blue, Dark Pink, White for black and Light Brown for brown. A pen's options show its colours as they are written on that page, on the page's colour, as the lasso's Colour card already did. On light paper nothing changes.
- A stroke taken away just after it was drawn, by Undo or by Snap Highlighter or a straightened shape putting another in its place, could stay drawn on the page until the next stroke. An undone highlight on a PDF page showed again while the pen was down over the same line and went when it lifted.
- With Even Colour on, highlights no longer lose the grouping that keeps highlights drawn one after another from darkening where they cross once Even Colour is off.
- After the app was stopped while in use, a window could come back without the notebook it had open. A window now always keeps its own note of what is open.
- With large accessibility text sizes, holding New in the library opens its menu again. Beside the sidebar on an upright iPad, where New has no chevron, the hold showed only the enlarged "New" label, so Quick Note, Whiteboard, Import PDF and Scan Documents could not be reached there.
- On an iPhone the library's bar could show one button that opened nothing in place of the layout switch, Sort, Select and New. It happened whenever the four didn't fit: on many iPhones at the default text size, and on every iPhone with larger text or in French, German or Spanish. The bar now shortens itself to fit. Shelf or List moves into Sort's menu as View As, and where the words still don't fit, Select and Select All show as symbols.

## [1.0.0-build.9] - 2026-12-03

### Added

- Pulling past the last page adds a page like it. With pages in a stack, pull up past the foot of the last page: a thread under it fills as you pull, and letting go once it is full adds the page and scrolls to it. One page at a time, swipe past the last page and the edge of the next sheet slides in, in the same paper, with Release on it once letting go would add it. A short pull falls back and adds nothing, and so does a quick flick, so flicking to the end of a notebook doesn't add pages. Undo takes the page away. VoiceOver has Add Page in the last page's actions. The pull is off on a Mac, while presenting, in a notebook that can only be read, and on an open whiteboard.

### Changed

- Switching between notebook tabs keeps each tab where you left it: the same zoom and the same part of the page, a page at Fit Page and an open whiteboard included. Before, a tab came back at the top of its page, fitted to the width. A tab opened at a page from a link or a search still goes to that page. Tabs keep their place across a visit to the library, but not once the app is closed.
- Add › Page at End, and the Add Page card under the last page on an iPhone, add a page like the last page with paper: same ruling, colour and size, passing over PDF pages and whiteboards. Before, they used the notebook's own paper. When no page has paper, they still do.
- On an iPhone Duo opened out, the editor is laid out like the folded cover, so the page gets the room the bar and the tray took. Held sideways, back, Undo, Redo, the pens, Eraser, Lasso, Add and More stand in the column down the right under the clock; held upright, they stand in a row in the band across the top. The notebook's title and page number sit over the top of the page, nothing floats over its foot, and the Pages column stays beside it. Record Audio, Recordings, Show Tools and Export are in More, as on the cover.
- Pens that run on past the end of the rail or the band fade out there instead of being cut off.
- On an iPhone Duo opened out, the library is laid out like the folded cover too, with no sidebar and no bar at the top. Held sideways, the thumb index stands in the column down the right under the clock: New, the shelves' tabs, then Shelves and Settings. Held upright, the tabs hang from the band across the top, the chosen one in cloth and reaching lower, with New at the start and Shelves and Settings at the end; they scroll sideways when there are many. Turning or folding the phone keeps the shelf you chose, and dropping notebooks on a folder's tab still moves them there.
- The Whiteboard Guide names each button where it is on the screen it was opened from: the column or the band on an iPhone Duo, More in a narrow pane or on an iPhone held upright, and the bar and the tray elsewhere. Before, it always described the iPad's bar and tray.

### Fixed

- On an iPhone Duo, Ruler, Shapes and Handwriting to Text can be reached from a Tools plate after Lasso in the rail or in the band across the top. Its card has Ruler, Shapes, Handwriting to Text and Zoom Window, then Picture, Text Box, Sticker, Link and Study Tape, and the plate turns mustard while Ruler, Shapes or Handwriting to Text is on. The shapes stand in a column beside the rail, or in a row under the band. Before, these were only shortcuts in the tray, which the Duo doesn't have.
- Closing a sheet in a notebook, such as the Whiteboard Guide or Pages, and tapping beside it straight away no longer drops you back to the library without saving. If iOS ever closes a notebook some other way, OwlLuna saves it first.
- On a folded iPhone Duo with a large text size, holding a shelf's tab in the column shows its whole name, as the column's buttons already did, and the word in the search field over the shelf is no longer cut off.
- On an iPhone Duo opened out, OwlLuna no longer freezes while you scroll between pages, which happened most when zoomed out. iOS 27 shrinks the bar at the top as you scroll, the pages scrolled back to keep their place on the screen, and the bar came back for that, over and over, until OwlLuna stopped answering and could only be closed. The editor's bar now stays as it is.
- On a folded iPhone Duo, a recording started from More can be stopped from the rail, where a Stop button stands while it runs. Before, the only way to stop it was to leave the notebook.
- On an iPhone Duo, notices such as "One finger writes" come down under the notebook's title and page number instead of behind them.
- A shape drawn from the Shapes strip starts exactly where the pen touches the page. Before, it started a little way along the drag, about 10 points, and further the faster you drew. A line or arrow drawn nearly level or upright is now straightened by moving its end, so its start stays where you began, and a rectangle or triangle is drawn starting from the corner you began at.
- When cropping a picture, the edge you touch is the one that moves, and it stays under your finger or Pencil instead of trailing behind it. Before, a quick drag that began on an edge could leave the crop as it was.

## [1.0.0-build.8] - 2026-11-29

### Added

- A PDF shared to OwlLuna, opened from Files or dropped on its icon can go into a notebook you already have. A card asks where it goes: New Notebook comes first and does what it always did, then the four notebooks you opened last, and Another Notebook… lists the rest with a search. The pages go after the notebook's last page, several PDFs in the order they came, and Open on the slip goes to the first of them. Tap away from the card and nothing is imported. With no notebook yet the PDF becomes one without asking. A PDF dropped on a shelf, and Import PDF, are as before.
- The editor's ⋯ › View card has System, Light and Dark and a Keep Paper Light row, the same choices as Settings › Appearance, so the look can be changed without leaving a notebook. The pages that are open change at once, paper and ink together. Keep Paper Light is dimmed while the app is light, where paper is light anyway.
- Change Area in the editor of a flashcard made from study tape opens its page under the crop frame, to choose how much of the page the card shows. Both sides are cut again when you save. It works on cards you already have, while the page and its tape are still there.
- Finishing a flashcard sitting shows a slip with the cards you studied, how many you knew the first time, and the days of this week you studied. The study days are kept with the writing history, which Settings › Writing History turns off or clears.
- While a text box is typed in, a strip of its type controls stands on the keyboard: typeface, size (hold − or + to keep going), Bold, Italic, Underline, list, text colour, and More for the whole Text Style card. With a hardware keyboard or on a Mac it stands at the foot of the window, and a narrow pane keeps the most used. Before, these were only behind the Text Style button in the bar over the page.
- The Text Style card has a size strip: slide the knob, or tap − and +, to set any size from 8 to 200 pt. The four named sizes are marked on it, the size is read out in points beside Size, and a whole slide is one Undo.
- A text box can be a dashed list, beside bullets, numbers and a checklist.
- A page, a run of pages or a whole notebook can be exported as SVG, from Export in the editor and Export as SVG in the library, one file a page. Every stroke is a shape of its own, in the order it was written, so a drawing app can select, recolour or move each line. Pen, fineliner and fountain pen are as exact as in a PDF; pencil, highlighter, crayon, watercolour and the calligraphy pen are plain shapes of the same width, colour and strength, without their grain. The paper, pictures, stickers, text boxes, links and study tape go in as pictures, each on its own so it can be moved, and No Paper leaves out the colour and ruling.
- Ink caught with the lasso can be given another colour and a broader or thinner line. Tap the caught ink: its card has Colour and Width above Cut. Colour opens the pen colours, the highlighter's and Custom Colour, and Width opens a strip that goes from half as broad to three times as broad, with − and + at its ends. The ink changes as you slide. Each stroke keeps its kind of pen and how faint it was, the ink stays caught, and a tap or a whole slide is one Undo. VoiceOver and Switch Control open the card from Colour and Width in the Select Ink bar's actions.
- The highlighter's options have an Even Colour switch, off at first. With it on, highlights keep one strength where they cross or run over each other instead of getting darker there: each is drawn as a flat shape and a later one covers an earlier one, so two lines from the same highlighter show no crossing at all. Print and pictures under a highlight show through as before, and the erasers, the lasso and Undo work on highlights as they always did. It is one setting for every highlighter and every notebook, and it changes nothing in what is saved. Thumbnails, covers, new flashcards and every export follow it: images, time-lapses, PDFs, where highlights stay shapes, and SVGs. While a stroke is being drawn, a crossing with an older highlight still looks darker until the tip lifts.
- Several pages can be selected in the page navigator and moved, duplicated, tagged or deleted together. Hold a page, tap Select on its card, then tap the others. The bar counts them and has Select All and Done, and a bar at the foot has Move, Duplicate, Tags… and Delete. Drag any selected page and the rest come with it as one stack with their count on it, or use Move to send them to the start, to the end or after a page whose number you type. They land together in their order and stay selected. Copies go together after the last selected page, Delete asks first, and each action is one Undo. With a keyboard, ⌘A selects every page, Delete asks to delete and ⌘Z undoes.
- Settings › Apple Pencil, or Drawing where there is no Pencil, has Line Smoothness: a strip with four stops, Sharper, Standard, Rounder and Roundest. Sharper squares the corners of what you write, Rounder and Roundest round them, and loops and curves keep their shape. Standard, where it starts, leaves the line as it always was. A line takes its shape as you lift, and Undo still takes the whole stroke in one step. It shapes the pen and the fineliner, and the fountain pen at Sharper; pencil, crayon, watercolour and the highlighter stay as drawn, and so does ink already on a page. Under the strip is a slip of paper to write on: slide the knob and what you wrote changes to show each stop. A finger writes on the slip only where Draw With lets it write on a page.

### Changed

- A flashcard made from study tape starts with the whole line the tape is on and the lines that run on from it, so a question of several lines is no longer cut off.
- Studying a card made from study tape, tap the tape and it peels off the clipping, as on the page, instead of the card turning over. Show Answer and Space lift it too, and a second tap puts it back. When an answer shows, VoiceOver goes to the card.
- A text box has two handles in place of its one knob: a square tab on its corner that resizes the box and its type, and a round knob on a stalk that turns it, like the handles on the lasso's box. A drag down on the tab no longer tilts the box. The bar on its right side still changes the width, the knob still settles on the quarter turns, and VoiceOver steps each handle on its own. Pictures, stickers and tape keep their one knob.

### Fixed

- A text box of one line keeps its size and its type when it is moved, turned or pinched, and its corner handle makes it smaller as well as larger. Before, any touch set small type back to about 19 pt and widened the box, which undid a size chosen in Text Style, and the box could not be made smaller. A drag past the smallest or largest type now stops there with the box's shape kept.
- The handles of a picture, a sticker, a text box, a link and a strip of tape stay on the page. One whose place is past the page's edge slides along its side of the box to the edge, and a text box's knob stands under the box where the bar over the first page would cover it. Before, a handle past the edge was cut off and could not be touched, so a text box grown as wide as the page could not be resized again.
- The New menu opens under New after the iPad is turned, or the sidebar is hidden or shown. Before, its card could open in the top-left corner of the screen, over the sidebar, and kept opening there. A menu or panel that is open when its button moves, as when the iPad is turned, now goes with the button.
- A button whose options or menu are opened with a click of a trackpad or mouse loses its highlight when they close, and keeps its place when you leave OwlLuna and come back. Before, the highlight stayed on the button, and after a visit to the Home Screen the button could be drawn in a corner: a pen at the start of the tool tray with its own slot left empty, the eraser's icon at the top left of the screen, or the notebook's title over the back button. It stayed that way until the tools were hidden and shown again.
- The launch animation plays through again when OwlLuna opens to the library. Since build 6 its tiles were sent off the moment the library was ready, so they flashed past or never showed.

## [1.0.0-build.7] - 2026-11-17

### Added

- Text boxes set formulas written in LaTeX: `$…$` or `\(…\)` within a line, and `$$…$$` or `\[…\]` set larger, with fractions, roots, sums, integrals, matrices and cases. The box shows the source while you type in it. A formula it can't read stays as typed, prices such as "$5 or $10" are left alone, and `\$` writes a dollar sign. VoiceOver reads a formula as it is said, such as "x squared" or "1 over 2", not as its source.
- Favourite notebooks stand first on each shelf in All notebooks, folders, tags and smart shelves, in the order chosen, with the rest after them. Search results, Favourites and Recently Deleted are as before.
- OwlLuna runs on the Mac, on macOS 26 or later. The app's bar is the top of the window, beside the traffic lights, and a right-click opens the menus a held tap opens on the iPad. The pointer draws from the start and the Apple Pencil's settings are left out. Messages and notes say Mac and point to System Settings, in English, French, German and Spanish.
- Ink the lasso has caught can be resized, stretched and turned. Its box has a tab on each corner that resizes it in proportion, a bar on each side that stretches it one way, and a knob that turns it, settling on the quarter turns. Lines grow and shrink with a resize and keep their thickness in a stretch. The Pencil and a finger both work the handles, each drag is one undo step, and VoiceOver steps them.
- A PDF that came with a table of contents has a Contents tab in the page navigator. Chapters fold, the one you are in is open and marked, and a tap goes to its page. Before, the contents were a flat list at the foot of the Outline tab.
- The eraser has a Highlighter Only switch. With it on, the eraser takes highlighter, whole strokes or part of one, and leaves the writing under it.
- Hold a finger on bare paper to paste a picture you copied, such as a screenshot. A card offers Paste Here, where you held, or the picture as a page of its own before or after that page. Copied ink pastes the same way. iPadOS asks to allow the paste when the picture was copied in another app. Before, a copied picture could only be pasted with ⌘V from a keyboard.
- Tap the page with two fingers to undo and with three to redo. Settings › Finger Gestures gives each another action, such as the eraser or the tool palette, or turns it off, and adds a one-finger double-tap on bare paper for when only the Pencil draws. A tap while the Pencil writes, or just after it lifts, is left alone. Pencil double-tap and squeeze can redo too.

### Changed

- A favourite notebook now has a red flag with a star sticking out of its pages, in place of the ribbon, which looked like a bookmark. List rows show the flag too.
- The fineliner can be set twice as fine, down to a hairline half a point wide. Widths under 1 show two decimals.
- The lasso keeps what it has caught while you scroll and zoom, and carries it to another page. Hold the ink near the top or the foot of the page and the pages scroll under it, or scroll and pinch with your other hand while you hold it. Tap what is caught for a card with Cut, Copy, Duplicate and Delete, and tap bare paper with the lasso to paste there. A tap elsewhere lets the ink go, and ⌘C, ⌘X, ⌘V, Delete and Escape work from a keyboard. Copied ink pastes into Notes and other apps as a drawing, and a drawing copied there pastes here as ink. Turn into Text and Make Flashcard stay in the bar. Before, a pinch lost the selection and ink dragged off its page disappeared.
- More in the editor is a short list: Find in Notebook, then Page, View, Select, Study, Present and Draw With, each opening its own card. Before, it was one list of about twenty rows.
- Export has its own button in the editor's bar, sorted into This Page and Whole Notebook. In a narrow pane and on an iPhone it is in More. Before, it was under the notebook's title.
- The page navigator's Outline tab is now Bookmarks, and lists bookmarked and tagged pages.
- A tap on the status bar no longer sends a notebook back to its first page. A tap meant for Undo or the title often landed there and lost your place. Settings › Finger Gestures › Tap Status Bar to Scroll to Top turns it back on.

### Fixed

- Highlighter no longer hazes what is under it on light paper. The print of a PDF, a picture or typed text stays as dark under a highlight as it was, on the page as in an exported PDF, and the highlight lies under the pens' ink while it is drawn.
- Two folders with the same name, such as ones made on two iPads, no longer swap places in the sidebar each time it redraws.
- Where only the Apple Pencil draws, one finger still scrolls the pages after the lasso has moved some writing. Before, it stopped until the notebook was closed and opened again.

## [1.0.0-build.6] - 2026-11-12

### Added

- Pages can be shown one at a time, turned with a swipe left or right, from ⋯ › Pages › One Page at a Time. Writing, find, select and the zoom window all work as before, and Continuous brings the scrolling stack back. The choice is kept for every notebook.
- A PDF can be shared to OwlLuna from Files or another app, dragged from Files onto the shelf, or dropped on OwlLuna's icon in the Dock. It comes in as Import PDF does, into the shelf on show, asking for a password if it has one and saying so if it can't be read. The original file is left where it was.
- Add Notebooks… puts notebooks you already have on a shelf. It is in the shelf's held menu in the sidebar, in New's choices while the shelf is on show, and on the shelf while it is empty. It lists the notebooks not on that shelf, those on no shelf first, and a search narrows them by title, tag or shelf. The ones you tick move together, and Undo puts them back.
- Move to Shelf, beside Tags… in the editor's ⋯ menu and in a tab's held menu, moves the open notebook onto any shelf or off them all.
- A notebook dragged over a shelf in the sidebar and held there opens that shelf, so it can be dropped among the notebooks on it. On a folded iPhone Duo a notebook can be dropped on a shelf's tab.

### Changed

- New in the library bar has a chevron beside it that opens its choices with a tap: New Notebook, Quick Note, Whiteboard, Import PDF and Scan Documents. A tap on New still starts a notebook and holding it still opens the same card. On a folded iPhone Duo the chevron sits under New. A bar too narrow for it, as on an iPhone, keeps the plain New button.
- Spine Colour shows each cloth's colour beside its name, with the shelf's own ticked.

### Fixed

- Backups saved in Files can be selected for restore even when their storage provider reports a generic file type. The contents are checked before anything is added to the library.
- A palm resting on the page no longer opens PencilKit's Select All and Insert Space menu over handwriting. The menu opens for one fingertip held still, and never for a wide touch, a second finger or the hand holding the Pencil.
- An empty shelf's two buttons stand one over the other when the screen is too narrow for both names, instead of cutting them short.

## [1.0.0-build.5] - 2026-11-02

### Added

- A password-protected PDF now opens with its password. Import it or insert it and OwlLuna asks for the password, again if it's wrong, or you can skip it. The notebook keeps the PDF without its lock, so it opens, exports and syncs like any other, and the password isn't kept.
- Importing a large PDF, or several, shows how far it has got at the foot of the shelf.
- OwlLuna runs on iPhone as well as iPad, with the same library and iCloud sync, so a notebook written on one opens on the other.
- On iPhone a finger draws and two fingers scroll and zoom, and the first time a finger writes a note says so. Once an Apple Pencil touches the pages, it works as on an iPad: only the Pencil draws, and Settings shows its choices.
- On iPhone the page sits right under the bar, and Add Page fills the room under the last page. The Continue Writing book spans the screen, and the list's sort tabs close up so no name breaks.
- On a folded iPhone Duo the library's places are tabs down the right-hand column, with New at the top and Settings at the foot. In the editor the same column holds back, Undo, Redo, the pens, Eraser, Lasso, Add and More, and the title and page count sit over the top of the page.
- On an iPhone wide enough, such as an unfolded Duo, the pages are listed beside the page.
- Messages and notes say iPhone on an iPhone, in English, French, German and Spanish.

### Fixed

- Scribble to Erase is now off by default, so drawing over ink does not unexpectedly erase it. It can be turned on in Settings › Apple Pencil; an existing saved choice is kept.
- Imported files now coordinate with their storage provider before being copied. Unreadable PDFs give a more specific explanation, and a PDF with an unreadable page is refused instead of imported with missing pages.
- Imported PDF highlights, annotations and filled forms now appear on the page and in exports. Web links and links to imported pages work in the notebook and exported PDFs.
- Importing several PDFs no longer stops at the first one that fails. The rest still come in, and one notice says which didn't and why.
- Deleting a folder can now be undone. Undo or ⌘Z brings it back in its place, with its colour and the notebooks and folders it held.
- Deleting a flashcard from a deck can now be undone. Undo brings it back in its place, with its schedule.
- With VoiceOver, swiping up or down on a selected picture, sticker or text box's Resize and rotate handle now makes it larger or smaller, in the same shape and on the page, and says its new size. A selected item also has actions to move it, rotate it, and bring it forward or send it back. Each step is one Undo.
- With a keyboard, the arrow keys nudge a selected item, or ink selected with Select Ink, a point at a time, or ten with Shift. Each press is one Undo, and the arrows still belong to a text box you're typing in. ⌘1, ⌘2 and ⌘3 take up the pen you last used, the eraser and the lasso, and are listed when you hold ⌘.
- With Reduce Motion on, going to another page, scrolling with the keyboard and Find's jumps cross-fade instead of sliding, and the whiteboard's fade uses the same short cross-fade.
- With VoiceOver, a flashcard made from study tape or handwriting now says the words in its clipping instead of only "A clipping from the page". On a tape card's question, the words under the tape are said as "blank". Cards made before keep the old words.
- VoiceOver names a pair of print inks in the app's language, so Spanish says "Verde azulado y Azul riso" rather than "and".
- The cloth and ink swatches in New Notebook and Change Cover, and the sidebar's arrow that folds a folder, are easier to tap. They look the same.
- The version line in Settings is one translated phrase, and a notebook tab being dragged has its type's name in French, German and Spanish too.

## [1.0.0-build.4] - 2026-10-28

### Added

- Take Photos: a camera button next to Add opens the camera straight away and keeps it open. Each photo goes onto the page with no step to check it, sized to how far you're zoomed in, and lined up in columns that carry on to a new page when one is full. Resize and rotate them afterwards. The volume buttons take a photo too, and you can pinch to zoom.

### Fixed

- Undo and Redo do nothing while presenting. After typing in a new text box, one Undo takes the box away and Redo brings it back with its words.
- A notebook you favourite, lock, tag, file or move to Recently Deleted just before opening it now keeps that change. Its first save could undo it.
- A box or triangle drawn and held round writing now straightens instead of selecting it. A loop that selects can be undone back to ink, and the Select Ink bar's Keep Circle keeps a round one as a circle.
- A held box or triangle whose end runs on past its start now straightens without a spike at that corner, and a rough loop is less often straightened into a box.
- Deleting a recording now asks first, and Undo brings it back with its name and transcript.
- The page no longer jumps to its top when the editor changes size. ⌘F, Select PDF Text and the tabs hiding leave it where it is, turning the iPad or resizing a window keeps what you were looking at in view, and dragging the divider between two notebooks is smoother.
- Study Them Anyway and Go Through Them All Again no longer send cards months away. A card answered before its day grows only from the days it has waited, so going over a deck again the same evening leaves it where it was.
- Missing a card on the same day you last answered it no longer counts as forgetting it, so going over a new deck several times doesn't make its waits grow more slowly later.
- Library search finds every word you type, in any order, even when a line ends between them. Put words in quotes to find them together. A notebook with more matching pages than are shown says how many more.
- Closing a study guide, changing what it is written from, or choosing Write It Again now stops the writing in progress. A very long notebook's summary is written from 24 pieces spread through it, and the progress bar moves while pages are read.
- A selected item, its grips and its corner handle now stay under your finger from where it touched down, instead of starting a little behind it.
- Find in Notebook works like library search: it finds every word you type, in any order, on the same page, and a quoted phrase even when a line ends between its words.

## [1.0.0-build.3] - 2026-10-21

### Added

- Text boxes can use a serif, monospaced or Fraunces typeface, with italic and underline.
- A text box can be a bulleted, numbered or checklist list. Tick a checklist line on the page.
- A text box can be highlighted in any of the highlighter's four colours.
- Crop a picture on the page. Reset Crop brings the whole picture back, and exports keep only the cropped part.
- Squeeze or stretch a picture from the grip on any side. The corner handle and a pinch still keep its proportions.
- Shapes in the tool tray (add it from Customise Tools): drag out a line, arrow, circle, rectangle or triangle in the pen's ink.
- Draw and hold turns a line with a hook or barbs at its tip into an arrow.
- Settings › Appearance: follow the iPad, or always Light or Dark.
- Settings › Input › Left-Handed moves the page ribbon, the zoom window's buttons and the panels beside the page to the left.
- Settings › Recently Deleted: empty it after 7, 30 or 90 days. Each iPad keeps its own setting.
- Settings › Pen Tray puts the tray back to the pens it started with.
- Settings › Recordings sets the language transcripts use. Each recording can still pick another.
- A list view for the library, switched from the library's bar, with sortable columns.
- The sort menu can reverse the order.
- Select several notebooks, or Select All, then favourite, tag, move, lock, export as PDFs or delete them together.
- Drag a notebook from the library into another app as a PDF. Locked notebooks and those in Recently Deleted stay behind.
- A notebook open on two iPads stays up to date. Writing is sent a few seconds after you stop, and the other iPad shows it in place if it has nothing unsaved. If both were written in, Keep Both saves the older as a conflicted copy straight away.
- Sync progress: a thread along the library's bar, "Not uploaded yet" under a cover until iCloud has it, and an upload count in Settings.
- Smart shelves and the tray's pens sync with iCloud. The later change wins.
- Scanned PDFs, slides saved as pictures, and pictures placed on a page are read for search, Find in Notebook, Spotlight and the study guide. Exported PDFs carry those words as selectable text.
- Select PDF Text and the snapping highlighter work on scanned PDFs and slides saved as pictures.
- Paper of your own: Add Paper… in the paper drawer or New Notebook takes the first page of a PDF, or a picture. It is kept under My Paper for every notebook, and syncs and is backed up with your stickers.
- Export options: pick the pages, keep or drop the paper, and choose Smaller File or Sharper Ink. Image exports ask which pages too.
- This Page as a PDF, in the editor's Export menu.
- Exported PDFs are searchable: handwriting and scanned words lie under the ink as selectable text. Searchable Handwriting turns it off.
- Export a notebook as plain text or Markdown, from the editor or the library.

### Changed

- iCloud sync is no longer experimental. It has been tested on real iCloud, on iPads signed in to one Apple Account.
- iCloud sync uses less space and data. It downloads only what changed, leaves uploaded pictures, PDFs and recordings in iCloud, compares files by content rather than date, and no longer waits a minute offline before sending.
- Dark Paper in Dark Mode is now Keep Paper Light, in Settings › Appearance. Exports always keep the page's own colours.
- The language picked in a recording's transcript is now for that recording only.
- A notebook made with a newer version of OwlLuna can now go into Recently Deleted and come back out.
- A notebook deleted for good on another iPad now goes into Recently Deleted here, unless it was in there already.
- On a Mac, fingers and the pointer draw from the start.
- A recording carries on when the iPad locks or you switch apps. In a locked notebook it still stops when the iPad locks.
- At the accessibility text sizes, the shelf becomes a list.
- Pen, fineliner and fountain pen are exported to PDF as vectors, so they stay sharp and usually take less space.

### Fixed

- iCloud sync no longer deletes many notebooks at once without asking. It holds them back: Keep restores them everywhere, Delete lets them go.
- Folder changes made on two iPads are settled one at a time, so a rename made offline is no longer lost.
- A folder list that can't be read, on the iPad or in iCloud, is never written over. The library says folders aren't syncing, and your folders stay as they were.
- Restoring a backup over a damaged folder list keeps the folders you had.
- A change made after syncing with an iPad whose clock runs fast now wins, as it should.
- A notebook reopened at launch, or when you return to the app, takes in writing from another iPad first. If that isn't ready yet, the editor says so and closing keeps both.
- Typing in a text box while zoomed in now wraps the lines where the page does.
- In the zoom window, Next Line on Cornell and Checklist paper now moves down by one rule, so writing stays on the lines.
- Today's events on a journal page are no longer replaced on a new day once you have edited them.
- A notebook you close no longer stays in memory until the app quits.
- A recording is kept if OwlLuna quits, crashes or runs out of battery before Stop. It appears the next time the notebook opens.
- If a recording stops without Stop, the editor says when and why.
- The first time a finger tries to draw when only the Pencil draws, a notice explains why, with a Let Fingers Draw button.
- A resting palm or thumb no longer spoils draw and hold.
- With two notebooks side by side, touching one makes it active, and Pencil double-tap or squeeze reaches only that one.
- With Appearance set to always Light or Dark, notebooks open at the right page and whiteboards are ready to write on.
- At the largest text sizes, the library's title is no longer cut off.
- In Dark Mode, selection grips and crop handles are easy to see.
- Highlighter in an exported PDF no longer hides the writing and printed words under it.
- Links in a partial export show the linked page's name instead of "Missing page", and bookmarks keep their page numbers.
- Ink added while a page opens (a shape or an undo) no longer stays half drawn or gets dropped when the iPad is short of memory.

## [1.0.0-build.2] - 2026-10-15

The first build for TestFlight testers. No accounts, no ads and no tracking.

### Added

#### Writing

- Apple Pencil handwriting with palm rejection, pressure and tilt.
- A tool tray with up to eight pens: pen, fineliner, fountain pen, calligraphy pen (iPadOS 26), pencil, highlighter, crayon and watercolour, each with its own colour, width and opacity. An eraser, a lasso and the shortcuts you choose sit beside them.
- Draw and hold: rest the pen at the end of a line or shape and it straightens.
- Pencil gestures: scribble over ink to erase it, loop round ink to select it, and choose what double-tap and squeeze do. An ink dish of your pens comes to the Pencil's tip.
- Select ink across pages and move it to another page.
- Handwriting to text, read on the iPad: turn selected ink into text, or have it set as type as you write. Translate it with Apple's translator.
- A zoom window for writing small and neat.
- Whiteboards: a page with no edges.
- Pinch to zoom up to 5×, with Fit Width and Fit Page.
- Undo and redo, including changes to pages.
- Hardware keyboard shortcuts.
- Draw with the Pencil only, or with a finger too.
- Focus mode, which puts the toolbar away.
- Notebook tabs, and two notebooks side by side in one window.

#### Presenting

- Present one page at a time, with a laser pointer.
- On a second screen, the audience sees the page while the iPad keeps the controls, your presenter notes, the next page and a timer.

#### Notebooks and paper

- Fourteen paper templates, nine paper colours and four page sizes.
- Change a page's paper and colour in place.
- New notebook starters, and Quick Note.
- A page navigator for jumping to, moving, adding, duplicating and deleting pages.
- Bookmarks, and links to another page, another notebook or a web address.

#### PDFs and pictures

- Import PDFs and write on them. Select a PDF's text to copy or highlight it, and a highlighter that snaps to a line of text.
- Insert photos as pages, and scan documents with the camera.
- Pictures, forty built-in stickers, and stickers of your own cut out of photos.
- Study tape that hides what is under it until you tap it.
- Typed text boxes, and today's events from your calendar.
- Export a notebook as a PDF, its pages as images, or a page as a time-lapse video.

#### Studying

- Flashcards made from study tape, from handwriting or by hand, with spaced repetition.
- A study guide written by Apple Intelligence on the iPad: the main points and practice questions.

#### Audio

- Record alongside a notebook, and replay the recording with your ink.
- Transcripts made on the iPad, never on a server.

#### Library

- Cloth, Print and first-page covers.
- A daily journal, with Today's page and On This Day.
- A This Week strip and a writing calendar, with no streaks or badges.
- Locked notebooks, opened with Face ID, Touch ID or the passcode.
- Folders inside folders, tags, smart shelves, favourites and sorting.
- Recently Deleted, emptied after 30 days.
- Search in handwriting, typed text, PDFs, scans and transcripts, Find in Notebook, and Spotlight.
- iCloud sync between your iPads. This is experimental: it has not yet run against real iCloud.
- Back up the whole library to one file, and restore it on this or another iPad.

#### Everywhere else

- English, Spanish, French and German. The translations have not yet been checked by native speakers.
- Home Screen and Lock Screen widgets, Control Center buttons, and Shortcuts and Siri.
- Runs on iPadOS 18 and later, and on Apple silicon Macs.

### Changed

- The app is now called OwlLuna. Notebooks and backups from before the rename still open.

[Unreleased]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.1-build.13...HEAD
[1.0.1-build.13]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.1-build.12...v1.0.1-build.13
[1.0.1-build.12]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0...v1.0.1-build.12
[1.0.0]: https://github.com/owaisazmal/OwlLuna/releases/tag/v1.0.0
[1.0.0-build.11]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.10...v1.0.0-build.11
[1.0.0-build.10]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.9...v1.0.0-build.10
[1.0.0-build.9]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.8...v1.0.0-build.9
[1.0.0-build.8]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.7...v1.0.0-build.8
[1.0.0-build.7]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.6...v1.0.0-build.7
[1.0.0-build.6]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.5...v1.0.0-build.6
[1.0.0-build.5]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.4...v1.0.0-build.5
[1.0.0-build.4]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.3...v1.0.0-build.4
[1.0.0-build.3]: https://github.com/owaisazmal/OwlLuna/compare/v1.0.0-build.2...v1.0.0-build.3
[1.0.0-build.2]: https://github.com/owaisazmal/OwlLuna/releases/tag/v1.0.0-build.2
