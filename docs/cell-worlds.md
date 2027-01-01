# Placed worlds

A world has a small directory and a separate stream of placement pages.
A game can keep ground heights available, ask for the pages needed around
each player and change a story, season or time-of-day layer without touching
a file during a frame. This is the cell owner for [#273](https://github.com/notakshayp/rakt/issues/273).
The [placement reader](#reading-placement-files-during-play) runs on a separate task.

## Budget set before implementation

The first target is a MacBook Air. Measure the owner on one CPU core, with
a goal of 1 ms at the 95th percentile for planning and accepting replies.
That time is a measurement to make on a physical Mac. The portable gates
are fixed work and memory limits.

- A square 8,000 m world, 80 × 80 cells and 1,000,000 explicit placements.
  Two players cross it, walking and flying.
- At most 96 live or reserved pages of 256 placements each. The directory,
  placement storage, planning lists, 4,096 edits and read buffers must fit a
  4 MiB data budget for this world. Account separately for the complete pack
  held by the test reader, the control, the pictures and startup work.
- At most eight reads and 65,536 bytes outstanding in all, including cancelled
  reads until the reader gives them back. No more than eight new requests or
  eight page completions in a frame.
- Each of up to eight players can ask for nine adjacent cells including the
  centre, one predicted cell and four linked destinations. At most 112 such
  requests need ranking. A cell can touch at most nine owners. No sweep over
  all placements or the directory during a frame.

## Limits

- At most 65,536 cells. A square cell is 1–1,000 metres wide. The full
  index must also fit the chosen byte allowance. It can exceed 4 MiB
  for a larger map. Sixteen independent layer bits are available.
- An asset ID is a positive 32-bit integer. A placement is local to its
  cell, with yaw from 0 through 359,999 thousandths of a degree and a
  horizontal radius no greater than one cell width. Edits change a value
  or mark a placement removed. Moving it to a new cell requires a recook.
- Players have distinct, nonzero IDs. A tick can be at most 10¹². All
  player inputs must be finite. Each velocity component has magnitude at
  most 10,000 m/s. Look-ahead ranges from zero through ten seconds. The
  horizontal look vector length must be between 0.000001 and 10,000.
  Radius zero selects only the centre, prediction and links. Radius one
  also asks for the eight neighbours.
- Choose 1–96 page slots, 1–8 reads and 0–4,096 edits. Provision at least
  nine slots per player, capped at the total number of cells. This ensures
  even eight simultaneous centres with diagonal dependencies fit before
  any lower priority request. Delayed pages can keep a cell unready.
  The game decides how to present missing detail. It must still drain
  workers that fail or are cancelled.
- The game supplies assets, motion and its response to collision and
  sound keys. A single bootstrap height cannot describe caves, mesh
  collision or a walkable bridge. Asset decoding, far stand-ins, the disk
  reader in [#275](https://github.com/notakshayp/rakt/issues/275) and
  live GPU rendering are separate work. No MacBook Air or physical GPU
  measurement was made here.

## Try the game

Run these commands at the repository root with Blood 0.0.19. The new
consumer uses only the exported engine, the existing checked-in Noto Sans
subset and its own game data.

```sh
mkdir -p out
root="$(mktemp -d)"
cp -R examples/consumer/. "$root/"
tar -cf - LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood run cellcheck.main --release
```

The [game package](../examples/consumer/cellcheck/main.blood) compiles
`prism-results/cells/forest.rkw` and `forest.pages`, reads and verifies them,
then gives the frame loop only the in-memory pack. The loop does not have
the filesystem capability. It can return before **any** worker answers.
The game writes and reads back `forest.save` after the route. The last
step produces these game-only 1280 × 720 stills.

| Autumn sun | Winter dusk |
| --- | --- |
| ![Autumn flight with the bridge closed](evidence/cells-autumn.png) | ![The same flight with snow, a new bridge and lit windows](evidence/cells-winter.png) |

Both shots use frame 128 of the same short camera path, world key 273,
the same two players and the same catalogue. The second shot enables the
story bridge and its linked destination, seasonal details, snow, lamps
and ambient sound references. Each map centres on one traveller. The
colours show why a cell is needed, with pending pages in white. The counter
includes all active placements for both players, including those behind the
camera. The mountains are a procedural backdrop. The film is silent.

The [shared check](../bench/cell_world.blood) reads two regular files of
at most 4 MiB each. Both must decode to opaque 1280 × 720 images. The
landscape between rows 128 and 527 inclusive must contain more than one
colour in each picture, and at least one of those pixels must change.
Changing only the season label, the minimaps or the PNG encoding fails
the check. Decoding and comparison take place outside the timed route.

The Linux run changed 903,640 of 921,600 pixels in the full image and
511,998 of 512,000 pixels in the landscape strip. The two captures
repeated byte for byte after the boundary fix. The check rejected
an identical image with a different PNG text chunk, a truncated file,
a one-pixel image and two files with plausible but damaged headers.

[Watch the ten-second film](evidence/cells.mp4) rendered on the CPU
offline. To repeat the two five-second
passes at 24 fps, run the following in the exported workspace. Each starts
at path frame 68. Frame 60 of the first pass and frame 180 of the complete
sequence must match the two stills before video encoding.

```sh
blood run cellcheck.main --release -- --film
cd prism-results/cells
cmp autumn.png frame-60.png
cmp winter.png frame-180.png
ffmpeg -framerate 24 -i frame-%d.png -an -c:v libx264 -pix_fmt yuv420p -crf 23 -maxrate 5500k -bufsize 5500k -movflags +faststart cells.mp4
```

Use `--stills` to draw only the pair. Use `--untimed` to run the checks
with every clock sample disabled. Playback rate does not measure rendering
speed. Noto Sans remains under the
[existing SIL Open Font License](../examples/consumer/prism/type/LICENSE.md).
All other scenery here is drawn by the game from its own data.

## Build and open a world

1. Give [`rakt.partition.Grid`](../engine/partition_file.blood) a nonzero
   key, positive width and height in cells, edge length in millimetres and
   a mask of available layers. X and Z start at zero. Grid cells are row
   major, with X varying fastest. The near edge belongs to a cell and its
   far edge belongs to the next cell.
2. Call `append` once for each cell, including empty ones, in ascending
   order. Pass a mutable byte buffer, the grid, cell index, `Parts` and
   up to 256 `Thing` records. A failed call appends nothing. Each record's
   index in the list is its stable local identity. A thing belongs to
   exactly one cell. Set its radius to cover the entire horizontal
   footprint, including the reach of a rotated mesh.
3. `Parts` carries the ground, collision and route asset keys, an always
   available floor height, plus lamp and sound keys. The keys name **game
   assets**. The directory need not embed a second copy of their geometry,
   navigation mesh or samples. Set the optional lamp or sound key to zero
   to omit it. `ambient` gates both by layer. The game names and interprets
   the bits. This example uses 1 for the story, 2 for winter and 4 for
   night. A record, ambient pair or directed link requires every set bit.
4. Finish building the pack, then call
   `directory(grid, pages.view_of(), links.view_of(), pack.view_of())`.
   Keep the same world key, grid dimensions, cell width and layer mask for
   every `append` and for `directory`. Changing any of them requires
   rebuilding the pages. The writer checks each page against the final
   pack before emitting a directory. A stale page, short pack, extra
   byte or mismatched coverage mask rejects the entire operation.
   Links are unique, non-recursive and ordered by source,
   then destination. Four directed links can leave a cell. Add an explicit
   reverse link for two-way travel. Changing cell contents, order or links
   changes the identity used for the edit file.
5. Publish the matching directory and pack together. `open` checks
   the directory, totals and allocation against `Limits` before building
   the index. Call `audit` on a newly imported pair before its first
   frame. It decodes every page, recomputes every overhang and checks the
   exact pack length. A directory-only open is safe for a pair already
   audited and kept unchanged. Individual replies can check only the
   pages that the directory requested.

### Why the grid matters

Consider a tree centred 900 mm from the west edge, with a 200 mm radius.
In a 2,000 mm cell its footprint stays inside. In a 1,000 mm cell it
reaches 100 mm into the next cell. The placement bytes and checksum are
identical. The old writer accepted a page built on the wider grid under
the narrower grid's header. That let the eastern cell appear ready
without the tree. The checked writer refuses this pairing. When both
pages use 1,000 mm cells, the eastern cell waits for the western page
and shows the tree even when the western cell itself is inactive.

The focused tests also change only the last page's grid, a placement
value or an overhang. Another test delivers a cancelled request after
the same cell has a new resident page. Neither a late reply nor a
duplicate reply can undo edits or release the new slot.

Run the focused checks from the root. The release run on Linux x86-64
used Blood 0.0.19 with cached test verdicts disabled.

```sh
BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release -k 'placed world'
```

```text
ok listed=0 picked=36 executed=36 passed=36 failed=0 skipped=0 refused=0
```

## One frame

The [owner](../engine/partition.blood) receives one to eight player
positions in metres, velocities in metres per second and horizontal
view directions. Supply an empty list to retire everything.

For a grid with 1,001 mm cells, an X coordinate of 1.001 m belongs to
column 1. A player at (1.001, 2.002) m on a four-column map belongs to
cell 9. Moving east at 1.001 m/s predicts cell 10 one second later.
The previous calculation multiplied those metres by 1,000 and rounded
both coordinates down into cell 4.

Use `cell` for the same lookup as `advance` and `ground`. Boundaries
are the integer millimetre offsets divided by 1,000 once in `f64`.
Compare against them in metres. A point one representable value below
an edge still belongs to the previous cell. Each axis includes zero
and excludes the far edge. Negative, infinite and NaN coordinates are
invalid. A rejected player leaves the tick and selection unchanged.

Run `blood test -k 'placed world'` at the root to check the lookup and
picture controls. The tests cover all 65,536 positive boundaries on a
maximum-length axis for widths of 1,000, 1,001, 1,122, 999,999 and
1,000,000 mm. Each boundary has three probes, one on the edge and one
at the adjacent representable value on each side.

1. Poll ready completions and call `answer` for each with its original
   `Read` handle and exactly the requested slice of pack bytes. Pass an
   empty slice for a failed or cancelled job. Even a cancelled job must
   answer once. The owner never waits for a missing reply. A failed page
   gets one retry at its original priority. Further failures join the
   [deferred queue](#when-a-page-fails-twice). This keeps a permanently
   broken page from taking every turn while fresh pages are waiting.
2. Call `advance` with a strictly increasing positive tick, the players
   and the active layer mask. It validates all inputs before changing
   demand. A player's current cell ranks first. The cell reached using
   velocity times look-ahead ranks next, then neighbours in the forward
   half-plane, enabled links and the remaining neighbours. Ties use
   ascending cell ID then player ID. The union is independent of player
   order.
3. Pass each new descriptor from `reads` to a worker. Copy the descriptor
   before the next owner mutation. The worker only needs the pack name,
   offset and size. `revoked` lets the game stop unnecessary work. Stale,
   duplicate and forged handles cannot free a different reservation.
   A cancelled read retains its byte allowance and slot until answered.
   Drain all pending jobs before disposing of a world or reusing its
   reader for another session.
4. `selected` explains direct demand. Each row identifies the cell,
   player, reason, originating cell and readiness. Each direct cell also
   needs every neighbouring owner whose footprint reaches it. The whole
   group must fit or the lower-priority request is denied. The group
   becomes visible only once every member is resident. The direct cell
   stays hidden while a required neighbour is missing.
5. Use `resources` on active cells. `ground` gives the registered bootstrap
   floor even if a page failed. For placements, iterate `owners` once
   and query `thing` from zero up to `count`. This exposes each object
   once. An owner serving only a neighbouring cell reveals just the
   objects crossing into a ready cell. `Across` explains that extra read.
   Changing layers does not renumber placements or force a page reload.

### Reading placement files during play

Use the [file reader](../engine/partition_io.blood) with a newly opened
world. `reader_bytes` includes the owner's existing reply allowance,
the two channel rings, descriptors, free list, receipt list and header
allowance. `reader` refuses a world with outstanding requests or too
little budget. Use one reader, one desk and one directory for a session.

1. Reserve a receipt list for `Limits.reads` items. Open the pack with
   `ReadNonBlockNoFollow` before starting the game. Keep the descriptor
   valid through worker shutdown.
2. Launch `worker(desk,file)` on a background task. Multiple workers may
   share the file because each read uses an explicit offset. To choose a
   replacement file on retry, use `take`, `request` and `deliver` on the
   worker as in [the game](../examples/consumer/cellcheck/disk.blood).
3. Each frame, empty the previous receipt list and call `collect`,
   `advance` and `post` in that order. Process `Accepted`, `Damaged` and
   `Late` receipts once each. These calls have no filesystem effect.
   Each read borrows one of at most eight preallocated 8 KiB buffers,
   charged through collection even if the player has moved away. The
   worker checks file type and size and returns a whole page or no bytes.
   The owner still checks the ticket, hash, every field and the footprint.
4. After the last frame advance with no players, close the desk, join
   the workers, collect remaining replies and release the desk. Keep
   shutdown, the edit journal and reference replay outside game updates.

Run these commands after [exporting the consumer](#try-the-game).
The first two commands prepare their own files. The last uses the existing
directory and pack and requires Linux.

```sh
blood run cellcheck.main --release -- --files
blood run cellcheck.main --release -- --files-late-home
blood run cellpressure.main --release
```

The 4,016 samples keep the same two-player route, one simulated second
per sample. A millisecond of pacing follows every update irrespective
of outstanding work. The game holds the first eight reads for eight
frames, sends the first two requests for cell 3,200 to a short descriptor
and slows every 37th read by 3 ms. A second task reads 8,000 bytes for
each frame from a different file. It must cover at least 32,000,000
bytes and make progress in all four quarters. It can catch up without
holding the owner back. Its 8,000-byte buffer is separate from the world's
65,536-byte cap.

The game records which tickets finished on each frame. After shutdown,
[the reference](../examples/consumer/cellcheck/disk_replay.blood) reads
the full pack into memory, checks every page and replays those receipts
in reverse order within each frame with the players reversed. It checks
the selection, owners, read order, all 15,532,636 placement queries,
the final counters and the 96-byte journal. Both edits must survive
return and restart. Actual completion times vary, so compare the recorded
run to its own replay. The original simulated result remains fixed.

The Linux check requests [file-local cache advice](https://man7.org/linux/man-pages/man2/posix_fadvise.2.html)
after flushing just the two 32,000,000-byte packs. It measures the change
in the process [storage read counter](https://man7.org/linux/man-pages/man5/proc_pid_io.5.html)
from starting the file session through worker shutdown, before replay.
The counter includes both streams and may include metadata, faults and
readahead. The storage row skips if advice or accounting is unavailable
or fewer than 32,000,000 bytes are observed. The portable game check
still runs. A storage counter cannot identify physical host media or
attribute transfers to individual files.

### Edits before the first delivery

Frame numbers in the file report start at one. On frame 21 the player
changes tree zero to value 777 and removes tree one. The simulated reader
must already show both edits on that frame. The file reader can still be
catching up. While the home page is pending, neither tree may appear.

The `--files-late-home` control holds the first successful home reply on
the worker until the owner finishes frame 22. Both damaged replies still
run. Expect `edits.hidden` of at least two updates. On the first active
frame, `edits.first` must equal the later of frame 21 and `first_home`.
The player must see both changes before leaving and on the first active
frame back, `edits.reentry` between 4,001 and 4,016. The live run and
reverse-order replay check and agree on these observations. Restarting
from the journal has to recover both changes again.

### Measured file runs

Blood 0.0.19 release on a Linux x86-64 AMD EPYC 7763 guest, 32 GiB
overlay volume. The four-CPU runs used one page worker, one competing
reader and one owner. Times include collecting and checking replies,
advancing, applying edits and submitting work. They exclude pacing,
startup, shutdown, recording decisions and replay.

| Available CPUs | Storage bytes | Requested | Late | Owner p50 µs | p95 µs | p99 µs | Worst ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4 | 43,327,488 | 8,187 | 165 | 15.589 | 83.647 | 218.568 | 3.272 |
| 4 | 47,198,208 | 8,199 | 195 | 14.998 | 75.271 | 366.312 | 4.298 |
| 4 | 47,198,208 | 8,197 | 184 | 14.607 | 59.862 | 199.662 | 1.707 |
| 1 | 43,327,488 | 8,199 | 186 | 8.937 | 53.460 | 210.152 | 23.298 |

Each run delivered 32,128,000 competing bytes. The owner and reader
accounted for 2,952,824 bytes against a 2,957,504-byte reservation.
The verification batches and timing samples used another 321,352
bytes of elements. The frame loop reported zero heap allocations.
The longest update on one CPU exceeded a 60 Hz frame. The p95 goal
held in these Linux samples. Physical storage and MacBook Air timings
remain unverified.

### When two players share a reader

If the available reads or slots cannot cover every current centre, pages
that have waited longer go first. This includes the neighbouring pages
needed for a crossing. A page keeps its place through one failed read.
Leaving the group of current centres and their dependencies loses that
place. With enough capacity the normal read order among healthy pages
is unchanged. The
`selected` and `owners` lists always keep their original priority order.

The native tests give two players one reader. One player alternates
between cells 0 and 2 while the other waits in cell 3. Previously the
reader kept serving the moving player. With one-tick replies, cell 3 is
active on tick 3. With two-tick replies the first read is cancelled and
returns late. Cell 3 is active on tick 5. The result holds in either
player order. Another test checks that cell 3 and its crossing object
appear together even when the object belongs to cell 2.

### When a page fails twice

A moving player can keep a reader busy indefinitely. With one reader,
a second player whose page failed twice could be left waiting even
after the data became readable again.

Every eighth issued request gives a deferred page a turn. Requests
8, 24, 40 and so on first consider the oldest eligible page needed for a
player’s current cell, including objects crossing into it. If there is
none, the oldest eligible page of any kind gets the turn. Requests 16,
32, 48 and so on always take the oldest eligible page of any kind.
Fresh requests still have priority on the other seven turns.
Unused capacity goes immediately to the oldest retry. This counts requests across
frames and within a batch, so missed ticks cannot skip a turn. The
owner scans at most the 96 admitted pages to find a retry and adds no
per-page storage. It skips the scheduled scan until there have been two
failed replies in the world.

A page must still be wanted and have no pending read to take a turn.
Once issued, it goes behind older attempts even if its player leaves and
the request is cancelled. This bounds how frequently the queue gets
service. It cannot guarantee a delivery time or repair a damaged page.
A worker that never replies can still exhaust a single-reader budget.

For a fixed set of D continuously eligible deferred pages, every page
gets a turn in at most 16 × D dispatches. With only centre pages or only
optional pages the bound is 8 × D. Player movement can bring back older
failures from outside the current set. In that case, a continuously
eligible page can be overtaken on unrestricted turns at most once by
each other page in the world. The conservative bound is 16 times the
world’s cell count. These bounds count requests, not frames.

In the [standalone consumer](../examples/consumer/cellcheck/retry.blood),
a camp lamp in cell 3 needs a read. The first two replies fail. A flyer
then alternates between cells 0 and 2. Both player orders must agree.
Run this from the exported consumer with Blood 0.0.19.

```sh
blood run cellcheck.main --release -- --retry
```

| Linux CPU, one simulated reader | Read 1–2 | Read 3–7 | Read 8 | Read 9–16 | Camp first visible |
| --- | --- | --- | --- | --- | --- |
| Previous owner | 3, 3 | 0, 2, 0, 2, 0 | 2 | 0, 2, 0, 2, 0, 2, 0, 2 | Still waiting at tick 16 |
| Bounded retries | 3, 3 | 0, 2, 0, 2, 0 | 3 | 0, 2, 0, 2, 0, 2, 0, 2 | Tick 9 |

The entries are cell numbers. The [previous owner](https://github.com/notakshayp/rakt/blob/ab75144996bdb5b430288f245bd0ffd04244ba21/engine/partition.blood)
is the only file replaced for the control, in the exported kit. That
run exits 1 with `visible_at` set to zero. The fixed run exits 0 and prints

```json
{"served":[3,3,0,2,0,2,0,3,0,2,0,2,0,2,0,2],"visible_at":9,"failed":2,"flyer_reads":13}
```

The separate million-placement run below keeps its original digest,
memory budget and allocation counts. Both checks use simulated reads.
Physical disk and MacBook Air measurements remain open.

### Recovering a crossing before optional scenery

Run `blood run cellcheck.main --release -- --crossing` in the exported
consumer. A player leaves cell 2 after two failed reads. The player now
stands in cell 5 and predicts a return to cell 2. A tree in cell 4
reaches across the boundary into cell 5. The tree’s page also fails twice.
From tick 6 a flyer alternates between cells 0 and 1. A single simulated
reader serves both players.

| Linux CPU · Blood 0.0.19 | Request 8 | Request 16 | Current cell and tree visible | Predicted cell visible |
| --- | --- | --- | --- | --- |
| Oldest only · 31be369 | 2 | 4 | Tick 17 | Tick 9 |
| Alternating priority | 4 | 2 | Tick 9 | Tick 17 |

The baseline used the same game with only `engine/partition.blood`
from 31be369. The shared benchmark checks all 17 requests and both
visibility ticks. The focused test also fails the crossing again on
request 8. The prediction still receives request 16 and the crossing
recovers on request 24. Neither case changes the read or memory budget.

### Saving changes

`change` addresses an item by cell and local index. It stores a new signed
game value and a removal flag. The [journal](../engine/partition_edits.blood)
keeps one edit per identity, replacing prior changes in place. Updates
also apply to resident items immediately. A successful read applies all
pending changes for that cell before publication. Call `save` outside the
frame loop. Call `restore` on a fresh matching world before its first
tick. Invalid fields, duplicate edits, wrong identities or a bad checksum
reject the whole file before committing a single edit.

## Binary format

All words are unsigned little-endian. A signed field stores its value plus
1,000,000,000. The accepted signed range is ±1,000,000,000. The checksums
detect accidental damage. Authenticate untrusted content separately.

| File | Layout |
| --- | --- |
| Directory | Eight 64-bit header words hold `RKWORLD1`, key, columns, rows, edge in mm, available bits, link count and total pack bytes. Then one 96-byte row per cell, one 24-byte row per link and an XXH64 of all preceding bytes seeded by the magic word. |
| Cell row | Twelve 64-bit words hold index, contiguous byte offset, item count, page XXH64 seeded by cell index, coverage mask, ground, collision, route, lamp, sound, biased floor in mm and ambient bits. |
| Link row | Three 64-bit words hold source, destination and required bits. |
| Page | A dense sequence of 32-byte records. Each has eight 32-bit words for asset ID, local X and Z in mm, biased Y in mm, radius in mm, yaw in thousandths of a degree, required bits and biased game value. |
| Edit file | Three 64-bit header words hold `RKEDIT1` with a trailing zero byte, directory checksum and record count. Each record holds cell index, ordinal, biased value and a removal flag, all 64-bit. A final 64-bit checksum uses the edit magic as seed. |

The coverage mask has nine bits in row order around the owner. Bit 4
identifies the centre. The mask is the union of axis-aligned bounds for
all placements, including disabled ones. Empty pages have zero bits and
need no read. A corner crossing can require a diagonal neighbour.

## What the shared check measures

The [Placed worlds row](../bench/cell_world.blood) invokes the same
release command shown above. The long route is separate from the short
inspection flight. It uses one simulated second per sample. The walker
crosses all 80 columns at 2 m/s and the plane shuttles through all 80 rows
at 40 m/s. After the east edge the walker returns to the starting cell.
An independent integer reference scans all 6,400 locations at each of
4,016 samples. The engine sees only the active lists.

The control checks exact priorities, player and source IDs, owner order,
readiness, ground, active resource keys, every visible field and every
hidden ordinal. Cell 3,200 gets a changed value and a deletion on sample
20. Both must survive eviction and a restart from the 96-byte save.
The test reader withholds the entire first batch for eight samples. One
otherwise valid 5,024-byte page loses its final byte. The game must reject
that reply and retry. The alternate control of drawing only local
placements would drop 23,023 visible crossings per pass. A second run
reverses player and completion order, then compares state digests, all
owner counters and journal bytes.

| Check | Requirement | Observed on Linux x86-64 |
| --- | --- | --- |
| World | 8 km square, one million entries | 6,400 cells at 100 m per side, 1,000,000 entries |
| Placement queries per pass | Match the exhaustive control | 15,532,636 comparisons, 7,933,436 visible results |
| Ownership and layers | Preserve crossings, respect links and all eight masks | 23,023 crossings from outside the active area, 2,102 link selections, all masks |
| Reads | ≤8 and ≤65,536 bytes in flight | 8 and 40,096 bytes at peak, 8,204 requested, 8,030 accepted, 173 cancelled replies released, one rejected short page |
| Live pages | ≤96 | 28 at peak, zero after drain |
| Owner with reader | ≤4,194,304 bytes | 2,947,432 measured and provisioned against a 2,950,880-byte reservation |
| Frame heap | No allocations | Zero allocations, zero bytes |
| Edit save | Same on replay and restart | Two edits, 96 bytes, identical on replay |

The owner budget covers the world object, decoded directory, link and
edit storage, page slots, decoded records, all planning vectors, new
descriptors and an external descriptor plus a full 8,192-byte reply buffer
per reader. It reserves an extra 4,096 bytes across the nine vectors for
runtime allocation headers. The observed size combines 2,880,968 bytes
reported by Blood's heap counter on open, the world object and the full
external queue allowance. On Linux x86-64 the world object and eight
read descriptors together took 928 bytes in addition to 65,536 bytes
of reply storage. The benchmark uses the local sizes of `World` and
`Read` and requires the exact total. A one-byte error in either direction
fails the check. This is a data budget. Process RSS, call stacks,
the game assets themselves and OS file caches are outside it.

The **test reader** separately holds the 32,000,000-byte pack and the
622,152-byte source directory. The reference, two fixed reply lists and
4,016 timing slots use 100,024 additional bytes. The two reference runs
open the worlds in sequence. Import, full-pack audit, journal parsing,
serialization and offline rendering are separate phases. During authoring,
the 6,400 page descriptors carry five additional 64-bit grid fields each,
256,000 bytes in all. The writer checks the pack with one 256-entry scratch
page. The runtime still stores one grid and the file keeps its 96-byte
directory rows. The picture pass uses a 1280 × 720 RGB-word canvas,
depth and ID buffers totalling
14,745,600 bytes, a 393,216-byte shadow mask and a 405,504-byte terrain
light grid, plus font, geometry, scanline and PNG encoding scratch.
Those views are absent from the measured loop.

The timing sample includes accepting replies and advancing the owner.
It excludes file I/O, simulated reader delays, player input generation,
the exhaustive control, edit commands, saving and rendering. The first
pass reports nearest-rank p50, p95, p99 and the maximum in nanoseconds.
Compare machines and revisions using the [shared suite](benchmarks.md).
The MacBook Air goal remains unmeasured.

### Release result

The target is 1 ms at p95 on a MacBook Air. Both isolated runs used one owner thread on a Linux x86-64 AMD EPYC 9V45 virtual machine with a four-CPU quota and 16 GiB RAM. The second run used the corrected selector and one pinned CPU.

```sh
blood build cellcheck.main --release -o cells
./cells
```

| Linux release | p50 | p95 | p99 | Worst |
| --- | ---: | ---: | ---: | ---: |
| [ec8cf3f](https://github.com/notakshayp/rakt/commit/ec8cf3f182b649ca241c4b8545299fd8ca894dd3) before the boundary fix | 3,074 ns | 11,858 ns | 26,440 ns | 207,204 ns |
| [83d4043](https://github.com/notakshayp/rakt/commit/83d40434d285e61e3f230c2489c0327f38cb8865) with the fix | 3,024 ns | 11,407 ns | 23,275 ns | 2,053,243 ns |

Both runs used 4,016 samples, 15,532,636 reference checks and zero allocations in a steady frame. All measurements above are for the cell manager with simulated completions. They exclude file reads on disk. Every field except the four timing values agreed with the untimed report below.

The second p95 was 0.0114 ms. Its longest sample took 2.053 ms, almost ten times the earlier maximum. These reports retain summary ranks only. They cannot identify the frame or separate processing time from scheduling delays. A useful next measurement would retain the slowest tick, completion count and the time spent accepting replies and selecting pages separately.

### Untimed reproduction

This output came from the exported Linux consumer with Blood 0.0.19.
The four zero timing fields mean timing was disabled.

```sh
blood run cellcheck.main --release -- --untimed
```

```json
{"ok":true,"repeat":true,"restored":true,"journal_bytes":96,"directory_bytes":622152,"retry":{"served":[3,3,0,2,0,2,0,3,0,2,0,2,0,2,0,2],"visible_at":9,"failed":2,"flyer_reads":13},"run":{"frames":4016,"stats":{"cells":6400,"placements":1000000,"pack_bytes":32000000,"reserved_bytes":2950880,"tick":4017,"resident":0,"peak_resident":28,"outstanding":0,"flight_bytes":0,"peak_flight":40096,"peak_reads":8,"peak_choices":20,"peak_owners":28,"read_bytes":41033728,"requested":8204,"accepted":8030,"cancelled":173,"late":173,"retired":8030,"corrupt":1,"denied":0,"edits":2},"walked":80,"flown":80,"checks":15532636,"visible":7933436,"crossings":23023,"links":2102,"layers":255,"returned":true,"withheld":8,"control_bytes":100024,"owner_heap_bytes":2880968,"owner_with_reader":2947432,"frame_allocations":0,"frame_bytes":0,"state":"d2a56338d1845eb726d2a40b93eed56d72425b00150156c74ee8fc356b596641","p50_ns":0,"p95_ns":0,"p99_ns":0,"worst_ns":0}}
```
