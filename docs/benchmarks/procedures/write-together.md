# Write Together

Pending. Write Together isn't built yet, so nothing has been measured. This is the procedure a run will follow once there is a working build. Names of buttons are left out until the feature has them.

Two people write in one notebook at the same time. The question is how quickly ink written on one iPad shows on the other, and whether every stroke arrives once. Record the run as [manual-run.md](manual-run.md) says.

## You need

- iPads A and B on the same build, each with an Apple Pencil, on different networks: for example A on home Wi-Fi and B on cellular or another building's Wi-Fi. Use test Apple Accounts.
- A camera that films both screens and a clock in one shot, at 60 fps or more. 240 fps if both fit.
- A speed test (download, upload, ping) on each iPad before each part.

## Set up

1. Make a notebook with five blank pages on A and share it with B for Write Together. Open it on both.
2. Write down the sync path the build uses (for example CloudKit alone, or a Cloudflare relay with CloudKit behind it).
3. Put both iPads in front of the camera with the clock.

## Part 1. Delivery each way

1. Start filming. On A, draw a short line on page 1 and lift. The timer starts on the frame where the Pencil leaves A's glass and stops on the first frame where the line shows on B.
2. Draw the next line once it arrives. Do at least 20 lines. One camera frame is the precision: 16.7 ms at 60 fps, 4.2 ms at 240 fps.
3. Repeat from B to A on page 2.
4. Then both write at once on page 3 for two minutes, each in their own half. Count the strokes each side drew from the video.

## Part 2. A dropped connection

1. Turn on Airplane Mode on A. Both write five strokes each on page 4.
2. Start filming and turn Airplane Mode off on A. The timer starts when the switch turns off and stops when both iPads show all ten strokes.
3. Do it 3 times. Then do it once with A offline for 10 minutes.

## Strokes kept

At the end of each part, on both iPads, count the strokes on each page against what was drawn. Erase three strokes on A and check none comes back on either iPad after a minute and after reopening the notebook. Any stroke missing, doubled, or back after it was erased is a failure.

## With a relay

If a Cloudflare relay is added, repeat the whole run with the relay and with CloudKit alone, on the same iPads, networks and day. Each path has its own ids, below.

## CSV

| id | kind | unit |
| --- | --- | --- |
| `a-to-b-cloudkit` | timing | ms |
| `b-to-a-cloudkit` | timing | ms |
| `reconnect-cloudkit` | timing | s |
| `strokes-kept-cloudkit` | check | |

For a relay, the same ids end in `-relay` instead. All rows of one id have the same `conditions`. `strokes-kept` is one row per page per iPad, with `note` saying how many strokes were missing, doubled or came back.

```csv
area,id,name,kind,unit,value,ok,conditions,note
write-together,a-to-b-cloudkit,"Pencil lift on A to ink on B",timing,ms,180,,path=CloudKit; camera=60 fps; a=Wi-Fi 300 Mbps; b=cellular 40 Mbps,
write-together,strokes-kept-cloudkit,"Strokes kept, page 3 on B",check,,,no,path=CloudKit,1 of 64 strokes doubled
```

## Publish

Median and 95th percentile each way with sample counts, reconnect times, and missing, doubled and returned strokes out of the total. The sync path and both networks beside every figure, and the relay and CloudKit-only results side by side if both were run. Until then the report says pending, with the reason above.
