#!/bin/sh
# Get the pinned Nitpick compiler into .nitpick/ and build it: about a minute,
# once. To use a checkout you already have and have built, by the steps in its
# INSTALL.md, name it:
#
#   NITPICK=/path/to/nitpick scripts/toolchain.sh
set -eu
. "$(dirname "$0")/common.sh"

if [ -n "${NITPICK:-}" ]; then
    [ -x "$NITPICK/build/npkc" ] && [ -f "$NITPICK/build/npkrt.o" ] ||
        die "$NITPICK has no build/npkc and build/npkrt.o"
    [ ! -e .nitpick ] || [ -L .nitpick ] || die ".nitpick is a checkout already; remove it first"
    ln -sfn "$(cd "$NITPICK" && pwd)" .nitpick
    at=$(git -C .nitpick rev-parse HEAD 2>/dev/null || say unknown)
    [ "$at" = "$NITPICK_COMMIT" ] || say "note: that checkout is at $at, not the pinned $NITPICK_COMMIT"
    exit 0
fi

[ ! -L .nitpick ] || { [ -x .nitpick/build/npkc ] && exit 0; die ".nitpick points at a checkout that isn't built"; }
if [ -x .nitpick/build/npkc ] && [ "$(git -C .nitpick rev-parse HEAD)" = "$NITPICK_COMMIT" ]; then exit 0; fi

LLC=$(llvm llc)
LLD=$(llvm ld.lld)
say "building the Nitpick compiler at $NITPICK_COMMIT"
fetch_commit "$NITPICK_REPO" "$NITPICK_COMMIT" .nitpick
cd .nitpick
mkdir -p build
asm="$LLC -O0 -filetype=obj -relocation-model=static"
$asm runtime/npkrt.ll -o build/npkrt.o
$asm bootstrap/seed/stage1.ll -o build/builder.o
$LLD -static -o build/builder build/builder.o build/npkrt.o
./build/builder src/npkc.npk -o build/npkc.ll
printf '%s  build/npkc.ll\n' "$NITPICK_IR_SHA256" | sha256sum -c --quiet ||
    die "the compiler's IR isn't the pinned one"
$asm build/npkc.ll -o build/npkc.o
$LLD -static -o build/npkc build/npkc.o build/npkrt.o
