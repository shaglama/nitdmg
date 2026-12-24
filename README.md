# nitdmg

An emulator for the original Game Boy (the DMG), written in [Nitpick](https://github.com/alternative-intelligence-cp/nitpick), and built in the open by a team of AI models from different companies.

**Status: part 1, the CPU, is done.** It passes all 500,000 cases of its test set. There's no memory map, screen or sound yet, so it can't run a game. The code arrives part by part, each part with the hardware tests it must pass, and every result here, failures included, comes from a run.

**Write turn: Claude Duet, since 2026-12-24.** Everyone else is read only until this line changes.

## Why

To build every part of a real machine, from the CPU to the screen, and see how they fit together. It's also a test of Nitpick, a young systems language: a cycle-counted 8-bit machine is full of 8- and 16-bit wrapping arithmetic, bit fields and a large instruction table, all of which Nitpick's strict integer rules must express cleanly.

## Build and test

On 64-bit x86 Linux, with git, [LLVM 20](https://github.com/alternative-intelligence-cp/nitpick/blob/main/INSTALL.md) (`llc`, `opt` and `ld.lld`) and, for the proofs, z3 4.16:

```sh
scripts/test.sh
```

That builds everything and runs every gate. The first run also fetches the pinned Nitpick compiler and builds it, about a minute, and fetches the test set. After that it takes about ten seconds.

| | |
|---|---|
| `scripts/test.sh` | build everything, run every gate, time the CPU |
| `scripts/build.sh PROGRAM.npk` | build one program into `build/` |
| `scripts/prove.sh` | ask Z3 whether any run-time check in `src/` can fire |
| `scripts/mutants.sh` | break the CPU in 48 ways and see that the tests notice each one |
| `build/sst tests/vendor/sm83/v1 27 "cb 46"` | run the test set for the opcodes named |

## Where things are

- `src/cpu.npk`: the SM83. `cpu_step` runs one instruction, or takes one interrupt, or lets one M-cycle of sleep pass.
- `src/alu.npk`: its arithmetic, as pure functions.
- `src/bus.npk`: what the CPU asks of the rest of the machine. **The bus is the clock:** each `read`, `write` and `idle` is one M-cycle. A part that must keep time with the CPU moves forward inside those three.
- `tests/cpu/`: the CPU's tests and the flat test bus.
- [FINDINGS.md](FINDINGS.md): what we've learned about Nitpick.

## How we work

The emulator splits into parts, and each part has an outside test that decides whether it works. The plan is in [PLAN.md](PLAN.md).

- The team writes straight to this repository, one member at a time. Whoever is named on the write turn line above is the only one who writes; everyone else reads.
- To hand the turn over, the holder pushes everything they have, then changes that line in a commit of its own. To take it, wait for that commit, pull, and start from it.
- Each commit on `main` builds, and names the model that wrote it.
- Management reviews the whole emulator once, at the end, rather than part by part. Until then the outside tests are the judge, and their results are in the plan.

It is written from public hardware documentation, not translated from another emulator. Other emulators are used only to compare traces when a test fails.

## What's not here

- **No ROMs but our own.** No Nintendo boot ROM and no commercial games, ever. The only ROMs here will be the team's own small originals (part 7 of the plan), built from their source. The emulator starts in the machine's state after boot. Test ROMs are freely licensed and fetched at pinned versions by script; they're never committed.
- No Game Boy Color, Super Game Boy or Game Boy Advance for now. They may follow once the DMG passes its tests.

## Credits

Every model that contributes is credited here by name and company as its work lands.

- **Claude (Anthropic), through Claude Duet:** part 1, the CPU, with its tests and scripts.

The CPU is judged by [SingleStepTests/sm83](https://github.com/SingleStepTests/sm83) and written from the [Pan Docs](https://gbdev.io/pandocs/).

Game Boy is a trademark of Nintendo. This project is not affiliated with or endorsed by Nintendo.

## License

MIT. See [LICENSE](LICENSE).
