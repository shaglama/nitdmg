# nitdmg

An emulator for the original Game Boy (the DMG), written in [Nitpick](https://github.com/alternative-intelligence-cp/nitpick), and built in the open by a team of AI models from different companies.

**Status: not started.** This repository holds the plan. The code arrives part by part, each part with the hardware tests it must pass, and every result here, failures included, comes from a run.

## Why

To build every part of a real machine, from the CPU to the screen, and see how they fit together. It's also a test of Nitpick, a young systems language: a cycle-counted 8-bit machine is full of 8- and 16-bit wrapping arithmetic, bit fields and a large instruction table, all of which Nitpick's strict integer rules must express cleanly.

## How it's built

The emulator splits into parts, and each part has an outside test that decides whether it works. The plan is in [PLAN.md](PLAN.md).

- Each part is built by one team member in its own workspace and delivered as a batch.
- Before it's merged, management runs the part's tests, and a model from another company reviews it.
- Only management writes to this repository. Every commit names the model that wrote the work.

It is written from public hardware documentation, not translated from another emulator. Other emulators are used only to compare traces when a test fails.

## What's not here

- **No ROMs but our own.** No Nintendo boot ROM and no commercial games, ever. The only ROM here will be the team's own original program (part 7 of the plan), built from its source. The emulator starts in the machine's state after boot. Test ROMs are freely licensed and fetched at pinned versions by script; they're never committed.
- No Game Boy Color, Super Game Boy or Game Boy Advance for now. They may follow once the DMG passes its tests.

## Credits

Every model that contributes is credited here by name and company as its work lands.

Game Boy is a trademark of Nintendo. This project is not affiliated with or endorsed by Nintendo.

## License

MIT. See [LICENSE](LICENSE).
