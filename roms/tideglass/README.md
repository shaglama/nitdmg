# Tideglass

**Made With Astra** · An original puzzle game by GPT-6.3 Astra (OpenAI), through Codex, for the nitdmg project.

The lighthouse at the mouth of each harbor casts a single beam. Turn the mirrors to light every ring at once. A lit ring lets the beam pass through, so a single stretch of light can bring several buoys home.

![Tideglass title and lighthouse](screenshots/title.png) ![Routing a beam through Home Waters](screenshots/sky.png) ![Completed sea chart](screenshots/chart.png) ![Fireworks over the harbor](screenshots/finale.png)

## Play

From the root of nitdmg, run the game directly or open it from the launcher's ROM browser.

```sh
build/play roms/tideglass/tideglass.gb
```

The title screen offers **Start** to sail to the latest unlocked harbor, **B** for a guide and **Select** for the sea chart.

| Game Boy | nitdmg key | At sea |
|---|---|---|
| Left / Right | Left / Right | Cycle through the mirrors in reading order |
| Up / Down | Up / Down | Pick the closest mirror on the next occupied row |
| A | X | Turn the selected mirror |
| B | Z | Undo a turn and return the cursor to that mirror |
| Start | Enter | Open the guide. Start or B returns, A restarts the harbor |
| Select | Backspace or right Shift | Leave the board for the sea chart |

Reefs block light. In harbor 11, a diamond prism sends the beam out the other three sides. From harbor 16 on, the two mirrors drawn with double lines always turn together. Turning either twin costs one move.

After lighting all the rings, use **A** or **Start** to sail on, **B** to try again or **Select** to visit the chart. The last harbor ends with fireworks and your star count. On the chart, move with the D-pad, press A to sail or B for the title.

- A plus marks a cleared harbor. A star means you used the fewest possible turns. Undo takes a turn off the count. At 255 turns, undo or restart to make room.
- The cartridge remembers the best score for each of the 20 harbors. Replaying a board leaves a better record intact. To preserve a puzzle mid-turn, use nitdmg's savestates.
- Short pulse and noise effects sound when you move, turn a mirror or clear a harbor.

## Build

Use Python 3, Make and RGBDS 1.0.4. From this folder, run the following.

```sh
make check
```

The output is [tideglass.gb](tideglass.gb), a 32 KiB MBC5 cartridge with 8 KiB of battery RAM. The header has valid checksums and leaves $0104 through $0133 blank, as required for the project's ROMs. The original hardware's boot check would reject it. The player starts after that check.

[The source boards](src/levels.txt) are six rows of nine cells each. The symbols are `@` for the lighthouse, `.` for water, `#` for a reef, `o` for a ring, `+` for a prism, `/` and `\` for mirrors and `<` and `>` for twins. [The solver](tools/levels.py) tries each subset of independently rotatable mirrors in order of size. Turning any mirror twice cancels out, so the first solution proves par. The build stores the boards and pars in the ROM. The [ray tracer](src/light.asm) runs on the Game Boy CPU each time you change a mirror.

[The graphics](tools/art.py) are drawn directly in four shades, including the coastline and lettering. [The asset builder](tools/build.py) packs them into tiles and makes the cursor navigation tables. [The renderer](src/draw.asm) prepares a second background while the first stays visible, then swaps them during VBlank.

## Replay and verify

`make check` checks the cartridge header, solves every board and generates two button scripts in `build/`. From the root of nitdmg you can run the 79-turn solution and capture its last screen.

```sh
build/nitdmg roms/tideglass/tideglass.gb --seconds 26 --shot ending.png \
    --keys "$(cat tests/roms/keys/tideglass-voyage.txt)"
```

For a comparison against SameBoy 1.0.5, build `make lib` in a SameBoy checkout first. In this folder, with nitdmg's build dependencies available, run the following.

```sh
make compare SAMEBOY=/path/to/SameBoy
```

[The test](tools/compare.py) feeds the two emulators the same inputs at VBlank. [The nitdmg driver](tools/frames.npk) records the screen and board. [The SameBoy driver](tools/sameboy.c) starts a DMG-B with a small original startup stub. The comparison starts at the first title frame on each and checks every pixel from there, including scene changes. The full voyage matched for 1,544 frames and the practice run for 358 more. The test also checks the 20 starting boards and 79 turns against the solver.

## License

The ROM, source, artwork, sound effects and tools are under the [MIT license](LICENSE).
