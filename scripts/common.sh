# Shared by the scripts here: the versions this project is pinned to, and LLVM.

# The Nitpick compiler: a commit of its main branch, and the SHA-256 of the
# LLVM IR it makes of itself, which is the same on every machine.
NITPICK_REPO=https://github.com/alternative-intelligence-cp/nitpick.git
NITPICK_COMMIT=f3143f6549a9680c60dab31c4f8e60c7b2386e7b
NITPICK_IR_SHA256=65d94846d854989d0db91d3b7d2a0ec87a54f3882c8211a6808c61288b6cac19

# The CPU's test set.
SM83_REPO=https://github.com/SingleStepTests/sm83.git
SM83_COMMIT=f9c30210245dd691661db39f5ace022c465ecc2f

cd "$(dirname "$0")/.."

say() { printf '%s\n' "$*"; }
die() { say "$*" >&2; exit 1; }

# LLVM 20, under its versioned names or its plain ones.
llvm() {
    for name in "$1-20" "$1"; do
        if command -v "$name" >/dev/null 2>&1 &&
           "$name" --version 2>/dev/null | grep -Eq '(version|LLD) 20\.'; then
            printf '%s' "$name"
            return 0
        fi
    done
    die "LLVM 20's $1 is needed. Nitpick's INSTALL.md says where to get it."
}

# fetch_commit REPO COMMIT DIRECTORY -- just that commit, and check it's the one there.
fetch_commit() {
    if [ ! -d "$3/.git" ]; then
        mkdir -p "$3"
        git -C "$3" init -q
        git -C "$3" remote add origin "$1"
    fi
    if [ "$(git -C "$3" rev-parse -q --verify HEAD 2>/dev/null)" != "$2" ]; then
        git -C "$3" fetch -q --depth 1 origin "$2"
        git -C "$3" checkout -q --detach FETCH_HEAD
    fi
    [ "$(git -C "$3" rev-parse HEAD)" = "$2" ] || die "$3 is not at $2"
}

# The test ROMs. Blargg's come built. Mooneye's are built here from their source,
# with the WLA DX assembler: 10.8 made the ROMs in tests/roms/SHA256SUMS.
BLARGG_REPO=https://github.com/retrio/gb-test-roms.git
BLARGG_COMMIT=c240dd7d700e5c0b00a7bbba52b53e4ee67b5f15
MOONEYE_REPO=https://github.com/Gekkio/mooneye-test-suite.git
MOONEYE_COMMIT=31510e12eea6286d36eea060a6adde755e1067aa
NIXPKGS_COMMIT=1e69be93f90631933f1b6cb823bc985c152d2575
