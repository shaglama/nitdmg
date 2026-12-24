# Plan

The DMG first, headless: no window and no sound until the core passes its tests. Whoever holds the write turn (see the [README](README.md)) works on the next part. A part is done when its gate passes on a clean build, and the results go in this file. Management reviews the whole at the end.

| # | Part | What it covers | Its gate |
|---|---|---|---|
| 1 | CPU | the SM83: registers, flags, all 256 opcodes and 256 CB opcodes, on a flat 64 KiB test bus | [SingleStepTests/sm83](https://github.com/SingleStepTests/sm83): 1,000 cases per opcode, checking registers, RAM and the bus in every M-cycle |
| 2 | Memory and cartridges | the memory map, the cartridge header, MBC1, MBC2, MBC3 and MBC5 | Blargg's `cpu_instrs`, read from the serial port; mooneye's MBC tests |
| 3 | Timers, interrupts, DMA | DIV and TIMA timing, the interrupt controller, the joypad register, OAM DMA. The CPU's side of it (taking an interrupt, HALT and its bug, EI, STOP) came with part 1 and is judged here | Blargg's `instr_timing`, `mem_timing` and `halt_bug`; [mooneye](https://github.com/Gekkio/mooneye-test-suite) acceptance (timer, interrupts, oam_dma), graded by its register signature |
| 4 | Graphics (PPU) | modes and their timing, background, window and sprites, STAT and LY, rendering to a framebuffer, and OAM corruption | the 33 test ROMs marked `part4` in [gates.txt](tests/roms/gates.txt), Blargg's `oam_bug`, [dmg-acid2](https://github.com/mattcurrie/dmg-acid2) and the Mealybug Tearoom tests, comparing frames with reference images |
| 5 | Runner and harness | a headless command line, per-instruction trace logs, the scripts that fetch the test ROMs at pinned versions and run every gate. These came with parts 2 and 3; comparing frames comes with part 4 | the gates above, run in one command |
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
| Our own control tests | 60 of 60, 63 since part 3 |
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

Our own control tests cover the first five, going by the Pan Docs and, for an interrupt whose own push lands on IE, by the source of mooneye's `ie_push`. They're our reading of those documents, not an outside judge. Part 3's gates judge EI, HALT and interrupts, and found one of them wrong: see there. No test in this plan judges STOP or the missing opcodes yet.

### Parts 2 and 3, the machine around the CPU: done, 2026-12-24, less what needs a screen

| Gate | Result |
|---|---|
| Blargg's `cpu_instrs`, all 11 | passes |
| Blargg's `instr_timing`, `mem_timing`, and `mem_timing-2` | pass |
| Blargg's `halt_bug` | **waits for part 4**: it shows its result on the screen alone, and waits for LY to draw it |
| mooneye, cartridges: MBC1 13, MBC2 7, MBC5 8 | 28 of 28 |
| mooneye acceptance, `timer` | 13 of 13 |
| mooneye acceptance, `interrupts`, and the ROMs on EI, DI, HALT and interrupt timing | 8 of 12, **4 wait for part 4** |
| mooneye acceptance, `oam_dma`, and the ROMs on its timing | 4 of 7, **3 wait for part 4** |
| mooneye acceptance, everything else that applies to a DMG | 8 of 34: 12 are the PPU's own, 13 time instructions by a DMA that starts on a VBlank, and `boot_hwio` reads the sound's registers |
| mooneye acceptance, made for other models | 7 of 7 fail, as they should |
| Our own tests of the parts no ROM here judges | 100 of 100 |
| Part 1's gate, again | 500,000 of 500,000 |
| Run-time checks in `src/` that Z3 proves can't fire | 82 of 82 it can be asked about. 17 more, on an index into a `buffer`, stay in |
| Deliberate faults the tests catch | 82 of 82 in the machine, 47 of 47 in the CPU |
| Speed, running `cpu_instrs` | 45 to 60 times a Game Boy from run to run on a 2.3 GHz Xeon in the cloud, with no PPU and no sound |

The ROMs are `retrio/gb-test-roms` at `c240dd7d` and `Gekkio/mooneye-test-suite` at `31510e12`, built with WLA DX 10.8. [SHA256SUMS](tests/roms/SHA256SUMS) has the hash of each, and [gates.txt](tests/roms/gates.txt) names every one with what's expected of it. A ROM that's expected to wait is run too, and the gate fails if it passes, so the list can't go stale. Of mooneye's 75 acceptance ROMs, 66 are for a DMG with an A, B or C chip, by the notes in their own source.

Nothing that can be judged without a screen is known to fail.

**What the ROMs found wrong.** The CPU took an interrupt one M-cycle late. It looked at the interrupt lines before fetching an opcode, and the hardware does it in the M-cycle of the fetch, with the opcode already read and then thrown away. Waking from HALT had the same fault: the M-cycle that wakes it is the next opcode's fetch. `rapid_toggle` and `boot_sclk_align` showed it. Both are fixed, with control tests of their own.

**A look ahead.** With a stand-in for LY and VBlank, a bare count of lines that isn't in this repository, all 20 of the ROMs that wait for a VBlank and nothing more passed, and `halt_bug` printed the table of its published screenshot and "Passed". That isn't a result: part 4 has to bring them in with a real PPU.

**What's not judged by any test from outside:**

- **The MBC3 and its clock.** Mooneye has no ROMs for it. The clock's odd cases follow rtc3test's own description. The ROM itself needs a screen and a joypad, so it could join part 4's gates.
- **The MBC5's RAM switch.** Gekkio's reference says it compares all eight bits and the Pan Docs say four. We follow the first.
- **What the CPU sees on a bus that OAM DMA has taken.** We give it the byte the DMA is copying, and lose its writes. The Pan Docs say only that the CPU can't use the bus.
- **The joypad's interrupt, STOP, and an external serial clock.**
- **The registers that aren't there.** The PPU's and the sound's read FF. `unused_hwio` passes for that reason, and has to go on passing when they come.

**What part 4 will find.** `tick` in [src/machine.npk](src/machine.npk) moves everything on by an M-cycle, with a place for the PPU's four dots at its end. VRAM and OAM are plain memory in the machine, OAM DMA writes OAM a byte an M-cycle, and FF40-FF4B but FF46 falls through to "nothing there" in `registers_read` and `registers_write`. The CPU doesn't tell the bus the address of its idle M-cycles yet, which the OAM corruption bug needs.
