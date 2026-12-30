# Menus and text

[Fonts](../engine/fonts.blood) · [Shaping](../engine/fonts_shape.blood) · [Lines and glyphs](../engine/fonts_text.blood) · [Drawing](../engine/interface_draw.blood) · [Typing](../engine/interface_field.blood) · [Example](../examples/consumer/prism/menu.blood) · [Check](../bench/menu.blood)

The engine draws its own text and menus, so they look the same on every platform. Letters join, stack and change places as Latin, Arabic and Devanagari need.

![A menu in English, German, Arabic and Hindi at 200 percent, and an Arabic sign and subtitle in a harbour](evidence/menus.png)

These are CPU views.

## Text

1. `rakt.fonts.open` reads a TrueType font. Put several into `Faces`. Each letter uses the first font that has it.
2. `typeset` turns text into lines no wider than a given width. The first strong letter decides the direction, and numbers and brackets fall into place inside right-to-left text.
3. `caret` gives the cursor's place before any letter.
4. `cache` makes a square picture for glyphs that never grows. Call `frame` once per frame. When the picture is full, it forgets what was used longest ago.

Game fonts often hold only the letters a game needs. Keep the font's layout tables when you cut one down, or joining stops working. The example's subsets of Noto Sans come under the SIL Open Font License, and [the license](../examples/consumer/prism/type/LICENSE.md) goes with them.

## Menus

`compose_screen` takes the same items as `layout` from [inputs](inputs.md), so focus, accessibility data and hit tests stay the same. Rows grow with their text. `paint_screen` adds rectangles to a `Sheet`: panels, glyphs, pictures, the focus ring, the cursor and a scroll bar. Clipping is done in the list itself, so a screen without pictures is one GPU batch.

| Need | Call |
| --- | --- |
| Move the focus ring and scroll smoothly | `progress`, which jumps at once with reduced motion |
| Pick the visible control while scrolling animates | `hit_screen` with the same starting scroll and progress as `paint_screen` |
| Type and edit | `field`, `insert`, `erase`, `move_caret` |
| Show an input method's draft | `compose`, then `insert` when it is accepted |
| Place the input method's list | `composing_at` for a settled screen, or `composing_at_screen` with the same starting scroll and progress as `paint_screen` |
| Put a screen in the world | `Sign`, with `meet` for drawing and for pointing |
| Check colors | `contrast`. Text needs at least 4.5. |

The text field's capacity and cursor positions use Unicode scalar values.
When a commit or draft would exceed capacity, the field accepts the longest
prefix of complete graphemes that fits. If the first grapheme cannot fit,
an existing selection stays in place. An empty composition update removes
the active draft.

Use `hit` for a settled `Tree`. During an animated transition, its scroll offset
describes the destination, and the painted rows can still be elsewhere.

## Check it

The **Menus in four languages** row in the [shared suite](benchmarks.md) completes a menu with 18 key presses, a name typed through an input method and a settings page. In an exported SDK:

```sh
blood run menucheck.main --release
```

| Measured | Result |
| --- | ---: |
| Menus completed | 8 of 8: four languages at 100% and 200% |
| Letters missing, lost or outside their row | 0 |
| Steps where the focus was out of view | 0 |
| Lowest contrast | 10.2 |
| GPU batches and most rectangles in a screen | 1 and 174 |
| Building a screen, p95 at 200%, English / German | 0.17 / 0.18 ms |
| The same in Arabic / Hindi | 0.40 / 1.57 ms |
| Glyph picture | 1 MB for all eight menus, 990 glyphs |
| Three font subsets | 148 KB |

Every screen here is laid out again each frame. Keep a `Screen` while its text stays the same to save most of this time. Times are from one core of a shared Linux x86-64 virtual machine.

During development, 18,037 texts in the three scripts matched HarfBuzz glyph for glyph and place for place, with the full Noto Sans fonts. 24,000 mixed orderings matched an independent implementation of Unicode's direction rules. The engine's own tests keep a few HarfBuzz results.

### Carry subtitle settings into Prism Harbour

From the exported SDK with Blood 0.0.19, run the
[CPU capture probe](../examples/consumer/prism/menu_captions.blood).

```sh
blood run prism.menu_captions --release
```

The probe navigates the Arabic menu at 200% text size. It opens Settings,
turns subtitles off, returns to the opening menu, enters the call sign
and starts the journey. It compares the first Harbour view with the
default view and writes both PNGs to `prism-results/menu/`.

The [native Linux run](https://github.com/notakshayp/rakt/actions/runs/52776492427/job/163354224408)
used the same fixture with the subtitle guard in `menu_world` removed
for the before build. Both before captures showed the subtitle and the
probe exited 1. The revised probe exited 0 and reported
`{"subtitle_pixels":45876,"other_pixels":0,"sign_same":true}`. All changed
pixels were within x=206–752 and y=432–515 of the 960 × 540 captures.

| Before, subtitles off in Settings | After, subtitles off in Settings |
| --- | --- |
| ![The subtitle is still drawn below the sign](evidence/prism-captions-before.png) | ![The subtitle is hidden and the sign stays in the scene](evidence/prism-captions-after.png) |

Both images are the same crop from the recorded CPU frames. All eight
routes in **Menus in four languages** passed, and all nine existing
captures matched, including the default Harbour view with subtitles.
Physical input verification stays open under
[#46](https://github.com/notakshayp/rakt/issues/46).

### Large text in a narrow menu

In the exported SDK, run the original Prism opening menu at 400% with
Blood 0.0.19.

```sh
blood run prism.menu_zoom --release -- --captures
```

For the baseline, export [main 32bda65](https://github.com/notakshayp/rakt/commit/32bda6567b5ea209014aa58b704eca755a701c1e)
and copy only `prism/menu_zoom.blood` from this revision into that export.
The probe moves focus from New game to Settings, counts complete Settings
glyphs in the CPU-drawn button and checks that the hit test and Confirm open
Settings. The text size remains 64 px at all three widths.

At 200 px, the panel gives up some horizontal padding to keep 128 px of
text room. When a wrapped button is taller than the viewport, it takes its
line height from the fonts used in that button. This lets the two lines of
Settings fit at both narrow widths. The 640 px layout already fits on one line.

| Native Linux x86-64 viewport | Baseline complete glyphs | Revised complete glyphs |
| --- | --- | --- |
| 200 × 240 | 2 of 8 on four lines | 8 of 8 on two lines |
| 320 × 240 | 6 of 8 on two lines | 8 of 8 on two lines |
| 640 × 240 | 8 of 8 on one line | 8 of 8 and byte-identical PNG |
| Exit status | 1 | 0 |

The optional PNGs under `prism-results/menu` show the focused opening-menu
button at each width.

| 200 × 240 baseline | 200 × 240 revised |
| --- | --- |
| ![The upper part of the cropped Settings label](evidence/menu-zoom-200.png) | ![The whole Settings label at 64 pixel text size](evidence/menu-zoom-200-readable.png) |

These captures use the CPU renderer. Other labels and viewport heights
can still require scrolling. Host input and physical-device testing remain
open in [#46](https://github.com/notakshayp/rakt/issues/46).

### Settings reports the active text scale

Run the [Prism Settings probe](../examples/consumer/prism/menu_settings.blood)
from an exported SDK with Blood 0.0.19.

```sh
blood run prism.menu_settings --release -- --captures
```

For the baseline, export [main 494406a](https://github.com/notakshayp/rakt/commit/494406a68e3d95c4604f35880297b84f948c56fe)
and copy only `prism/menu_settings.blood` from this branch into that export.
The probe opens Settings using keyboard navigation, then paints the status
row in the destination screen with the shipped fonts. It records the text,
focus, writing direction and nonbackground pixels in that row at 100%, 200%
and 400% in English, German, Arabic and Hindi. The existing
`menucheck.main` run verifies all twelve results alongside the menu routes.

| Native Linux x86-64 check | Baseline | Revised |
| --- | --- | --- |
| English Settings at 100% | `Text size: 200%`, 694 painted status pixels | `Text size: 100%`, 682 painted status pixels |
| English Settings at 200% | `Text size: 200%`, 2,103 painted status pixels | Same receipt and byte-identical PNG |
| English Settings at 400% | `Text size: 200%`, 7,068 painted status pixels | `Text size: 400%`, 7,124 painted status pixels |
| Correct locale and scale | 4 of 12 | 12 of 12 |
| Exit status | 1 | 0 |

| Baseline at 100% | Revised at 100% |
| --- | --- |
| ![Settings incorrectly shows 200 percent at 100 percent text scale](evidence/menu-settings-scale-before.png) | ![Settings correctly shows 100 percent at 100 percent text scale](evidence/menu-settings-scale-after.png) |

The optional captures save the three English Settings screens under
`prism-results/menu`. These are 960 × 540 CPU views. Focus stays on the
subtitles toggle and no glyphs are lost in either run. Narrow-window label
readability and physical input are separate parts of [#46](https://github.com/notakshayp/rakt/issues/46).

### Text field capacity

Run from the repository root with Blood 0.0.19.

```sh
blood test -k 'text field' --engine native --release
```

With these tests on the previous engine revision, a commit of `xe\u{301}`
to a field containing `a` with two free scalar slots produced `axe`. A woman
astronaut emoji replacing `XY` in `aXYz` produced a woman followed by a dangling
joiner. [Baseline 5a92cb2](https://github.com/notakshayp/rakt/commit/5a92cb2ad6523cf1bd3d2029471794a0613e41f5)

The first commit produces `ax` and the second keeps `aXYz`.
The tests also check an accent that fits exactly, the draft cursor and cancellation.
This is a portable text-field check. [Issue #46](https://github.com/notakshayp/rakt/issues/46)

### Joined graphemes after editing

In the exported SDK, run the native Prism text check with Blood 0.0.19.

```sh
blood run prism.menu_text_boundaries --release
blood run menucheck.main --release
```

The three routes take separate regional indicators and turn them into one
flag. One pastes the first indicator in front of the second. The others
delete the space between them or replace it with an input-method draft
and then cancel that draft. For the baseline, copy only
`prism/menu_text.blood` into the SDK exported from
[2a977e1](https://github.com/notakshayp/rakt/commit/2a977e18e24b57068b761bcf03a4ba90fcf9bd6e).

| Native Linux x86-64 route | Baseline caret / next Backspace | Revised caret / next Backspace |
| --- | --- | --- |
| Paste an adjacent indicator | 1 / leaves the second indicator | 2 / clears the flag |
| Delete the separator between indicators | 1 / leaves the second indicator | 2 / clears the flag |
| Cancel a draft between indicators | 1 / leaves the second indicator | 2 / clears the flag |

The caret counts Unicode scalars. A committed edit places it on the next
grapheme boundary if the edit joins text on both sides. IME draft cursors map
the input method's scalar offset into the retained draft. The shared menu row
includes all three routes in its `text_boundaries` result. Physical input and
the host input method remain outside this portable check. [Issue #46](https://github.com/notakshayp/rakt/issues/46)

### Pasting into the call sign field

Run `blood run prism.menu_text_boundaries --release` in the exported SDK.
The `filtered_input` receipt records a paste over selected text, a mixed paste
and a draft update. Run the same check with only the revised
`prism/menu_text.blood` copied into the SDK from
[a33f10b](https://github.com/notakshayp/rakt/commit/a33f10bd41da99bc9e7af142cb5e179cbf57b398)
to reproduce the old behavior.

| Native Linux x86-64 check | Before | After |
| --- | --- | --- |
| Paste carriage return, line feed and tab over `XY` in `aXYz` | `az`, selection lost | `aXYz`, selection retained |
| Follow with `Q`, tab, NEL, line and paragraph separators, then `R` | `Q` and `R` inserted with three separators | `aQRz` |
| Send a line feed update and an NEL commit during a draft of `É` | Draft closed and NEL remained in the field | `aÉz`, draft still active |
| Send an explicit empty draft update | NEL remained in the field | `az` |

The check exited 1 before and 0 after with Blood 0.0.19. The editor ignores
a nonempty commit or draft update made entirely of filtered characters. An
explicit empty draft update still cancels composition. The shared
`menucheck.main` run includes the receipt alongside all eight menu routes.
Host clipboard, IME and physical device behavior require a device run.
[Issue #46](https://github.com/notakshayp/rakt/issues/46)

### Cursor in a filtered IME draft

Run `blood run prism.menu_text_boundaries --release` in the exported SDK
with Blood 0.0.19. The `draft_cursor` receipt starts with a caret between
`a` and `z`. For the baseline, copy only the revised `prism/menu_text.blood`
into an SDK exported from
[988306b](https://github.com/notakshayp/rakt/commit/988306be8788ed1994222d2f758fa31e54d7b57a).

| Native Linux x86-64 check | Before caret | After caret |
| --- | ---: | ---: |
| Draft `Q`, U+2028, `R` with input cursor 2 | 3 | 2 |
| Both separators after input cursor 1 | 2 | 2 |
| Draft with a trailing accent cluster too large to fit, input cursor 2 | 3 | 2 |
| Same clipped draft with input cursor past the end | 3 | 3 |

Both runs display `aQRz`, with the corrected caret between `Q` and `R`
in the first and third rows. The baseline exits 1 and the revised run
exits 0. The prior paste, ignored update and explicit cancellation receipts
match in both runs. This checks the engine's scalar offsets in a portable
Prism consumer. The host input method remains open in
[#46](https://github.com/notakshayp/rakt/issues/46).

### Pointer hits during animated scrolling

In the exported SDK, run `blood run prism.menu_hits --release` with Blood
0.0.19. The probe paints six controls into a 320 × 120 viewport and checks
which control the pointer selects at (64, 32) as scroll moves from 0 to
232 px. For the baseline, copy `prism/menu_hit.blood` into the SDK
exported from [555ff6e](https://github.com/notakshayp/rakt/commit/555ff6e95f24064094131f520579baa92fbcf4e4)
and replace its `menu_pointer` return expression with
`rakt.ui.hit(s.tree,x.to_u64(),y.to_u64()) ?? 0`.

| Native Linux x86-64 frame | Painted button ID | Baseline hit | Revised hit |
| --- | ---: | ---: | ---: |
| Start | 1 | 5 | 1 |
| Halfway | 3 | 5 | 3 |
| Settled | 5 | 5 | 5 |
| Reduced motion | 5 | 5 | 5 |
| Halfway, button 3 disabled | 3 | 5 | None |

The baseline exits 1 and the revised probe exits 0. The revised check also
rejects four points outside the viewport and lands on button 3 exactly at
its fractional top edge. The shared menu report records this probe under
`pointer_hits`. Physical-device verification remains open under
[#46](https://github.com/notakshayp/rakt/issues/46).

### Input method anchor during scrolling

In the exported SDK, run the Prism anchor check with Blood 0.0.19.

```sh
blood run prism.menu_anchor --release
blood run menucheck.main --release
```

The check composes `É` after `keeper` in a focused text box, then scrolls
the menu so that the anchor is partly visible and then fully hidden.
Focusing the text box again restores the anchor. The viewport is 400 × 240
pixels with text at 200%. For the baseline, copy only `prism/menu_anchor.blood`
into the SDK exported from [694487f](https://github.com/notakshayp/rakt/commit/694487f2178bab92f914ca64e43bb573e6124530).

| Native Linux x86-64 step | Baseline anchor y / height (px) | Revised anchor y / height (px) |
| --- | ---: | ---: |
| Start composing | 28 / 67.584 | 28 / 67.584 |
| Scroll 33 px | −5 / 67.584 | 0 / 62.584 |
| Scroll 816 px | −788 / 67.584 | `null` |
| Refocus the field | 16 / 67.584 | 16 / 67.584 |

The field retains focus while scrolled away. Its active draft still shows
`keeperÉ` with the caret at scalar 7 when it returns. The shared menu row
records this route as `ime_anchor`. [Issue #46](https://github.com/notakshayp/rakt/issues/46)

### Input method anchor during animated scroll

From the exported Prism SDK, run `blood run prism.menu_anchor_glide --release`
with Blood 0.0.19. The native fixture paints a focused text box with an active
draft at 200% text size, then reads the candidate anchor as the menu scrolls
from 0 to 108 pixels. It records the clipped caret from the drawing list and
the candidate anchor in the same viewport.

For the baseline at [a100993](https://github.com/notakshayp/rakt/commit/a100993df311c15b6c0ba2ee6a14ca5a1259cc30),
copy only the revised `prism/menu_anchor.blood` into the exported SDK and
use `rakt.ui.composing_at(s,faces,field)` for the anchor in
`menu_anchor_frame`. The control exits 1 and the revised fixture exits 0.

| Native Linux x86-64 step | Painted caret y / height (px) | Baseline anchor | Revised anchor y / height (px) |
| --- | ---: | ---: | ---: |
| Start | 28 / 67.584 | `null` | 28 / 67.584 |
| Halfway | 0 / 41.584 | `null` | 0 / 41.584 |
| Settled | `null` | `null` | `null` |
| Reduced motion | `null` | `null` | `null` |

The field keeps focus and the draft stays intact. A host can use the anchor
to position its candidate list while drawing the same frame. The shared
menu check records this as `animated_anchor`. Host input method and physical
device verification remain open under [#46](https://github.com/notakshayp/rakt/issues/46).

### Input method anchor before and after a draft

From the exported Prism SDK, run `blood run prism.menu_anchor_cursor --release`
with Blood 0.0.19. The fixture draws a focused, pre-filled text box at 200%,
starts an accent draft, then commits it and moves the caret left. It compares
the candidate anchor with geometry from the CPU drawing list.

For the baseline at [41aef92](https://github.com/notakshayp/rakt/commit/41aef926744a0ccc3f0304c9e7c97c8add2f1b55),
copy only the revised `prism/menu_anchor.blood` into that SDK and run the same
command. The baseline exits 1. The revised fixture exits 0.

| Native Linux x86-64 step | Painted caret x (px) | Baseline anchor x (px) | Revised anchor x (px) |
| --- | ---: | ---: | ---: |
| Open the pre-filled field | 144 | 40 | 144.128 |
| Type a draft with the caret after the accent | 163 | 144.128 | 144.128 |
| Commit the accent and move left | 144 | 163.328 | 144.128 |

The anchor uses the current caret before a draft exists and returns to it
after commit. During a draft it stays at the draft start. The shared menu
check records this as `cursor_anchor`.

### Caret after trailing spaces

The same 200% fixture types two spaces after `keeper`, moves left between
them, moves right, then composes and cancels `É`. To reproduce the earlier
result, copy only the updated `prism/menu_anchor.blood` into a clean SDK
exported from [19edc4b](https://github.com/notakshayp/rakt/commit/19edc4b968a34e0df3023bdf848f5ae5d762c48c)
and run `blood run prism.menu_anchor_cursor --release`. It exits 1.
The revised fixture exits 0.

| Native Linux x86-64, Blood 0.0.19 | Earlier caret / anchor x (px) | Revised caret / anchor x (px) |
| --- | ---: | ---: |
| Initial text | 144 / 144.128 | 144 / 144.128 |
| Between spaces | 144 / 144.128 | 152 / 152.448 |
| After both spaces | 144 / 144.128 | 161 / 160.768 |
| While composing | 180 / 160.768 | 180 / 160.768 |
| After canceling | 144 / 144.128 | 161 / 160.768 |

Editable text keeps the advance of trailing spaces in the drawing and IME
queries. Static labels still trim those advances. This fixture checks CPU
geometry. Host input method and device tests remain open in
[#46](https://github.com/notakshayp/rakt/issues/46).

## Limits

- The Metal shader, its GPU time and the link to the system's own input method are not done.
- Other scripts that need reordering, such as Bengali, Tamil or Thai, are not supported yet. Chinese and Japanese draw, but lines break only at spaces.
- Fonts need TrueType outlines. Color emoji and fonts with PostScript outlines do not open.
- Hints for small sizes are ignored. Text is smooth instead of snapped to pixels.
- Invisible controls that force a direction are ignored.
