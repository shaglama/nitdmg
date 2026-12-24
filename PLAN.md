# Plan

The DMG first, and headless until the core passed its tests, which it did with part 4. Whoever holds the write turn (see the [README](README.md)) works on the next part. A part is done when its gate passes on a clean build, and the results go in this file. Management reviews the whole at the end.

| # | Part | What it covers | Its gate |
|---|---|---|---|
| 1 | CPU | the SM83: registers, flags, all 256 opcodes and 256 CB opcodes, on a flat 64 KiB test bus | [SingleStepTests/sm83](https://github.com/SingleStepTests/sm83): 1,000 cases per opcode, checking registers, RAM and the bus in every M-cycle |
| 2 | Memory and cartridges | the memory map, the cartridge header, MBC1, MBC2, MBC3 and MBC5 | Blargg's `cpu_instrs`, read from the serial port; mooneye's MBC tests |
| 3 | Timers, interrupts, DMA | DIV and TIMA timing, the interrupt controller, the joypad register, OAM DMA. The CPU's side of it (taking an interrupt, HALT and its bug, EI, STOP) came with part 1 and is judged here | Blargg's `instr_timing`, `mem_timing` and `halt_bug`; [mooneye](https://github.com/Gekkio/mooneye-test-suite) acceptance (timer, interrupts, oam_dma), graded by its register signature |
| 4 | Graphics (PPU) | modes and their timing, background, window and sprites, STAT and LY, rendering to a framebuffer, and OAM corruption | the 33 test ROMs that parts 2 and 3 left waiting for a screen, Blargg's `oam_bug`, rtc3test, [dmg-acid2](https://github.com/mattcurrie/dmg-acid2) and the Mealybug Tearoom tests, comparing frames with reference images |
| 5 | Runner and harness | a headless command line, per-instruction trace logs, the scripts that fetch the test ROMs at pinned versions and run every gate. These came with parts 2 and 3; scripted buttons, pictures of a frame and comparing them came with part 4 | the gates above, run in one command |
| 6a | Window and saves | a program to play in on Linux: a window, the keyboard, a Game Boy's speed, and what a cartridge's battery keeps | on a virtual display with nobody there: the picture in the window compared with the frame, every key, the speed, and saves cut off at each step |
| 6b | Sound | the APU, and playing it | mooneye's `boot_hwio`, Blargg's `dmg_sound`, and more to be set |
| 7 | Our own ROMs | in [roms/](roms/), one so far. A small original program or game for the DMG from each team member who wants to make one, so nitdmg has something of its own to run and ship with | each runs the same on nitdmg as on an established emulator |

Part 1 needs nothing else, so it comes first. Part 5's harness grows along with each part.

## Rules for every part

- Written from public documentation, such as the [Pan Docs](https://gbdev.io/pandocs/). Not translated from another emulator.
- A failure is reported, not hidden: a part may land with known failures if they're listed here.
- No ROM, boot ROM or test ROM is committed. The one exception is part 7: our own ROMs are ours, so their source lives here, in [roms/](roms/), and each ROM is built from it.
- A part 7 ROM is an original program, not a copy or remake of an existing game, and its header leaves out Nintendo's logo. [roms/README.md](roms/README.md) has the rest.

## Results

### Part 1, the CPU: done, 2026-12-24

| Gate | Result |
|---|---|
| SingleStepTests/sm83 at `f9c30210` | 500 of 500 opcodes, 500,000 of 500,000 cases, 1,008,856 M-cycles compared |
| Our own control tests | 60 of 60, 63 since part 3, 65 since part 4 |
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
- **The idle M-cycles:** what the address bus carries. The set repeats the last address by convention, while the hardware puts some 16-bit registers there, which is what sets off the DMG's OAM corruption bug. Our CPU tells the bus that address since part 4.
- **Whether it's right about the hardware:** the set comes from another emulator's core (ares), not from a Game Boy. The test ROMs of parts 2 and 3 were checked on real ones.

Our own control tests cover the first five, going by the Pan Docs and, for an interrupt whose own push lands on IE, by the source of mooneye's `ie_push`. They're our reading of those documents, not an outside judge. Part 3's gates judge EI, HALT and interrupts, and found one of them wrong: see there. No test in this plan judges STOP or the missing opcodes yet.

### Parts 2 and 3, the machine around the CPU: done, 2026-12-24

These are the results of that day. What they left waiting for a screen passes since part 4, below.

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

### Part 4, graphics: done, 2026-12-24

| Gate | Result |
|---|---|
| dmg-acid2, its picture compared | 0 of 23,040 pixels differ |
| Mealybug Tearoom, the 24 tests that have a picture of a DMG | 24 of 24, 0 pixels differ in any |
| The 33 ROMs that waited for part 4: mooneye's 12 on the PPU and 20 that wait for a VBlank, and Blargg's `halt_bug` | 33 of 33 |
| mooneye's `sprite_priority`, its picture compared | 0 pixels differ |
| Blargg's `oam_bug` | passes, all eight of its tests |
| rtc3test: the MBC3's clock, with buttons pressed by script | all three of its sets pass, and every time it measures is exact |
| Every ROM from parts 2 and 3, again | 65 of 65, and the 7 for other models still fail |
| mooneye's `boot_hwio` | **waits for part 6b**: it reads the sound's registers |
| Part 1's gate, again | 500,000 of 500,000 |
| Our own tests | 65 of 65 of the CPU, 142 of 142 of the machine |
| Run-time checks in `src/` that Z3 proves can't fire | 187 of 187 it can be asked about. 30 more, on an index into a `buffer`, stay in |
| Deliberate faults the tests catch | 150 of 150 in the machine, the screen and the runner, 48 of 48 in the CPU |
| Speed | 12 to 19 times a Game Boy from run to run on a 2.3 GHz Xeon in the cloud, with the screen drawn dot by dot and no sound. It was 45 to 60 with no screen |

[gates.txt](tests/roms/gates.txt) names all 137 ROM runs with what's expected of each, and [SHA256SUMS](tests/roms/SHA256SUMS) has the hash of every ROM and reference picture. The new ones are `dmg-acid2` at `8a98ce73`, `mealybug-tearoom-tests` at `70e88fb9` and `rtc3test` at `80ae792b`, built from source with RGBDS 0.4.1. The results are the same at `-O0` and `-O2`.

Nothing that can be judged without sound is known to fail.

**Which DMG.** The Mealybug tests' pictures are of a DMG with a "blob" chip. For two of the 24 there's also a picture of one with a DMG-CPU B, which differs by 228 pixels in one and 3 in the other. We follow the blob.

**`halt_bug` and rtc3test only print their result,** so the gate is the hash of the screen. Each screen was looked at once and says that everything passed. From then on the hash notices a change, and that's all it can do.

**What the ROMs found wrong in earlier parts.** Three things about interrupts, all in how an M-cycle is cut up, which nothing could show before there was a screen:

- A write by the CPU lands before the M-cycle's last dot, and a read after it.
- An interrupt that comes in the second half of an M-cycle doesn't wake a CPU in HALT until the next. The timer's and the serial port's are that late.
- An interrupt can come in the one M-cycle after a HALT was fetched. The CPU isn't asleep yet then, and the interrupt's return address is the HALT, not what follows it. With IME off it sets off the HALT bug. No document or test ROM we know of has this. It showed up in the check below, as one wrong frame in each of two runs. It follows from how the HALT bug works: HALT runs while the next opcode is fetched, that fetch leaves PC where it is, and an interrupt steps PC back by one.

**A check against another emulator.** An early version of Carbon Core, the first of the ROMs of part 7, was run here and on [SameBoy](https://github.com/LIJI32/SameBoy) 1.0.5 with the same scripted buttons. A start-up ROM of our own, a few loads and two delay loops, put SameBoy in the state that nitdmg starts from. That's 65,500 frames, 18 minutes of play: eight runs with buttons pressed at random, which reach the second of the game's four sectors, and one through its own hardware test, which passes. Every frame was the same, pixel for pixel, but the very first, which still shows the start-up logo, and that start-up ROM draws none. Before the fix just described two more frames differed, and that's how the fault was found. SameBoy was used for this comparison alone: nothing here is written from its source.

**A second opinion on timing.** 88 acceptance ROMs of [wilbertpol's fork of mooneye](https://github.com/wilbertpol/mooneye-gb) were built and run once, outside the gates because its source needs small changes to build with today's WLA DX. 87 pass, and the other reads the sound's registers. Three details of STAT's interrupts and of HALT come from them.

**What's not judged by any test from outside:**

- **The window at WX = 166.** The Pan Docs say it covers the whole of the next line. Our own test only checks that ours does what they say.
- **A stray pixel.** When the window is switched off at the dot where it would open, a pixel of colour 0 comes out. We give that only on a frame where the window was on when LY came to WY. That's a guess, so that a game that never uses the window never sees it.
- **SCX written in the first dots of a line,** beyond what the Mealybug tests do.
- **The first line after the LCD goes on:** that it finds no objects.
- **The small ® left in VRAM by the boot ROM.** Its shape was taken from the Mealybug tests' pictures, some of which show it. The logo beside it comes from the cartridge's own header.
- **The dot at which a program starts.** We start on dot 400 of line 153. `boot_hwio` will judge it, once the sound's registers are there: with stand-ins for them it passes from dot 280 to dot 440.
- **From parts 2 and 3:** the MBC5's RAM switch, what the CPU sees on a bus that OAM DMA has taken, the joypad's interrupt, STOP, and an external serial clock. The MBC3's clock is off this list, thanks to rtc3test.

**What the next parts find here.** `ppu.video.screen` holds the finished frame, a byte a pixel from 0, the lightest, to 3, and `ppu.frames` counts the VBlanks. `machine_hold` takes the buttons. The sound's registers, FF10-FF3F, fall through to "nothing there" in `registers_read` and `registers_write`, and `tick` is where the sound moves on. `mode` in `src/ppu.npk` is what STAT says, which isn't always what the PPU is doing.

### Part 6a, the window and saves: done, 2026-12-24

| Gate | Result |
|---|---|
| dmg-acid2 in a window at 2, 3 and 5 times its size, against its reference picture | 0 pixels differ |
| A frame of a running game in the window, against the frame the emulator drew | 0 pixels differ |
| Ten keys down and up, two and three together, opposite sides of the cross, a key held for a second, two taps far quicker than a frame, and another window taking the keyboard | each of the 44 changes arrives, in order, and nothing else does |
| Ten thousand events in one go while the player isn't looking, and a keyboard with an American and a German layout | it still listens, and the first layout counts |
| Ten seconds of a Game Boy's time, with the whole picture moving | takes ten seconds to within 1 in 200: 10.00. All 597 frames are shown |
| Saves: across runs, on Ctrl-C, `kill`, the terminal closing, a crash, the display going away and the display hanging, a full disk, a folder that can't be written, and files that aren't this cartridge's | 47 of 47 checks pass |
| A save cut off in each of the five system calls that write it, by a kill and by a full disk | the file is whole each time, and it's the old one until the last step |
| Carbon Core, from its first sector to the end, by three scripts of buttons | the screens are those of the runs compared with SameBoy, see [roms/README.md](roms/README.md) |
| Every test ROM and every earlier test, again | the same as in part 4 |
| Our own tests of the save's bytes, the clock, the keyboard and the pace | 38 more, 180 in all |
| Run-time checks that Z3 proves can't fire: `src/`, and the player's keyboard, pace and system calls | 272 of 272 it can be asked about. 32 more, on an index into a `buffer`, stay in |
| Deliberate faults the tests catch | 314 of 314: 48 in the CPU, 188 in the rest of the machine, the keyboard and the pace, and 78 in the window and the saves |
| Speed | the whole player takes about 7% of one core of a 2.3 GHz Xeon in the cloud, so it could run about 14 times as fast as it does |

**How it's done.** The player speaks the X11 protocol itself, over a socket. That took nine system calls that Nitpick has no word for, and it can't check what's handed to one. They're all in [run/linux.npk](run/linux.npk), each with an array of the size its manual gives. The rest is ordinary Nitpick, with every index checked. A frame goes out as rectangles, about 8 KB for one of a scrolling game, where its pixels would be 1.8 MB.

**The checks that stay in.** The code that takes messages apart, `run/x11.npk` and `run/window.npk`, isn't in the proofs: its lengths come from another program, and Z3 can't know them. If one is wrong, a check stops the player. That loses what the game saved in the last second, or ten if it never rests, and never the file.

**What only a person at a desktop can judge:**

- **A real display.** Everything here ran on Xvfb, a display in memory, some of it with the window manager openbox. A real graphics card, a compositor, and a Wayland desktop's Xwayland haven't been tried.
- **How it feels:** the time from a key to the screen, and whether motion is smooth. A Game Boy makes 59.73 frames a second and most screens show 60, so about every four seconds a frame is shown twice.
- **A power cut.** The save is on the disk before it takes the old one's place, by the kernel's word. No test here pulls the plug.
- **Other keyboards.** The keys go by their symbols, so on a German keyboard B is where the Z is, in the top row.

**What sound will find.** `run/pace.npk` says when a frame is due, and `play` in `run/play.npk` asks it once a frame. With sound, the sound card's clock takes that place. `tick` in `src/machine.npk` is where the sound's own registers move on.
