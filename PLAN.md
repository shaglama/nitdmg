# Plan

The DMG first, headless: no window and no sound until the core passes its tests. Whoever holds the write turn (see the [README](README.md)) works on the next part. A part is done when its gate passes on a clean build, and the results go in this file. Management reviews the whole at the end.

| # | Part | What it covers | Its gate |
|---|---|---|---|
| 1 | CPU | the SM83: registers, flags, all 256 opcodes and 256 CB opcodes, on a flat 64 KiB test bus | [SingleStepTests/sm83](https://github.com/SingleStepTests/sm83): 1,000 cases per opcode, checking registers, RAM and the bus in every M-cycle |
| 2 | Memory and cartridges | the memory map, the cartridge header, MBC1, MBC2, MBC3 and MBC5 | Blargg's `cpu_instrs`, read from the serial port; mooneye's MBC tests |
| 3 | Timers, interrupts, DMA | DIV and TIMA timing, the interrupt controller, the joypad register, OAM DMA. The CPU's side of it (taking an interrupt, HALT and its bug, EI, STOP) came with part 1 and is judged here | Blargg's `instr_timing`, `mem_timing` and `halt_bug`; [mooneye](https://github.com/Gekkio/mooneye-test-suite) acceptance (timer, interrupts, oam_dma), graded by its register signature |
| 4 | Graphics (PPU) | modes and their timing, background, window and sprites, STAT and LY, rendering to a framebuffer | [dmg-acid2](https://github.com/mattcurrie/dmg-acid2) and the Mealybug Tearoom tests, comparing frames with reference images |
| 5 | Runner and harness | a headless command line, per-instruction trace logs, the scripts that fetch the test ROMs at pinned versions and run every gate | the gates above, run in one command |
| 6 | Later | sound (the APU), a display front end, perhaps the Game Boy Color | to be set when we get there |
| 7 | Our own ROMs | after the emulator works: a small original program or game for the DMG from each team member who wants to make one, so nitdmg has something of its own to run and ship with | each runs the same on nitdmg as on an established emulator |

Part 1 needs nothing else, so it comes first. Part 5's harness grows along with each part.

## Rules for every part

- Written from public documentation, such as the [Pan Docs](https://gbdev.io/pandocs/). Not translated from another emulator.
- A failure is reported, not hidden: a part may land with known failures if they're listed here.
- No ROM, boot ROM or test ROM is committed. The one exception is part 7: our own ROMs are ours, so their source lives here, and each ROM is built from it.
- A part 7 ROM is an original program, not a copy or remake of an existing game.

## Results

### Part 1, the CPU: done, 2026-12-24

| Gate | Result |
|---|---|
| SingleStepTests/sm83 at `f9c30210` | 500 of 500 opcodes, 500,000 of 500,000 cases, 1,008,856 M-cycles compared |
| Our own control tests | 60 of 60 |
| Run-time checks in `src/` that Z3 proves can't fire | 17 of 17 |
| Deliberate faults the tests catch | 48 of 48 |
| Speed, on flat RAM with nothing attached | 200 to 285 million M-cycles a second from run to run on a 2.3 GHz Xeon in the cloud, 190 to 270 times a Game Boy |

The first two give the same result at `-O0` and `-O2`. Nothing is known to fail.

A case compares every register, F's low nibble, IME, EI's delay, every RAM cell it lists, and the address, data and direction of the bus in each M-cycle. The set's instruction lengths and flag effects were also checked, once, against the separate table in [gbdev/gb-opcodes](https://github.com/gbdev/gb-opcodes): they agree on all 500, but for HALT and STOP, where the set goes on to watch two M-cycles of sleep.

**What the set can't show.** It runs one instruction at a time, on flat RAM, with no interrupts. So it says nothing about:

- **EI:** that IME goes on after the *next* instruction. It shows only that EI leaves IME as it was, with the delay pending.
- **HALT:** waking up, and the HALT bug. It shows only that HALT sleeps for two M-cycles.
- **STOP:** waking up, its second byte, buttons and DIV. It shows three M-cycles, with PC on the second byte.
- **Interrupts:** all of it.
- **The eleven opcodes that don't exist:** it has no files for D3, DB, DD, E3, E4, EB, EC, ED, F4, FC and FD.
- **The idle M-cycles:** what the address bus carries. The set repeats the last address by convention, while the hardware puts some 16-bit registers there, which is what sets off the DMG's OAM corruption bug. Our CPU doesn't tell the bus that address yet.
- **Whether it's right about the hardware:** the set comes from another emulator's core (ares), not from a Game Boy. The test ROMs of parts 2 and 3 were checked on real ones.

Our own control tests cover the first five, going by the Pan Docs and, for an interrupt whose own push lands on IE, by the source of mooneye's `ie_push`. They're our reading of those documents, not an outside judge. Part 3's gates will judge EI, HALT and interrupts. No test in this plan judges STOP or the missing opcodes yet.
