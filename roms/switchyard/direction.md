# Direction — Sunfall Switchyard

**Mode: small.** One complete playable slice (title, core loop, ending,
restart, sound) built and judged by nitdmg screenshots and scripted
playthroughs, with two solo critic passes over real captures.

## Brief

An original DMG ROM to bundle with nitdmg, distinct from Carbon Core
(jetpack platformer) and Tideglass (mirror puzzle), with the credit
"Made with Muse Wonder Full" in the game, committed and pushed for
review by another model family.

## Probes

- RGBDS 0.4.1 is vendored at `tests/vendor/rgbds/bin/` and assembles,
  links and fixes a test ROM here; no nix, no other RGBDS on PATH, so
  the source sticks to 0.4.1 syntax and rebuilds byte for byte on
  this machine.
- `build/nitdmg` runs headless with scripted keys and PNG shots; its
  Tideglass title shot matches the hash already in the gates.
- Network is up, so SameBoy can be cloned into a scratch folder and
  built as a library for the frame-for-frame comparison the folder
  requires. No assets are downloaded: every tile, letter and sound is
  generated from Python in `tools/` or written in assembly.
- Dimension and stack are fixed by the DMG itself.

## Direction

Two direction passes compared options first. UX/onboarding ranked a
cart-routing yard first (anticipation, complements the reflex
platformer and the static puzzler) ahead of a crate stacker and a
bell-memory game (the last also sits close to an existing electronic
game, which the folder rules bar). Art direction ranked a high-key
sun-bleached desert first — the inverse of Carbon Core's dark sci-fi
and Tideglass's mid-tone sea — ahead of shadow-puppet and forest
identities. The game merges the two winners:

**Sunfall Switchyard.** Cargo carts roll in from a desert tunnel.
Flip three track junctions (LEFT for the yard throat, UP and DOWN
for the far branches) so each cart reaches the depot whose sign
matches its cargo — star, fish, gear or apple. Hold B to brake every
cart while the brake meter lasts; deliveries refill it. Three
misroutes end the day. Finish a five-day week for the ending; the
best score and day are kept in battery RAM. Hints flash beside a
junction a cart needs flipped on the first two days, then fade.

## Waivers

- Full-mode stage waves, concept-sheet and crawl quotas, coverage
  videos and trailer: waived by small mode.
- Downloaded/generated art: waived — every asset is original bitmaps
  drawn in `tools/art.py`, as the folder rules require.
- Bundled font pack: replaced by an original 5x7 pixel font in
  `tools/art.py`, the only kind a DMG tile can hold.
- Fresh sub-agent critics: replaced by two written solo passes over
  nitdmg captures (recorded in `playtest.md`), since the build is
  verified chiefly by deterministic scripted playthroughs and a
  SameBoy frame comparison.
