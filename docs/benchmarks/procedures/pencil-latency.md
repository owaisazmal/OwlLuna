# Apple Pencil responsiveness

How long from the Pencil tip touching the glass to ink on the screen. Record the run as [manual-run.md](manual-run.md) says.

## You need

- An iPad and an Apple Pencil. Write down both models and the display's refresh rate (120 Hz for ProMotion, otherwise 60 Hz).
- A camera that films at 240 fps, on a tripod. On an iPhone: Settings › Camera › Record Slo-mo › 1080p at 240 fps.
- A Mac with QuickTime Player, or any video editor that steps one frame at a time.

## Set up

1. Charge the iPad above 50% and turn Low Power Mode off. On ProMotion iPads, turn off Settings › Accessibility › Motion › Limit Frame Rate.
2. Close other apps. Set brightness to about 75% so the ink stands out.
3. In OwlLuna pick the Pen, black, at its default width. Turn Handwriting to Text off and don't record audio.
4. Make the three pages:
   - Blank: a new notebook on the default paper.
   - Dense: write a full page, about 150 strokes. ⋯ › Select Ink Across Pages, drag corner to corner, tap the ink, Duplicate, drag the copy over and tap Done. Repeat to about 600 strokes, then ⋯ › Page › Duplicate Page to 30 pages. Measure on page 15, writing in a gap between lines.
   - Annotated PDF: in the library's New menu, Import PDF… a text PDF you may share (name it in `conditions`). On page 2, highlight five lines and write a few words in the margin. Measure on that page.
5. In Apple Notes on the same iPad, open a new note and pick its pen, black.
6. Put the camera close, at about 45°, so the tip, its reflection in the glass and the ink are all in the frame. Lock focus and exposure. A matte screen protector hides the reflection; take it off or say so in `conditions`.

## Run

For each of the four pages, film at least 20 strokes, 40 if you can:

1. Hold the tip about 1 cm above the glass, then touch down and draw a quick line about 2 cm long.
2. Lift, move to a clear spot and repeat. Leave a second between strokes.

Use one clip per page so the condition is clear. Keep the clips.

## Count frames

1. Open a clip in QuickTime Player and check its frame rate in Window › Show Movie Inspector. Write it down.
2. Step with the arrow keys. The timer starts on the first frame where the tip meets its reflection. It stops on the first frame where any ink shows at the tip.
3. Latency in ms = frames between the two × 1000 ÷ camera frame rate.
4. Count each stroke once. If the contact or the ink is hidden, drop the stroke and say so in the run's notes.

One camera frame is the precision: about 4.2 ms at 240 fps, so every reading is ±4.2 ms. Readings also come in steps of the display's refresh (8.3 ms at 120 Hz, 16.7 ms at 60 Hz). Don't publish a difference smaller than one camera frame.

## CSV

One row per stroke, `kind` `timing`, `unit` `ms`. Use these ids:

| id | name |
| --- | --- |
| `blank-owlluna` | Tip contact to ink, blank page |
| `dense-owlluna` | Tip contact to ink, page of about 600 strokes |
| `pdf-owlluna` | Tip contact to ink, annotated PDF page |
| `blank-notes` | Tip contact to ink, Apple Notes, blank note |

Every row of one id has the same `conditions`.

```csv
area,id,name,kind,unit,value,ok,conditions,note
pencil-latency,blank-owlluna,"Tip contact to ink, blank page",timing,ms,20.8,,camera=240 fps; brightness=75%; pen=Pen,
pencil-latency,dense-owlluna,"Tip contact to ink, page of about 600 strokes",timing,ms,25.0,,camera=240 fps; brightness=75%; strokes=600; pages=30,
```

## Publish

For each page: median and 95th percentile, range and sample count, beside Apple Notes on the same iPad. With 20 strokes the 95th percentile is about the second slowest, so treat it as rough. Name the iPad, Pencil, display refresh rate and camera frame rate, and say the result is for that iPad, not every iPad.
