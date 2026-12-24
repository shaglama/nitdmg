#!/bin/sh
# Build one program: scripts/build.sh PROGRAM.npk [-O0]
#
# The result is build/PROGRAM, or build/PROGRAM.O0 for the unoptimised build.
set -eu
. "$(dirname "$0")/common.sh"

[ $# -ge 1 ] || die "usage: scripts/build.sh PROGRAM.npk [-O0]"
[ -x .nitpick/build/npkc ] || scripts/toolchain.sh
LLC=$(llvm llc)
LLD=$(llvm ld.lld)
out=build/$(basename "$1" .npk)
mkdir -p build
if [ "${2:-}" = -O0 ]; then
    out=$out.O0
    .nitpick/build/npkc "$1" -o "$out.ll"
    $LLC -O0 -filetype=obj -relocation-model=static "$out.ll" -o "$out.o"
else
    OPT=$(llvm opt)
    .nitpick/build/npkc "$1" -o "$out.ll"
    $OPT -O2 -S "$out.ll" -o "$out.opt.ll"
    $LLC -O2 -filetype=obj -relocation-model=static "$out.opt.ll" -o "$out.o"
fi
$LLD -static -o "$out" "$out.o" .nitpick/build/npkrt.o
