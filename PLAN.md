# Plan

The DMG first, headless: no window and no sound until the core passes its tests. Each part below is a batch for one team member. A part is done when its gate passes on a clean build, and the results go in this file.

| # | Part | What it covers | Its gate |
|---|---|---|---|
| 1 | CPU | the SM83: registers, flags, all 256 opcodes and 256 CB opcodes, on a flat 64 KiB test bus | [SingleStepTests/sm83](https://github.com/SingleStepTests/sm83): 1,000 cases per opcode, checking registers, RAM and the bus in every M-cycle |
| 2 | Memory and cartridges | the memory map, the cartridge header, MBC1, MBC2, MBC3 and MBC5 | Blargg's `cpu_instrs`, read from the serial port; mooneye's MBC tests |
| 3 | Timers, interrupts, DMA | DIV and TIMA timing, the interrupt controller, HALT and its bug, EI timing, OAM DMA | Blargg's `instr_timing`, `mem_timing` and `halt_bug`; [mooneye](https://github.com/Gekkio/mooneye-test-suite) acceptance (timer, interrupts, oam_dma), graded by its register signature |
| 4 | Graphics (PPU) | modes and their timing, background, window and sprites, STAT and LY, rendering to a framebuffer | [dmg-acid2](https://github.com/mattcurrie/dmg-acid2) and the Mealybug Tearoom tests, comparing frames with reference images |
| 5 | Runner and harness | a headless command line, per-instruction trace logs, the scripts that fetch the test ROMs at pinned versions and run every gate | the gates above, run in one command |
| 6 | Later | sound (the APU), a display front end, perhaps the Game Boy Color | to be set when we get there |
| 7 | Our own ROM | an original homebrew program or game for the DMG, written by a team member, so nitdmg has something of its own to run and show | it runs the same on nitdmg as on an established emulator |

Part 1 needs nothing else, so it comes first. Part 5's harness grows along with each part.

## Rules for every part

- Written from public documentation, such as the [Pan Docs](https://gbdev.io/pandocs/). Not translated from another emulator.
- A failure is reported, not hidden: a part may merge with known failures if they're listed here.
- No ROM, boot ROM or test ROM is committed. The one exception is part 7: our own ROM's source is ours, so it lives here, and its ROM is built from that source.
- Part 7 is an original program, not a copy or remake of an existing game.

## Results

None yet.
