# Harbour Lights

The [Beacon package](../examples/consumer/beacon/game.blood) supplies
the ferry puzzle, text and controls. The [action map](../engine/action_map.blood)
and [responsive interface](../engine/interface.blood) belong to the SDK.

## Play in a terminal

Use Blood 0.0.19 on Linux x86-64 or macOS arm64. Run `blood run rakt.bench`
from a clean checkout for shared measurements. To play independently,
export the committed SDK and examples.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood build beacon.play -o harbour
./harbour
```

Enter J for next, K for previous, X to select, B to go back or pause
and Q to quit. Press Return to submit a line. Multiple moves on one
line are allowed. Choose **Change call sign**, enter a name of up to
16 graphemes on the next line and press Return. The Select key control
switches between X and Space in the terminal.

Start the crossing. Turn each lantern clockwise until the pier faces
east, the reef faces south and the cove faces west. **Guide ferry in**
enters the focus order once all three headings match. Select it to
dock. Try turning one lantern too far and check that the button locks
again. Six turns is the shortest solution.

## Inspect a run

```sh
./harbour XXJXXJXXXJX
blood build beacon.audit -o input-audit
./input-audit
```

The first command emits an initial JSON snapshot and one after each
action. These are semantic headless inputs, so X
always means select. An empty argument prints only the opening menu.
The last row should have `phase=3`, `moves=6`, `headings=[1,2,3]` and
`tree.focus=31`. In the same build, `./harbour XXB` reaches the pause
screen with the first lantern facing east. No server or signing is
required for either terminal mode.

### Check terminal call-sign input

From the standalone export, pipe a valid CRLF line, two invalid edits
and an unfinished line to the normal terminal entry point.

```sh
printf 'JX\r\nBaykeeper\r\nX\nNorth\rBay\nX\nHarbour\r\r\nX\nGhost\r' | ./harbour > terminal.out 2> terminal.err
grep 'Harbour Lights  ·' terminal.out
cat terminal.err
```

The title changes from Keeper to Baykeeper and stays there. Only the
single CR immediately before LF belongs to the line ending. The
embedded CR in `North\rBay` and the extra CR before the Harbour line
ending both reach the text validator, which rejects the whole edit and
prints `Enter up to 16 printable characters.` EOF leaves Ghost
unsubmitted. The shared **Action map and UI** check runs this through
the real terminal process as part of [#46](https://github.com/notakshayp/rakt/issues/46).

The [native Linux run](https://github.com/notakshayp/rakt/actions/runs/52786291011/job/163387777573)
used Blood 0.0.19 and the same script against both builds. The original
CLI accepted Baykeeper, NorthBay and Harbour with zero rejections. The
revised CLI accepted Baykeeper and rejected both invalid edits, then exited
0 at EOF. The twelve headless solve snapshots matched byte for byte.

### Check input routes

The [shared check](../bench/inputs.blood) runs `input-audit` and
independently verifies all 12 frames of the headless solve. On an Apple silicon
Mac it also runs the controller check below and records its JSON result.
The audit replays synthetic keyboard,
pointer, touch and gamepad events followed by headless actions. Each
route starts 24 new games and alternates English and German at different
sizes. Compare `runs[].ids` for the chosen controls and `runs[].states`
for the resulting puzzle states. The eight activations must match.
The pointer and touch routes use live hit boxes. The keyboard, pad and
headless routes also exercise three focus moves. Four cancellation checks
cover blur, pause, takeover and disconnect. The report includes the full
320-pixel German menu at 200% text size.

The p50, p95 and peak costs in nanoseconds cover event mapping, game
updates, tree layout, hit testing where applicable and feedback draining.
They exclude native presentation, OS event delivery and hardware latency.
The `synthetic` flag is always true for this benchmark. The notification
count describes queued feedback requests.

### Cancel a pending Select key change

In the SDK export, run `blood run beacon.audit --release`. The
`rebind` cases focus **Select key**, hold keyboard Return, then use
gamepad Back or Next to move to Start. After Return releases, pressing
Return again must start the session.

On native Linux x86-64 the baseline at [`ab7bf0f`](https://github.com/notakshayp/rakt/commit/ab7bf0f8017503b1b13298c065253f3728c57d00)
with the updated audit exited 1. Both cases reported
`{"pending":true,"key":49,"started":false}`, so the change to Space
survived leaving the setting. With the fix both cases report
`{"pending":false,"key":36,"started":true}` and the audit exits 0.
A deliberate rebind commits when the last Confirm source releases.
The audit uses synthetic events and can run headless.

The same audit reports `unplug_rebind.held` after gamepad A starts the
rebind, Return joins Confirm, and the gamepad is unplugged. Confirm
remains held by Return, which must keep its binding when released. The
`idle` control unplugs a gamepad that never held Confirm. This leaves
the pending keyboard-only change intact.

On native Linux x86-64 the baseline at [`31b1e77`](https://github.com/notakshayp/rakt/commit/31b1e7791808a6be643e4a51667b8fd1cbb9fbe9)
with the updated audit and original disconnect logic exited 1.
The held case reported `{"pending":true,"key":49,"started":false}`.
The fix reports `{"pending":false,"key":36,"started":true}`.
The idle control reports `{"pending":true,"key":49,"started":true}`
on both revisions.

### Cancel a Select key change in one controller poll

Hold A on Select key, then release A and press B between two controller
polls. A completed release can commit a Select key change. Back cancels
the pending change when the poll reports both transitions together.

Run `blood run beacon.audit --release` from the SDK export and inspect
`pad_rebind`. The native Blood 0.0.19 test on Linux x86-64 used
[main 49ee331](https://github.com/notakshayp/rakt/commit/49ee331bbc0c534c9b06e129c58a59df77df9efe)
with the updated audit and the original controller sampler. It exited 1.
The revised sampler exited 0.

| Controller samples | Previous key / start | Revised key / start |
| --- | --- | --- |
| Release A and press B in one poll, then try Return | 49 / false | 36 / true |
| Press B one poll before releasing A, then try Return | 36 / true | 36 / true |
| Release A without B, then try Space | 49 / true | 49 / true |

Key 36 is Return and key 49 is Space. The game reports success after the
specified key starts the crossing and leaves no action held. The audit uses
synthetic controller samples. Physical hot-plug and haptics need a device.

### Pause when both controls are pressed in one poll

Start the crossing and move focus to **Pause**. A press selects this control.
B presses Back, which also pauses during the crossing. If both buttons first
appear pressed in one poll, an accepted Back takes precedence over Confirm.
Release A and press it again to resume. A Back press already held by the
keyboard does not suppress Confirm.

Use the standalone SDK export above with Blood 0.0.19 and run
`blood run beacon.audit --release`. To reproduce the before result, copy
only the updated `beacon/audit.blood` into an export at
[e84e7a0](https://github.com/notakshayp/rakt/commit/e84e7a0211c19bb0cbb85577d606c6bd163d05cc)
and run the same command. The native Linux x86-64 baseline exits 1 with
the `pad_pause` diagnostic. The revised audit exits 0 and includes
`pad_pause` in its JSON. It feeds synthetic controller polls to the same
handler used by the Mac host.

| Poll while focused on Pause | Before, phase / focus | After, phase / focus |
| --- | --- | --- |
| A pressed | 2 / 21 | 2 / 21 |
| B pressed | 2 / 21 | 2 / 21 |
| A and B pressed together | 1 / 11 | 2 / 21 |

Phase 2 is paused, with focus 21 on Resume. In each revised route all
actions clear on release and a later A press resumes. The shared
**Action map and UI** check includes these results and the existing
release-and-rebind controls. Physical input evidence stays open in
[#46](https://github.com/notakshayp/rakt/issues/46).

### Resume controller input after regaining focus

In the SDK export, run `blood run beacon.audit --release` and inspect
`refocus_pad`. The audit leaves the window with a neutral controller, presses
A between the last blurred poll and the first focused poll, then returns to
the window while A is still down. It releases A and presses it again on a
later poll. A separate control returns to the window with every button up.

On the previous logic the first focused poll started the crossing
(`phase_after_refocus=1`, `held_after_refocus=true`). A fresh A press then
turned the pier lantern (`moves_after_fresh_press=1`). The first focused poll
now samples a baseline (`phase_after_refocus=0`, `held_after_refocus=false`).
The release leaves no action held. The fresh A press starts the crossing at
zero turns. The neutral control still accepts the next A press. This check
uses synthetic controller samples.

### Preserve explicit line breaks in translated controls

Run `blood run beacon.audit --release` in the standalone export and inspect
`explicit_lines`. For the earlier result, export
[`c60e58f`](https://github.com/notakshayp/rakt/commit/c60e58f11f320643640ba5f6904905cb8a10e0aa)
and copy in only the updated `beacon/audit.blood`. That fixture exits 1 and
prints the earlier line and hit result to stderr.

At 200% text size, the audit lays out a control labelled `Start\nHold\nSignal`
above Back in a 560 × 225 panel. It tests a hit at the third visible line.

| Native Linux audit, Blood 0.0.19 | Earlier | Updated |
| --- | ---: | ---: |
| Display lines in the first control | 1 | 3 |
| Control height | 54 px | 130 px |
| Top of the Back control | 74 px | 150 px |
| Action at the third line | 2 (Back) | 1 (Start) |

The full label stays in `Item.label` for accessibility. The display lines
exclude the line separators, retain blank lines and accept LF and CRLF.
The test verifies the same rectangles and hit targets used by the native
host. Physical controller and pointer verification remain open under
[#46](https://github.com/notakshayp/rakt/issues/46).

## Try native controls on Apple silicon

After the same export, build the [Mac entry](../examples/consumer/beacon/native.blood)
on macOS 15 or later.

```sh
mkdir -p Harbour.app/Contents/MacOS
cp beacon/Info.plist Harbour.app/Contents/
blood build beacon.main -o Harbour.app/Contents/MacOS/beacon
codesign --force --sign - Harbour.app
./Harbour.app/Contents/MacOS/beacon --devices
open Harbour.app
```

The [controller check](../examples/consumer/beacon/controller.blood)
reports how many controllers GameController exposes, how many support
the extended profile and how many of those advertise haptics. It asks
Core Haptics to parse the 40 ms alignment cue without playing it. A
successful check reports `pattern_valid=true` and `actuated=false`.
Zero reported controllers still permits keyboard and pointer play.

Use Up and Down, Return and Escape, or click the buttons. The Select key
setting switches between Return and Space. The mouse wheel scrolls the
document. T enables an opt-in trackpad mode. With the cursor over the
window, lift a finger at the corresponding position on the trackpad.
Press T again to restore clicks. A supported extended gamepad uses its
D-pad, A and B. Try disconnecting it with Down held, then reconnect.
Change windows while holding a key and check that releasing it in the
other window leaves no action held. Trackpad alignment feedback is
requested only when a turn reaches its target.

The Mac host uses AppKit labels, buttons, event characters and accessibility
labels. Its declared native signatures and the extra selectors are in
[the package manifest](../examples/consumer/beacon/package.blood).
Text editing handles committed key characters and grapheme deletion.
The first extended controller supplies navigation. It remains selected
if the device list changes order. On replacement, held buttons must
come up before they can trigger an action. The first controller poll
after the window regains focus also sets a baseline. If an extended
controller supports haptics, its own alignments request a 35% pulse on a supported
actuator. The host uses a haptic-only engine for that controller and
AppKit alignment feedback for pointer and trackpad input. Neither a
parsed pattern nor an event replay proves physical vibration.
Full IME composition and direct touchscreen input remain outside
this example.

## Integrate another game

Register unique device IDs with `rakt.input.plug`. Bind actions per device
family with `bind` and feed nonrepeating down and up transitions to
`transition`. An action stays held until its last source releases it.
Reject conflicting rebinds and perform a rebind after the old key comes
up. Use `gate` on focus, pause and ownership changes. Apply its returned
release edges to gameplay and do the same on `unplug`. Call `held_by`
before unplugging if a device-level cancellation depends on its held
action even when another device still holds that action. Use `insert` and
`erase` for focused text. Drain `feedback` each frame to deliver the
bounded pulses on supported devices.

Give each item a stable nonzero ID, role and localized label. Call
`rakt.ui.layout` with logical viewport pixels and the previous focus.
Each authored line wraps at spaces or Unicode grapheme boundaries. The tree exposes
document-space rectangles, active tab order, line breaks, font size,
focus and scroll offset. Use `navigate` for focus changes and `hit` for
viewport-relative pointer or touch coordinates. Captions can be omitted
at layout time. Use `progress` to finish optional movement immediately
when reduced motion is enabled.
