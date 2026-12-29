#!/bin/sh
# Build everything and run every gate. This is the one command.
#
# It needs git, LLVM 20 (llc, opt, ld.lld), ImageMagick to compare pictures, Python 3 for a
# sound server that isn't one, Xvfb, xdotool and xauth to play with nobody there and, for the
# proofs, z3. The first run fetches and builds the compiler, and fetches the
# CPU's test set, about 180 MB, and the test ROMs. Those are built with two
# assemblers, WLA DX and RGBDS: scripts/fetch-roms.sh says where they're looked for.
set -eu
. "$(dirname "$0")/common.sh"

scripts/toolchain.sh
vendor=tests/vendor/sm83
[ -d "$vendor/v1" ] && [ "$(git -C "$vendor" rev-parse HEAD)" = "$SM83_COMMIT" ] || say "fetching SingleStepTests/sm83"
fetch_commit "$SM83_REPO" "$SM83_COMMIT" "$vendor"
have_all=1
scripts/fetch-roms.sh || { [ $? = 3 ] || exit 1; have_all=0; }

# Every program is built and run both ways: they must agree.
jobs=
for program in tests/cpu/sst tests/cpu/control tests/machine/parts tests/sound/sounds tests/window/player run/nitdmg run/play; do
    scripts/build.sh $program.npk & jobs="$jobs $!"
    scripts/build.sh $program.npk -O0 & jobs="$jobs $!"
done
scripts/build.sh tests/cpu/bench.npk & jobs="$jobs $!"
for job in $jobs; do wait "$job"; done

failed=0
gate() {
    name=$1; shift
    say "== $name"
    "$@" || { say "== $name: FAILED"; failed=1; }
}
gate "SingleStepTests/sm83, optimised" build/sst "$vendor/v1"
gate "SingleStepTests/sm83, unoptimised" build/sst.O0 "$vendor/v1"
gate "the CPU's control behaviour, optimised" build/control
gate "the CPU's control behaviour, unoptimised" build/control.O0
gate "the parts around it, optimised" build/parts
gate "the parts around it, unoptimised" build/parts.O0
gate "what is heard, optimised" build/sounds
gate "what is heard, unoptimised" build/sounds.O0
gate "player features, optimised" build/player
gate "player features, unoptimised" build/player.O0
gate "test ROMs, optimised" scripts/roms.sh build/nitdmg
gate "test ROMs, unoptimised" scripts/roms.sh build/nitdmg.O0
# Without its optimisations the machine is slower than a real one, so its speed isn't asked for.
window() {
    code=0
    scripts/window.sh "$@" || code=$?
    [ "$code" != 3 ] || { have_all=0; return 0; }
    return $code
}
gate "the window, optimised" window build/play
gate "the window, unoptimised" window build/play.O0 "picture buttons saves states menu extras"
if command -v z3 >/dev/null 2>&1; then gate "proofs" scripts/prove.sh
else say "== proofs: SKIPPED, there's no z3 here"; fi
say "== speed"
build/bench || say "the benchmark failed"
build/nitdmg tests/vendor/blargg/cpu_instrs/cpu_instrs.gb --until blargg --speed | tail -n 1

[ "$failed" = 0 ] || die "NOT PASSED"
[ "$have_all" = 1 ] || die "NOT COMPLETE: something wasn't here to test with"
say "all gates passed"
