# Whiteboard navigation

Does a large whiteboard keep up when you pan and zoom between things far apart, and is everything still there when you come back? Bench class: `OwlLunaTests/Bench/WhiteboardBench.swift`.

## The board

One notebook holding one whiteboard, a 40,000 pt square of dotted paper, opened in an editor in an 834 × 1194 pt window. On it:

- 1,800 strokes of generated handwriting in six groups of 300, centred on (20,000, 20,000), (26,000, 20,000) and the four points 8,000 pt in from each corner;
- four pictures, 1600 × 1200 JPEGs shown at 480 × 360 pt, below three of the groups and 6,000 pt left of the start.

## The route

It starts at (20,000, 20,000) at 1× and pinches in to 2.5× and back four times. Then three rounds of:

1. pan 6,000 pt right at 1×, pinch out to 0.15× (the smallest a board goes);
2. pan 17,000 pt to the far corner, pinch in to 5×, out to 1× and to 0.15×;
3. pan back to the start and pinch in to 1×.

A pan moves the scroll 3,000 screen points a second, one step every 1/60 s. A pinch sets the zoom in 36 steps over 0.6 s about the middle of the screen, then ends the way UIKit ends one, which lays the board out again at the new scale.

## Timers

- `longest-block-pan`, `longest-block-zoom`: the longest gap between ticks of a 2 ms main-thread timer in each pan, or each pinch and the 3.5 s after it. A gap is time the app could not answer a touch. The bench's own snapshots are left out of the gaps, and it compares them only after the figure is taken.
- `zoom-end-sync`: how long the end of a pinch holds the main thread.
- `ink-sharp-after-zoom-in`, `-out`: from the end of a pinch until the ink is drawn at the new scale. Until then PencilKit shows its old tiles, scaled. The bench renders the canvas's layers in a 160 pt square in the middle of the screen every frame for 3 s, and once more 0.5 s later. The ink is sharp from the first frame after which every frame matches that last one: fewer changed pixels (brightness off by over 15%) than 5% of the ink pixels. PencilKit's `canvasViewDidFinishRendering` is not called after a zoom, so it can't be used.

## Checks

- `ink-drawn-at-stops`: after every pinch, and back at the start, the canvas's layers are compared with PencilKit's own picture of the strokes in view (`PKDrawing.image`) in 8-pixel blocks. A stop fails when over 10% of the blocks that should hold ink have none in or beside them.
- `ink-sharp-timed`: each pinch could be timed, with ink in the middle of the screen settling within 3 s.
- `returned-to-start`: after each round the middle of the screen is within 2 pt of the start, at 1×.
- `ink-in-place`: every stroke, in the document and on the canvas, has its saved points and date.
- `pictures-in-place`: each picture has a view at its saved centre and size within 1 pt, and those near the start are drawn.
- `screen-matches-start`: a snapshot of the editor differs from the one before the first round in under 0.5% of its pixels.

## Run it

```bash
python3 Scripts/benchmarks/run.py <destination> --only whiteboard
```

Or with xcodebuild:

```bash
TEST_RUNNER_OWLLUNA_BENCH=1 NSUnbufferedIO=YES xcodebuild test -project OwlLuna.xcodeproj -scheme OwlLuna -destination 'id=<UDID>' -parallel-testing-enabled NO -only-testing:OwlLunaTests/WhiteboardBench
```

`<destination>` is any iPad that Xcode lists, by name or UDID; xcodebuild wants it written as `id=<UDID>`. It takes about 2 min 45 s.

## Found while building it

The first runs found the ink at the far corner blank after a pinch out, and from the second round the start too, though every stroke was still in the document. Pans and pinches made with touches, through UIKit's gesture recognisers, did the same, so it was OwlLuna's. When a pinch ends, the board is laid out again at the new scale, and its canvas took the new zoom while still as large as the pinch had made it. PencilKit tiles what a canvas shows at its old scale until the canvas is laid out, so it tiled the whole board, about 20,000 tiles, and drew nothing new until it had worked through them. Since 2026-12-05 `PageCanvasView.place` shrinks the canvas before changing its zoom and lays it out straight after, and `WhiteboardEditorTests` checks it. Earlier runs show the fault in `ink-drawn-at-stops` and `screen-matches-start`.

Until 2026-12-05 `longest-block-zoom` was 2 to 3 s for most pinches. That was the bench, not the app: it compared about 115 snapshots on the main thread inside the measured window. Runs before then overstate it.

Pinches made with touches showed a real block, though: a pinch out of about 10× on this board held the main thread for up to half a second near its end. While a pinch goes on, the board's canvas grows with what shows, and PencilKit tiled all of it at the scale the pinch began at, over 11,000 tile layers per canvas, nearly all over empty paper. Since 2026-12-05 a pinched canvas covers only the strokes in view, and the empty highlighter canvas covers nothing. `WhiteboardEditorTests` checks it.

The three-repeat run of 2026-12-06 showed that `ink-sharp-after-zoom-out` was hiding a slow case: every pinch out from 5× to 1× took 0.3 to 0.4 s, with the ink faint and broken until then. Each time the pinched canvas grew, PencilKit was left with more tiles at the old scale, and once the pinch ended it cleared them 32 at a time before drawing any at the new one. Since then a pinch out grows the canvas in steps of 512 points, so it takes about 70 ms. The figure's median sits between zoom-outs of about 30 ms and about 55 ms, so it moves from run to run; look at the range too.

## Limits

- Pans and pinches are driven from code, so no gesture recogniser or deceleration runs. Check how it feels with a finger, and use Instruments' Animation Hitches template for hitches the timer can't see.
- The route's biggest pinch is 6.7×. Bigger ones cost more where the board has ink across what they show.
- Render times depend on the GPU. Compare runs only on the same iPad model.
- The snapshots draw the layers on the CPU; what the screen shows is checked once per stop, not every frame.
