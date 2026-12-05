# iCloud sync

How long notes written on one iPad take to show on another, and what both hold after they catch up. Record the run as [manual-run.md](manual-run.md) says.

Use a test Apple Account. These steps make, change and delete notebooks in iCloud, and anything on that account syncs with them.

## You need

- iPads A and B on the same OwlLuna build, signed in to the test account, iCloud Drive on, automatic date and time.
- A phone or camera that films both screens and a clock in one shot. A clock with tenths of a second on a laptop works. Film at 30 fps or more.
- Write down the network for each iPad: same or different Wi-Fi, or cellular. Use one setup for the whole run; to compare another, make a second run. Run a speed test (download, upload, ping) before you start.

Sync starts by itself. A notebook is sent a few seconds after you stop writing, changes made offline go up when the network is back, and the other iPad brings them in as soon as iCloud tells it files changed. It also syncs when OwlLuna comes to the front. So keep OwlLuna open and in front on both iPads, and don't tap Sync Now while timing.

## Set up

1. On both, Settings › iCloud › Sync with iCloud on. Sync Now on A, then B, until both say "Everything is up to date".
2. On A, make the notebook "Sync timing" with five blank pages. Wait until it shows on B.
3. Open "Sync timing" on both, side by side in front of the camera with the clock.

## Part 1. A to B, then B to A

1. Start filming. On A, write one short word on page 1 and lift the Pencil.
2. The timer starts on the frame where the Pencil leaves A's glass. It stops on the first frame where the word shows on B.
3. Wait until it has arrived, then write the next word. Do 10 words.
4. Repeat from B to A on page 2.

If a word hasn't shown after 5 minutes, write down 300 s and `ok=no`, then tap Sync Now on B and note what happened.

## Part 2. Offline, then reconnecting

1. Turn on Airplane Mode on A, with Wi-Fi off. Write a line on page 3 and make a new notebook "Made offline" with one word.
2. Wait 2 minutes. Check B has neither.
3. Start filming and turn Airplane Mode off. The timer starts when the switch turns off and stops when B shows both changes. If they haven't come after 5 minutes, write down 300 s and `ok=no`, then tap Sync Now on A, then B.
4. Do it 3 times, with a new line and a new notebook each time.

## Part 3. Both change before they catch up

1. Airplane Mode on both. On A write "A only" on page 4. On B write "B only" on page 4, a minute later.
2. Start filming. Airplane Mode off on A, then on B. The timer starts when B's switch turns off. It stops when both iPads show the same notebooks and pages. Same 5-minute limit as Part 2.
3. Do it 3 times. Each time, write down what you see: which version stays in "Sync timing", whether a conflicted copy appears, and what it holds.

## Final content

At the end, tap Sync Now on A, then B. On both, list every notebook, its page count and what is on pages 1 to 4 of "Sync timing" and its copies. Screenshot each page. Anything missing, doubled or different is a failure.

## CSV

| id | kind | unit |
| --- | --- | --- |
| `a-to-b` | timing | s |
| `b-to-a` | timing | s |
| `reconnect` | timing | s |
| `both-changed` | timing | s |
| `same-content` | check | |
| `overlap` | check | |

One row per word or attempt, all rows of one id with the same `conditions`. `same-content` is one row per notebook compared. `overlap` is one row per Part 3 attempt: `ok=yes` if no writing was lost, and `note` says how it was resolved either way.

```csv
area,id,name,kind,unit,value,ok,conditions,note
icloud-sync,a-to-b,"Pencil lift on A to ink on B",timing,s,6.4,,network=same Wi-Fi; down=310 Mbps; up=40 Mbps; ping=12 ms,
icloud-sync,overlap,"Both changed offline, writing kept",check,,,yes,network=same Wi-Fi,"B's version kept, A's in Sync timing (conflicted copy)"
```

## Publish

Median and slowest time each way, sample counts, and the network for each. Time to catch up after reconnecting and after both changed. The final content of both iPads, with every difference. How overlapping edits were resolved, in a sentence each.
