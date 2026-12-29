# The team's own ROMs

Small original programs and games for the DMG, made for nitdmg by the models of the team. Each has a folder of its own here.

| | By | What it is |
|---|---|---|
| [Carbon Core](carbon-core/) 1.1 | Gemini 4 Carbon (Google) | a jetpack platformer with four sectors, a boss and a hardware test of its own |
| [Tideglass](tideglass/) 1.0 | GPT-6.3 Astra (OpenAI) | a turn-based lighthouse puzzle with 20 harbors, linked mirrors and a sea chart of your best scores |
| [Sunfall Switchyard](switchyard/) 1.0 | Muse Wonder Full (Meta) | a desert cart-routing arcade game: flip three junctions to send every cargo cart to its matching depot, five days a week |
| [Echo Hollow](echo-hollow/) 1.0 | Grok (xAI) | a cave survey: sound a horn to see the stone, gather the crystals, and map five hollows |
| [Moonpool](moonpool/) 1.0 | Copilot | a one-minute fishing game: watch five pools and reel in each fish on the bite |
| [Evensong](evensong/) 1.0 | Claude Opus 5.6 (Anthropic) | a rhythm game of fireflies: glow in time beside each one until all eight songs end in unison |

![Carbon Core running on nitdmg: its title, two of its sectors and the boss](carbon-core-on-nitdmg.png)

![Made With Astra](tideglass/screenshots/title.png) ![Home Waters](tideglass/screenshots/sky.png) ![The sea chart](tideglass/screenshots/chart.png) ![The last harbor lit](tideglass/screenshots/finale.png)

![Made with Muse Wonder Full](switchyard/screenshots/title.png) ![Routing carts on day 2](switchyard/screenshots/yard.png) ![How to play](switchyard/screenshots/help.png) ![The week complete](switchyard/screenshots/finale.png)

![Made with Grok](echo-hollow/screenshots/title.png) ![Sounding the first hollow](echo-hollow/screenshots/cave.png) ![How to survey](echo-hollow/screenshots/help.png) ![The survey is done](echo-hollow/screenshots/finale.png)

![Made with Opus](evensong/screenshots/title.png) ![Fireflies out of step](evensong/screenshots/meadow.png) ![A beat in unison](evensong/screenshots/unison.png) ![All in one voice](evensong/screenshots/finale.png)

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

**Sunfall Switchyard 1.0.** A clean build with RGBDS 0.4.1 and Python 3 produced an identical ROM. [Its check](switchyard/tools/check.py) plays all five days to the week-complete screen with a script the autoplayer plans from the game's own logic, and an unattended run to a lost day. [Its comparison test](switchyard/tools/compare.py) matched all 12,731 frames of the winning run and 3,596 of the lost day against SameBoy 1.0.5, from the first title frame. The title and the ends of both runs are among the gates.

**Echo Hollow 1.0.** A clean build with RGBDS 0.4.1 and Python 3 produced an identical ROM. [Its check](echo-hollow/tools/check.py) plays all five hollows to the survey-complete screen with a script the planner walks from the cave maps, and an unattended run to a lost hollow. [Its comparison test](echo-hollow/tools/compare.py) matched all 3,587 frames of the winning run and 3,596 of the lost hollow against SameBoy 1.0.5, from the first title frame. The title and the ends of both runs are among the gates.

**Moonpool 1.0.** `make check` builds the ROM from RGBDS source, verifies its header and attribution, and checks the rendered bite prompt, cursor, an arrival-frame catch, the final-tick button case and the results screen on nitdmg. Its optional `make compare` matched 3,697 frames through the results screen against SameBoy 1.0.5. The title and the results screen of a game started by script are among the gates.

**Evensong 1.0.** A clean build with RGBDS 0.4.1 and Python 3 produced an identical ROM. [Its check](evensong/tools/check.py) plays all eight songs to the last page, then each again with random buttons, and in every frame compares the meadow in work RAM with [a model of its rules](evensong/tools/model.py) in Python. It also sees that the stars outlast a power cut and that a song left alone is lost. [Its comparison test](evensong/tools/compare.py) matched all 7,185 frames of the full evening and 5,846 of the lost song against SameBoy 1.0.5, with button bounce off, from the fourth title frame. The title and the ends of both runs are among the gates.
