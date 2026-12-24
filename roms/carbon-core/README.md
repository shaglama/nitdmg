# CARBON CORE (v1.1) — Clean-Room DMG Game Boy Cartridge for `nitdmg`

**Made with Gemini 4 Carbon**

`CARBON CORE` is a 100% clean-room, hardware-accurate **32 KiB Sharp SM83 / original Game Boy (`DMG-01`)** side-scrolling jetpack action-platformer and built-in hardware verification suite purpose-built for bundling and regression-testing the **`nitdmg`** emulator.

It uses **Cartridge Type `$00` (`ROM ONLY`, 32 KiB linear `$0000-$7FFF`)** so `nitdmg` can boot and play it from day one before MBC bank controllers are wired up, while exercising every core DMG subsystem: CPU/ALU/BCD `DAA`, VBlank & dual-stage `STAT LYC` raster interrupts, horizontal BG ring-buffer streaming, Window HUD masking, HRAM OAM DMA, `OAMF_XFLIP` metasprites, hardware Timer interrupts, two-nibble `P1` Joypad matrix polling, and a 4-channel chiptune & priority SFX engine.

## Cartridge Checksums & Header Logo Toggle (`BOOT_LOGO`)

By default (`make` / `BOOT_LOGO=0`), the build runs **`rgbfix -f hg -p 0xFF -t "CARBON CORE"`**, fixing only the header (`$014D`) and global (`$014E-$014F`) checksums while keeping `$0104-$0133` as **48 `$00` bytes** (zero Nintendo boot logo bytes in the distributed ROM). Emulators that skip or allow zeroed logo bytes in `$0104-$0133` (`nitdmg`, SameBoy, PyBoy) boot and play it directly.

If you want to build a copy that boots through the physical DMG-01 hardware boot ROM logo check on a real Game Boy flashcart, rebuild at any time with **`make BOOT_LOGO=1`** (or **`make hardware`**), which switches to `rgbfix -v` (`-f lhg`). Switching back with **`make`** (or **`make dist`**) automatically re-links from `build/main.o` and re-applies `rgbfix -f hg` without requiring `make clean`.

| Field | Default `nitdmg` Build (`BOOT_LOGO=0`) | Physical Hardware Build (`BOOT_LOGO=1`) |
| :--- | :--- | :--- |
| **ROM Filename** | `carbon-core.gb` | `carbon-core.gb` |
| **ROM Size** | `32,768` bytes (`32 KiB`, `$0000-$7FFF`) | `32,768` bytes (`32 KiB`, `$0000-$7FFF`) |
| **Header Logo (`$0104-$0133`)** | `48` bytes of `$00` (`rgbfix -f hg`) | Populated by `rgbfix -v` (`-f lhg`) |
| **Cartridge Header Title (`$0134`)** | `CARBON CORE` | `CARBON CORE` |
| **Cartridge Type (`$0147`)** | `$00` (`ROM ONLY` — no MBC required) | `$00` (`ROM ONLY` — no MBC required) |
| **CGB / SGB Flags (`$0143`, `$0146`)** | `$00`, `$00` (Pure DMG) | `$00`, `$00` (Pure DMG) |
| **Header Checksum (`$014D`)** | `$2A` (verified via `rgbfix -f hg`) | `$2A` (verified via `rgbfix -v`) |
| **Global Checksum (`$014E-$014F`)** | `$29AA` | `$3EF0` |
| **SHA-256 (`carbon-core.gb`)** | `bf473f3ae21b90e97ff6ac9720d763403da6c6e0858740f3ba6ceac1db28a79c` | `495784c273178494682fe953c983fad806263bef94845d051ca9a86c086c0c85` |
| **Debug Symbol Table** | `carbon-core.sym` (`495` RGBDS symbols) | `carbon-core.sym` (`495` RGBDS symbols) |
| **License** | Dual **MIT / CC0-1.0** | Dual **MIT / CC0-1.0** |

## Provenance of Graphics & 8x8 Bitmap Font (`Carbon-6 Sans`)

All tile graphics, sprites, level maps, audio wave tables, chiptune patterns, and fonts in `CARBON CORE` are **100% original clean-room works** generated deterministically by `tools/gen_assets.py` (dual-licensed MIT / CC0-1.0):

- **8x8 Printable ASCII Font (`$20..$7F`, `CARBON6_FONT_8X8` in `tools/gen_assets.py`)**: While v1.0 used hand-typed 6x7 2-pixel-stem bitmasks in `tools/gen_assets.py` that visually converged on classic 8-bit serifed forms (such as Commodore 64 / IBM CGA on glyphs like `T`, `L`, `4`, and `0`), **v1.1 replaces the entire 96-glyph table with `Carbon-6 Sans`**, an original industrial sans-serif pixel font authored directly as explicit 8x8 `.`/`#` ASCII art grids in `tools/gen_assets.py`. `Carbon-6 Sans` uses an asymmetric 5x7 grid (2px left vertical stems, 1px right stems, 45-degree octagonal corner chamfers, open-top `4`, center-pip `0`, zero serifs) extruded to 2bpp DMG tiles with a 1px bottom-right shade-1 highlight bevel by `glyph_to_2bpp()`. No bytes or glyph masks come from any third-party BIOS, character ROM, or external font file.
- **160x8 Attribution Plaque (`$EC..$FF`) & 16px Title Banner (`$C0..$D5`)**: Procedurally composited from `MINI_PROPORTIONAL` and `BIG_GLYPHS` ASCII grids in `tools/gen_assets.py`.

## Gameplay & Sectors

Pilot **Unit C-6** through four scrolling subterranean facility sectors to recover scattered **Carbon-6 Isotopic Cores**, unlock each sector's Quantum Exit Portal, and destroy the **24x24 Entropy Reactor Boss** in Sector 4:

1. **Sector 1 — Intake Shaft** (`6` Carbon-6 Cores): Horizontal scrolling, one-way catwalk grates, plasma spike pits, Silicon Patrol Drones, and Magma Mite Crawlers.
2. **Sector 2 — Crystal Lattice** (`7` Carbon-6 Cores): Vertical crystal-truss shafts, mid-air jetpack hover climbs, and coiled Spring Hopper-Bots.
3. **Sector 3 — Foundry Conduit** (`7` Carbon-6 Cores): Molten slag pools, catwalk drop-through bulkheads, and timed Ion-Turrets firing energy orbs across narrow hover corridors.
4. **Sector 4 — Reactor Nexus** (`4` Stabilizer Cores + **Entropy Reactor Boss**): Multi-phase 16-HP armored 24x24 boss encounter with sinusoidal hover sweeps, enraged speed-up below 50% HP, radial energy-orb volleys, screen-shake defeat fireworks, and Victory/Credits roll.

## Controls

| DMG Input | Title Screen | In-Game Action | Diagnostic Mode (`SELECT`) |
| :--- | :--- | :--- | :--- |
| **Left / Right** | — | Run (4.4 fixed-point momentum) | Cycle APU test channel (`CH1`–`CH4`) |
| **Down + A** | — | Drop through one-way catwalk grate (jetpack waits until `A` is released) | — |
| **A Button** | Start Game | Jump; **hold/press in mid-air for Jetpack** | Fire isolated APU test tone |
| **B Button** | — | Fire Phase-Pulse Blaster (up to 3 bolts) | Return to Title Screen |
| **START** | Start Game | Pause / Resume (dims `BGP` palette) | Return to Title Screen |
| **SELECT** | Open **`NITDMG HW TEST`** | — | — |

## `nitdmg` Hardware Subsystem Coverage Matrix

- **SM83 CPU & Flags**: Exercises `POP AF` low-nibble hardwiring (`F & $0F == 0`), 6-digit hardware BCD score addition via `ADD`/`ADC` + `DAA`, signed `ADD SP, e8`, `SWAP`, arithmetic/logical shifts (`SRA`, `SRL`, `RLCA`, `RR`), bit ops (`BIT`), `HALT` + `IME` wakeup, and full ISR `AF`/`HL` flag preservation across asynchronous `TIMA` interrupts. Also checks `LCDC.7` before waiting for `LY >= 144` on boot so `nitdmg` works whether booting through a Boot ROM or jumping straight to `$0100` with LCD off.
- **Dual-Stage `STAT LYC` Raster Split (`$0048`)**:
  - `LY = 0..31`: Distant industrial truss ceiling scrolled at `0.25x` camera speed (`SCX = CameraX >> 2`).
  - `LYC = 31` (waits for Mode 0 HBlank): Switches `rSCX = LOW(CameraX)` for tear-free `1.0x` playfield scrolling across `LY = 32..127`, then chains `rLYC = 127`.
  - `LYC = 127` (waits for Mode 0 HBlank): Clears `LCDCF_OBJON` and zeroes `rSCY` so sprites and explosion screen-shake never bleed into the bottom 16-pixel Window HUD (`LY = 128..143`).
- **VRAM Addressing & VBlank Streaming (`$0040`)**:
  - Uses signed `$8800` addressing (`LCDCF_BG8800`) for BG (`$9800`) and Window (`$9C00`, `WX=7, WY=128`), and unsigned `$8000` addressing for 8x8 OAM sprites (`16x16` metasprites with `OAMF_XFLIP` mirroring + `24x24` 9-sprite boss + `OBP0=$E0`/`OBP1=$C0` palettes).
  - Streams 12-tile vertical columns into `$9800` during VBlank as the 16-bit camera scrolls across 512-pixel (`64`-column) sectors.
- **HRAM OAM DMA (`$FF80` / `$FF46`)**: Executes the 160-M-cycle OAM DMA wait loop strictly from HRAM (`$FF80`) every VBlank.
- **Hardware Timer (`$0050`)**: Runs `rTAC` at `4096 Hz` (`TMA = 188`, `~60.2 Hz` overflow IRQ) with full `AF`+`HL` preservation alongside `rDIV` entropy seeding.
- **4-Channel DMG APU (`$FF10-$FF3F`)**:
  - `CH1`: Pulse A lead synth + hardware pitch-sweep SFX (`rNR10`).
  - `CH2`: Pulse B 25%-duty harmony counter-melody.
  - `CH3`: Custom 32-sample 4-bit resonant saw-triangle bassline loaded into Wave RAM (`$FF30-$FF3F`) with `rNR30` DAC disabled (`$00`) on `TRACK_NONE` (Game Over & HW Test) and before Wave RAM writes.
  - `CH4`: 16-step percussive LFSR noise drums (`kick`/`hat`/`snare`) + priority jetpack thruster hiss and explosion rumble.
- **Built-In Self-Test (`SELECT` on Title Screen)**: Runs automated on-cartridge pass/fail assertions for `1. SM83 ALU/AF`, `2. HRAM OAMDMA` (`$FE00-$FE9F` readback), `3. TIMA/DIV IR`, and `4. STAT LYC IR` (`$03` dual-stage hit mask), plus a 20-column live `P1` Joypad visualizer (`PAD:R L U D A B S T` across columns `1..19`) and isolated `CH1`–`CH4` APU trigger bench.

## v1.1 Changelog (Duet SameBoy/PyBoy Review & Toggleable Boot Logo)

1. **`TimerISR` flag preservation (`src/main.asm`)**: Added `push af` / `pop af` around `inc [hl]` in `TimerISR` so asynchronous 4096 Hz timer interrupts never corrupt `Z`/`N`/`H` flags mid-branch (eliminating `BuildHudBuffers.bcdLoop` WRAM overruns).
2. **`Down+A` catwalk drop-through & jetpack release lockout (`src/main.asm`)**: `Down+A` now advances `wPlayerY` by `+5` pixels (clearing the 4-pixel `IsFloorTileAt` surface), checks both left and right feet (`X+4`, `X+11`) in `CheckStandingOnCatwalk`, and sets `wJetWaitRelease` so holding `A` across `4+` frames never re-ignites the jetpack until `A` is released (allowing clean drop-through at Sector 3's column `48..52` catwalk before column `54`).
3. **Particle explosion rendering (`RenderAllSprites.fxLoop`, `src/main.asm`)**: Replaced `pop af` after `WorldXToScreenB` with `pop de` / `ld a, d` so `Z` visibility from `WorldXToScreenB` is preserved and enemy explosions / boss defeat fireworks render in OAM (`$2A..$2C`).
4. **`TRACK_NONE` CH3 bass DAC silence (`AudioPlayTrack`, `src/audio.asm`)**: Writes `$00` to `rNR30`, `rNR32`, `rNR12`, `rNR22`, and `rNR42` when `A == 0`, preventing hanging CH3 bass notes on Game Over and in `NITDMG HW TEST`.
5. **`X = 248..255` entity-player collision (`CheckEntityTouchesPlayer`, `src/main.asm`)**: Consumes Carry from `LOW(wPlayerX) + 8` via `adc a, 0` before `sub b` so 16-bit signed distance works seamlessly across `X = 248..255`.
6. **`X = 256` enemy projectile crossing (`UpdateEnemyBullets`, `src/main.asm`)**: Sign-extends `VX` into `H` before `add a, b` / `adc a, h` (and reloads `ld a, c` before Y bounds checks) so leftward/rightward enemy orbs cross `$0100 <-> $00FF` without vanishing.
7. **`rOBP0` sprite palette preservation (`src/diag.asm`, `src/main.asm`)**: `RunDiagSuite` now uses `$E0` (`%11100000`) for `rOBP0`, and both `InitTitleScreen` and `LoadCurrentStage` explicitly restore `rOBP0 = $E0` and `rOBP1 = $C0`.
8. **20-column `PAD:` row in `NITDMG HW TEST` (`src/diag.asm`)**: Starts button flags at column `5` and omits the trailing space after the 8th flag (`T` / `-` for `START`), fitting all 8 indicators inside columns `5..19`.
9. **100% button-only 4-sector & 20.9-minute endurance verification (`tools/verify_rom.py`)**: Removed all WRAM pokes; `verify_rom.py` now plays from boot through `NITDMG HW TEST`, all 4 sectors, the Sector 3 col-54 catwalk drop, and the Sector 4 Boss to the Victory screen using pure Joypad inputs, plus runs a `75,000`-frame (`20.9` DMG minutes) randomized button-only endurance test checking `0 <= wPlayerHP <= 5` and valid BCD score digits on every frame.
10. **Original `Carbon-6 Sans` 8x8 font & provenance documentation (`tools/gen_assets.py`, `README.md`)**: Replaced `FONT_1BPP` with explicit 8x8 ASCII grids in `Carbon-6 Sans` and documented its provenance above.
11. **Toggleable header boot logo (`Makefile`, `src/main.asm`)**: Default `make` (`BOOT_LOGO=0`) uses `rgbfix -f hg` leaving `$0104-$0133` as 48 `$00` bytes; `make BOOT_LOGO=1` (`make hardware`) uses `rgbfix -v` to populate `$0104-$0133` for physical Game Boy hardware.

## Building from Source & Running Headless Verification

Requires [RGBDS](https://rgbds.gbdev.io/) (`v1.0.0+`, tested on `v1.0.4`) and Python 3 (`pyboy` + `Pillow` for `verify_rom.py`):

```bash
# Regenerate 2bpp tile assets, Carbon-6 Sans font, & level tables (pre-generated in src/assets.inc)
python3 tools/gen_assets.py

# Build default nitdmg distribution ROM ($0104-$0133 zeroed, `rgbfix -f hg`)
make            # or: make dist / make BOOT_LOGO=0

# Build physical Game Boy hardware-bootable ROM (`rgbfix -v`)
make hardware   # or: make BOOT_LOGO=1

# Run 100% button-only 4-sector playthrough + all regression assertions + 20.9-min random-button fuzz test
python3 tools/verify_rom.py
```
