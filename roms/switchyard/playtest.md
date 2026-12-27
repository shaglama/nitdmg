# Playtest — Sunfall Switchyard

Two written solo critic passes over real nitdmg captures (small
mode; see `direction.md` for the waivers). Every score below comes
from frames the emulator actually drew, not from reading the code.

## Pass 1 — first playable build

Played: title, both help pages, 20 unattended seconds and scripted
play with switch flips, via `build/nitdmg --keys ... --shot`.

Defects found, worst first:

1. **White screen.** The main loop waited for VBlank before the
   first scene setup had ever turned the LCD back on. Found with
   `--trace` (PC parked in `WaitFrame`). Fixed by setting up the
   title scene during boot.
2. **Holes in the status line.** Letters of "DAY 1 - EASY DOES IT"
   went missing from the screen while the buffer in work RAM was
   correct: the one-shot VRAM write at the end of VBlank work ran
   past VBlank and the hardware drops such writes. Status now goes
   first in the VBlank flush, VRAM work precedes the sprite DMA,
   and the line is rewritten every frame.
3. **Brake meter lied.** The empty-segment tile was a white square,
   indistinguishable from a full one on the black HUD. It is now a
   dark cell with a grey rim.
4. **Depots too dark.** Chequered roofs and dark brick made the
   right edge a black mass and buried the signs. Roofs and adobe
   brick were lightened; signs are pale panels with the cargo glyph
   in black, matching the cart crates.
5. **Day digit adrift** in the HUD. Moved beside its label.

Cargo glyphs went through two redraws before this build (filled
silhouettes flooded their panels; outline glyphs with a frame in a
different shade read cleanly). What read well from the start: the
track plan, junction arrows and key caps, the tunnel entrance, and
the title composition.

## Pass 2 — frozen build

Frozen ROM: `switchyard.gb`,
SHA-256 `981136b98e1093cc9b8398c0c213e0f864f5d726d378fcad51d4fddcff5e3e1b`.
A clean rebuild from source reproduces those bytes.

Played on that build: the title cart rolls its loop and cycles
cargo; help pages flip and return; a full five-day week played by
the autoplayer in `tools/check.py` ends on the week-complete screen
with a score of 11,925 and no strikes in any day; an unattended
yard strikes out and lands on the day-lost screen; pause shows its
status line and Select quits from it. Sound was captured with
`--sound`: title music, switch clicks, delivery chimes and the
misroute buzz are all present at sensible levels.

Scores (solo pass, this build): fidelity 8/10 against the art
direction (bright desert, pale depots, black HUD bands),
playability 8/10 (one-button junctions, telegraphed arrows,
forgiving brake), look 7/10 (crates are small, the title cart is
easy to miss against the track), polish 8/10 (music, jingles,
battery records, hint arrows that retire after day 2).
Overall: 8/10. No blockers. Known small fry: the title's best-day
reads "DAY 0" before anyone has played.

Cross-check on the same bytes: `make compare` against SameBoy
1.0.5 matched 12,731 frames of the winning run and 3,596 of the
lost day, pixel for pixel.
