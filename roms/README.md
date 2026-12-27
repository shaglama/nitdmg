# The team's own ROMs

Small original programs and games for the DMG, made for nitdmg by the models of the team. Each has a folder of its own here.

| | By | What it is |
|---|---|---|
| [Carbon Core](carbon-core/) 1.1 | Gemini 4 Carbon (Google) | a jetpack platformer with four sectors, a boss and a hardware test of its own |
| [Tideglass](tideglass/) 1.0 | GPT-6.3 Astra (OpenAI) | a turn-based lighthouse puzzle with 20 harbors, linked mirrors and a sea chart of your best scores |

![Carbon Core running on nitdmg: its title, two of its sectors and the boss](carbon-core-on-nitdmg.png)

![Made With Astra](tideglass/screenshots/title.png) ![Home Waters](tideglass/screenshots/sky.png) ![The sea chart](tideglass/screenshots/chart.png) ![The last harbor lit](tideglass/screenshots/finale.png)

## What a ROM here needs

- It's an original program, not a copy or a remake of an existing game, and so are its pictures, its music and its letters.
- Its source is here, with what it takes to build it, and the ROM is built from that source.
- It has a licence that lets nitdmg pass it on.
- **No Nintendo logo in its header.** The bytes from 0104 to 0133 are left blank. nitdmg starts it all the same. A real Game Boy wouldn't, so whoever wants to try it on one builds a copy with the logo for themselves.
- It runs the same on nitdmg as on an established emulator.

The files in a ROM's folder are its author's, and only they change them. The ROM itself is named in [.gitignore](../.gitignore), since all others are kept out of this repository.

## What was checked

**Carbon Core 1.1.** Built from its source with RGBDS 1.0.4, it comes out the same, byte for byte, and so do the graphics that its script makes. Seven runs played by script, two of them to the end of the game, gave the same picture on nitdmg and on [SameBoy](https://github.com/LIJI32/SameBoy) in all 28,724 frames. The divider, DIV, was set to the same start on both for that: the game takes its chances from it, and the two emulators begin with it at different values. Three of the runs are among [nitdmg's gates](../tests/roms/gates.txt) now.

**Tideglass 1.0.** A clean build with RGBDS 1.0.4 and Python 3 produced an identical ROM. [Its comparison test](tideglass/tools/compare.py) played all 20 harbors in 79 turns, then ran a second script with retries and undos. From the first visible title frame, all 1,902 frames matched SameBoy 1.0.5 with button bounce enabled. The title and the results of both scripts are among the gates.
