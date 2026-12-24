#!/bin/sh
# Build everything and run every gate. This is the one command.
#
# It needs git, LLVM 20 (llc, opt, ld.lld) and, for the proofs, z3. The first
# run fetches and builds the compiler and fetches the test set, about 180 MB.
set -eu
. "$(dirname "$0")/common.sh"

scripts/toolchain.sh
vendor=tests/vendor/sm83
[ -d "$vendor/v1" ] && [ "$(git -C "$vendor" rev-parse HEAD)" = "$SM83_COMMIT" ] || say "fetching SingleStepTests/sm83"
fetch_commit "$SM83_REPO" "$SM83_COMMIT" "$vendor"

# Every program is built and run both ways: they must agree.
jobs=
for program in sst control; do
    scripts/build.sh tests/cpu/$program.npk & jobs="$jobs $!"
    scripts/build.sh tests/cpu/$program.npk -O0 & jobs="$jobs $!"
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
if command -v z3 >/dev/null 2>&1; then gate "proofs" scripts/prove.sh
else say "== proofs: SKIPPED, there's no z3 here"; fi
say "== speed"
build/bench || say "the benchmark failed"

[ "$failed" = 0 ] || die "NOT PASSED"
say "all gates passed"
