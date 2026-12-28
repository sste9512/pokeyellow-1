# Game Speed Option

Adds a **SPEED** item to the in-game **OPTIONS** menu that fast-forwards game
logic to **1x (NORMAL), 1.5x, 2x, 2.5x, or 3x**.

Design goals (all met):

- Game *logic/visuals* run faster (walking, battles, animations, menus, text).
- **Music tempo is unaffected** – it keeps playing at the normal 60 Hz rate.
- **Sound effects play at the same speed as their visuals** – SFX are advanced
  faster to stay in sync with the sped-up animations.

The setting defaults to NORMAL (1x) and is **session-only** (not written to the
save file). It resets to 1x whenever the main menu's `InitOptions` runs, so no
save-data layout/checksum is affected.

## How it works

The Game Boy VBlank interrupt is fixed at ~60 Hz and is what drives the audio
engine, while all game pacing goes through `DelayFrame`. The feature exploits
this split:

1. **Logic speed-up (`home/vblank.asm`, `DelayFrame`)**
   A fixed-point accumulator (`wGameSpeedAccumulator`) advances by `2` on every
   `DelayFrame` call. A *real* VBlank is only awaited once the accumulator
   reaches the multiplier threshold `wGameSpeedMultiplier` (stored in
   half-units: `2`=1x, `3`=1.5x, `4`=2x, `5`=2.5x, `6`=3x); otherwise the call
   returns immediately, letting the main loop run another logic frame before the
   next hardware frame. This yields exact *average* logic speeds of
   `wGameSpeedMultiplier / 2` while VBlank (and therefore music) stays at 60 Hz.
   At the default `2` (1x) a real frame is awaited every call, i.e. identical to
   the original behavior.

2. **Music unaffected**
   Music is advanced once per real VBlank by the existing
   `Audio1_UpdateMusic` call. Nothing in the speed-up path touches music
   channels, so its tempo never changes.

3. **SFX match the visuals (`home/vblank.asm` VBlank + `audio/engine_1.asm`)**
   `Audio1_UpdateSFX` is a new entry point that runs the normal channel-update
   loop but starting at `CHAN5`, i.e. it advances only the SFX channels
   (`CHAN5`–`CHAN8`) and leaves the music channels (`CHAN1`–`CHAN4`) alone.
   Each VBlank, `UpdateSFXForGameSpeed` uses a second accumulator
   (`wSFXSpeedAccumulator`) to run `Audio1_UpdateSFX` the right number of extra
   times so SFX advance `multiplier/2x` on average – matching the sped-up
   visuals – while music still only advances once. Running this inside the
   VBlank handler (interrupts already masked, audio ROM bank already loaded)
   avoids any re-entrancy with the normal audio update.

### Preventing visual glitches while skipping frames

The VBlank handler consumes only **one** of each queued VRAM transfer per real
frame (`RedrawRowOrColumn` draws a single row/column; `VBlankCopy`,
`VBlankCopyBgMap` and `VBlankCopyDouble` each process one queued request). If a
frame were skipped while such a transfer was still pending, the next game-logic
iteration could overwrite the request before VBlank ran it, dropping the
update — e.g. undrawn rows/columns scrolling into view, which got worse at
higher speeds.

`DelayFrame` therefore refuses to skip a frame while any of these are pending
(`hRedrawRowOrColumnMode`, `hVBlankCopyBGSource`, `hVBlankCopySize`,
`hVBlankCopyDoubleSize`); it forces a real frame until they are consumed, then
resumes skipping. These flags are only set briefly (e.g. once per step while
walking, or during graphics loads), so the speed-up is preserved while the
display stays consistent.

## Menu integration (`engine/menus/options.asm`)

The OPTIONS screen already reserved two unused option slots (rows 12 and 14).
One of them (index `OPT_GAME_SPEED` = 5, row 12) was repurposed for the new
`SPEED:` option, so `NUM_OPTIONS` was **not** increased. Cursor navigation now
visits `OPT_GAME_SPEED` and skips only the remaining unused slot (index 6).

## Files touched

| File | Change |
| --- | --- |
| `ram/wram.asm` | Added `wGameSpeedIndex`, `wGameSpeedMultiplier`, `wGameSpeedAccumulator`, `wSFXSpeedAccumulator` (carved from existing `Audio RAM` padding, so no section addresses moved). |
| `home/vblank.asm` | Rewrote `DelayFrame` with the speed accumulator (preserving `bc`); added a `UpdateSFXForGameSpeed` call after the music update in `VBlank`. |
| `audio/engine_1.asm` | Added `Audio1_UpdateSFX` (SFX-only update) and `UpdateSFXForGameSpeed` (extra SFX ticks per frame, lives in the audio bank). |
| `engine/menus/options.asm` | Added `OPT_GAME_SPEED` constant, jump-table entry, navigation wiring, the `OptionsMenu_GameSpeed` handler + value strings, the `SPEED:` label, and bumped the init-draw loop count 5 → 6. |
| `engine/menus/main_menu.asm` | `InitOptions` now defaults the speed to 1x and clears the accumulators. |

## Caveats / notes

- Because every `DelayFrame`-paced subsystem speeds up, this also speeds up
  text/menus, which is the usual "fast-forward" behavior.
- Hardware frame output and input polling remain at 60 Hz; only the logical
  frame rate between hardware frames increases.
- Timing-sensitive link/serial communication is still driven at 60 Hz by
  VBlank, but using a high speed during an active link trade/battle is not a
  tested configuration and should be avoided.
- Fractional speeds (1.5x, 2.5x) are exact on *average*; individual frames
  alternate between 1 and 2 logic steps, which is imperceptible in motion/audio.
