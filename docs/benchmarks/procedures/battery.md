# Battery use during a lecture

How many percentage points an hour of note-taking uses. Record the run as [manual-run.md](manual-run.md) says.

A run is the 60-minute routine below, once without and once with audio recording. Do each at least twice, on different days, and report every run.

## Before the first run

1. Build the notebook "Battery" in OwlLuna:
   - Write a full page on the default paper, about 150 strokes. ⋯ › Select Ink Across Pages, drag corner to corner, tap the ink, Duplicate, drag the copy over and tap Done. Repeat to about 600 strokes, then ⋯ › Page › Duplicate Page to 30 pages.
   - + › Insert PDF… a text PDF of at least 20 pages that you may share. Name it in `conditions`.
   - + › Page at End, five times.
2. Print or put on another screen a passage of plain text to copy, about 1,000 words. Use the same passage every run.
3. Turn off Optimised Battery Charging or any charge limit in Settings › Battery, so the iPad charges to 100%.

## Set up each run

1. Charge to 100%, then unplug. Start within 10 minutes.
2. Low Power Mode off. Close every other app from the app switcher.
3. Fix brightness with Auto-Brightness off (Settings › Accessibility › Display & Text Size) and the slider at 50%. True Tone and Night Shift as you like, but the same every run.
4. Write down the network (Wi-Fi, cellular or none), Bluetooth, and OwlLuna's Settings › iCloud › Sync with iCloud. Keep them the same for every run you compare.
5. Write down the room temperature. Keep the iPad off its charger and out of a heating case.
6. Set Auto-Lock to Never so the screen stays on. Open "Battery" on page 31, the first blank page.

Stay in "Battery" for the whole hour. Going back to the library stops a recording. Going to Settings to read the battery doesn't.

## The routine

Read the battery percentage in Settings › Battery at minute 0, then go straight back. Use a timer on another device.

| Minutes | Do |
| --- | --- |
| 0 | Write down the battery percentage. For the audio run, tap Record Audio. |
| 0–3 | Responsiveness check: film 20 strokes on page 32, as in [pencil-latency.md](pencil-latency.md). |
| 3–18 | Copy the passage onto the blank pages with the Pen, at a steady pace. Turn the page when it fills. |
| 18–23 | Flick from page 1 to page 30 and back, three times. |
| 23–26 | ⋯ › Find in Notebook… for five words you copied. It reads the handwriting as you search, so words just written are found. Step through the matches. |
| 26–41 | On the PDF pages, highlight two lines and write a margin note, then go to the next page. One page a minute. |
| 41–56 | Copy the passage again from where you stopped. |
| 56–59 | Responsiveness check again, 20 strokes on a fresh blank page. |
| 60 | Stop recording if on. Write down the battery percentage. |

If the iPad shows a warning or an app interrupts, write down the minute and what happened.

## CSV

Per run, one `value` row for the battery used and one `timing` row per filmed stroke. Points used = percentage at 0 minus percentage at 60.

| id | kind | unit |
| --- | --- | --- |
| `hour` | value | percentage points |
| `hour-recording` | value | percentage points |
| `latency-start` | timing | ms |
| `latency-end` | timing | ms |
| `latency-start-recording` | timing | ms |
| `latency-end-recording` | timing | ms |

Rows of one id share the same `conditions` apart from `run=1`, `run=2` and so on. Keep brightness, network and sync the same across runs. Put what changes from run to run, such as room temperature, in `note`.

```csv
area,id,name,kind,unit,value,ok,conditions,note
battery,hour,"Battery used, 60-minute routine",value,percentage points,9,,run=1; brightness=50%; network=Wi-Fi; sync=on; start=100%,room 21 C
battery,latency-start,"Tip contact to ink, minute 0",timing,ms,20.8,,run=1; camera=240 fps,
```

## Publish

Points used for each run and their median, with and without recording, and the number of runs. Brightness, network and sync settings, temperature and start charge. Median latency at the start and the end, and the change between them. The iPad shows whole percentages, so each reading is ±1 point.
