#!/usr/bin/env bash
# .github/ci/setup-tools.sh TOOLS_DIR
#
# Gets every tool nitdmg's gates need onto a GitHub-hosted Ubuntu 24.04 runner, from the pins in
# .github/ci/pins.env, and writes TOOLS_DIR/env.sh for the next step to source. Everything downloaded is
# checked against its sha256 before use, on a cache hit too. The Nitpick compiler, RGBDS 0.4.1 and
# WLA DX 10.8 are built from source at their pinned versions; the compiler's IR, npkc, npkrt.o and the
# Z3 4.16.0 binary must match their pinned hashes.
#
# NITDMG_CI_SKIP_APT=1 still fetches and checks the LLVM packages, but skips sudo apt-get install, and
# uses the LLVM 20.1.8 tools already on PATH (for a local trial run without root); their version is
# still asserted.
set -euo pipefail

T="$(mkdir -p "$1" && cd "$1" && pwd)"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../.." && pwd)"
# shellcheck source=pins.env
source "$HERE/pins.env"

say() { echo "[setup] $*"; }
die() { echo "[setup] error: $*" >&2; exit 1; }
check_sha() { # file sha256
    local got
    got="$(sha256sum "$1" | cut -d' ' -f1)"
    [[ "$got" == "$2" ]] || die "$1: sha256 $got, expected $2"
}
fetch() { # url file sha256: download unless a good copy is already there
    if [[ -f "$2" ]] && [[ "$(sha256sum "$2" | cut -d' ' -f1)" == "$3" ]]; then return 0; fi
    curl -fsSL --retry 3 -o "$2.part" "$1"
    check_sha "$2.part" "$3"
    mv "$2.part" "$2"
}

# Keep pins.env in lockstep with scripts/common.sh.
if [[ -f "$REPO_ROOT/scripts/common.sh" ]]; then
    common_commit="$(sed -n 's/^NITPICK_COMMIT=//p' "$REPO_ROOT/scripts/common.sh")"
    common_ir="$(sed -n 's/^NITPICK_IR_SHA256=//p' "$REPO_ROOT/scripts/common.sh")"
    [[ "$common_commit" == "$NITPICK_COMMIT" ]] || die "pins.env NITPICK_COMMIT ($NITPICK_COMMIT) != scripts/common.sh ($common_commit)"
    [[ "$common_ir" == "$NITPICK_IR_SHA256" ]] || die "pins.env NITPICK_IR_SHA256 ($NITPICK_IR_SHA256) != scripts/common.sh ($common_ir)"
fi

# 1. LLVM 20.1.8 (llc, opt, ld.lld) + Ubuntu runtime/build packages
mkdir -p "$T/debs"
debs=()
while read -r spec; do
    [[ -n "$spec" ]] || continue
    pkg="${spec%%:*}"; sha="${spec#*:}"
    f="$T/debs/${pkg}_${LLVM_DEB_VER}_amd64.deb"
    fetch "$LLVM_POOL/${pkg}_${LLVM_DEB_VER}_amd64.deb" "$f" "$sha"
    debs+=("$f")
done <<< "$LLVM_DEBS"
say "${#debs[@]} LLVM packages fetched and checked"
if [[ "${NITDMG_CI_SKIP_APT:-0}" != "1" ]]; then
    say "installing ${#debs[@]} LLVM packages and system dependencies"
    sudo apt-get update -qq
    sudo apt-get install -y -qq --no-install-recommends "${debs[@]}" \
        imagemagick xvfb xdotool xauth x11-xkb-utils openbox strace \
        bison flex libpng-dev pkg-config cmake unzip >/dev/null
    LLVM_BIN=/usr/lib/llvm-20/bin
else
    llc_cmd="$(command -v llc-20 || command -v llc || true)"
    [[ -n "$llc_cmd" ]] || die "llc-20 or llc is missing from PATH"
    LLVM_BIN="$(dirname "$(readlink -f "$llc_cmd")")"
fi
for t in llc opt ld.lld; do
    [[ -x "$LLVM_BIN/$t" ]] || die "$LLVM_BIN/$t is missing"
    "$LLVM_BIN/$t" --version | grep -q "$LLVM_VERSION" || die "$LLVM_BIN/$t is not LLVM $LLVM_VERSION"
done
say "LLVM $LLVM_VERSION: $LLVM_BIN"
export PATH="$LLVM_BIN:$PATH"
LLC="$LLVM_BIN/llc"; LLD="$LLVM_BIN/ld.lld"

# 2. The Nitpick compiler at NITPICK_COMMIT (INSTALL.md section 3), cached as $T/npk/build/{npkc,npkrt.o,npkc.ll}
#    with its lib/ and LICENSE
B="$T/npk/build"
if [[ -f "$B/npkc.ll" && -x "$B/npkc" && -f "$B/npkrt.o" && -d "$T/npk/lib" ]] && [[ "$(sha256sum "$B/npkc.ll" | cut -d' ' -f1)" == "$NITPICK_IR_SHA256" ]]; then
    say "compiler from cache"
else
    rm -rf "$T/npk-src" "$T/npk"
    git init -q "$T/npk-src"
    git -C "$T/npk-src" fetch -q --depth 1 "$NITPICK_REPO" "$NITPICK_COMMIT"
    git -C "$T/npk-src" checkout -q FETCH_HEAD
    [[ "$(git -C "$T/npk-src" rev-parse HEAD)" == "$NITPICK_COMMIT" ]] || die "compiler checkout is not $NITPICK_COMMIT"
    mkdir -p "$B"
    (
        cd "$T/npk-src"
        asm="$LLC -O0 -filetype=obj -relocation-model=static"
        $asm runtime/npkrt.ll -o "$B/npkrt.o"
        $asm bootstrap/seed/stage1.ll -o "$B/builder.o"
        "$LLD" -static -o "$B/builder" "$B/builder.o" "$B/npkrt.o"
        ulimit -n 1024
        "$B/builder" src/npkc.npk -o "$B/npkc.ll"
        check_sha "$B/npkc.ll" "$NITPICK_IR_SHA256"
        $asm "$B/npkc.ll" -o "$B/npkc.o"
        "$LLD" -static -o "$B/npkc" "$B/npkc.o" "$B/npkrt.o"
    )
    cp -R "$T/npk-src/lib" "$T/npk/lib"
    cp "$T/npk-src/LICENSE" "$T/npk/LICENSE"
    rm -rf "$T/npk-src" "$B/builder" "$B/builder.o" "$B/npkc.o"
    say "compiler built at $NITPICK_COMMIT"
fi
check_sha "$B/npkc.ll" "$NITPICK_IR_SHA256"
check_sha "$B/npkc" "$NPKC_SHA256"
check_sha "$B/npkrt.o" "$NPKRT_O_SHA256"
say "npkc.ll, npkc and npkrt.o match their pinned sha256"

# 3. RGBDS 0.4.1, built from its pinned source tarball
mkdir -p "$T/src"
rgbds_tgz="$T/src/rgbds-${RGBDS_VERSION}.tar.gz"
fetch "$RGBDS_URL" "$rgbds_tgz" "$RGBDS_SHA256"
if [[ -x "$T/rgbds/rgbasm" && -x "$T/rgbds/rgblink" && -x "$T/rgbds/rgbfix" && -x "$T/rgbds/rgbgfx" \
      && -f "$T/rgbds/.built-at" && "$(cat "$T/rgbds/.built-at")" == "$RGBDS_VERSION $RGBDS_SHA256" ]]; then
    say "RGBDS $RGBDS_VERSION from cache"
else
    rm -rf "$T/rgbds-src" "$T/rgbds"
    mkdir -p "$T/rgbds-src" "$T/rgbds"
    tar -xzf "$rgbds_tgz" -C "$T/rgbds-src"
    make -s -C "$T/rgbds-src/rgbds" -j"$(nproc)" all
    cp "$T/rgbds-src/rgbds/rgbasm" "$T/rgbds-src/rgbds/rgblink" \
       "$T/rgbds-src/rgbds/rgbfix" "$T/rgbds-src/rgbds/rgbgfx" "$T/rgbds/"
    echo "$RGBDS_VERSION $RGBDS_SHA256" > "$T/rgbds/.built-at"
    rm -rf "$T/rgbds-src"
    say "RGBDS $RGBDS_VERSION built"
fi
"$T/rgbds/rgbasm" --version | grep -q "v$RGBDS_VERSION" || die "rgbasm is not $RGBDS_VERSION"

# 4. WLA DX 10.8, built from source at its pinned commit
if [[ -x "$T/wla/wla-gb" && -x "$T/wla/wlalink" \
      && -f "$T/wla/.built-at" && "$(cat "$T/wla/.built-at")" == "$WLA_COMMIT" ]]; then
    say "WLA DX $WLA_VERSION from cache"
else
    rm -rf "$T/wla-src" "$T/wla-build" "$T/wla"
    git init -q "$T/wla-src"
    git -C "$T/wla-src" fetch -q --depth 1 "$WLA_REPO" "$WLA_COMMIT"
    git -C "$T/wla-src" checkout -q FETCH_HEAD
    [[ "$(git -C "$T/wla-src" rev-parse HEAD)" == "$WLA_COMMIT" ]] || die "wla-dx checkout is not $WLA_COMMIT"
    cmake -S "$T/wla-src" -B "$T/wla-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 >/dev/null
    cmake --build "$T/wla-build" --target wla-gb wlalink -j"$(nproc)" >/dev/null
    mkdir -p "$T/wla"
    cp "$T/wla-build/binaries/wla-gb" "$T/wla-build/binaries/wlalink" "$T/wla/"
    echo "$WLA_COMMIT" > "$T/wla/.built-at"
    rm -rf "$T/wla-src" "$T/wla-build"
    say "WLA DX $WLA_VERSION built at $WLA_COMMIT"
fi
("$T/wla/wla-gb" 2>&1 || true) | grep -q "v$WLA_VERSION" || die "wla-gb is not $WLA_VERSION"

# 5. Z3 4.16.0 standalone binary, checked by sha256 on fresh fetch and on every cache hit
mkdir -p "$T/z3"
if [[ -x "$T/z3/z3" ]] && [[ "$(sha256sum "$T/z3/z3" | cut -d' ' -f1)" == "$Z3_BIN_SHA256" ]]; then
    say "Z3 $Z3_VERSION from cache"
else
    fetch "$Z3_URL" "$T/z3.zip" "$Z3_SHA256"
    unzip -p "$T/z3.zip" "z3-${Z3_VERSION}-x64-glibc-2.39/bin/z3" > "$T/z3/z3.part"
    check_sha "$T/z3/z3.part" "$Z3_BIN_SHA256"
    chmod 755 "$T/z3/z3.part"
    mv "$T/z3/z3.part" "$T/z3/z3"
    rm -f "$T/z3.zip"
    say "Z3 $Z3_VERSION unpacked and checked"
fi
check_sha "$T/z3/z3" "$Z3_BIN_SHA256"
"$T/z3/z3" --version | grep -q "Z3 version $Z3_VERSION" || die "z3 is not $Z3_VERSION"

if [[ "${NITDMG_CI_SKIP_APT:-0}" != "1" ]]; then
    for tool in compare convert import Xvfb xdotool xauth setxkbmap openbox strace python3; do
        command -v "$tool" >/dev/null 2>&1 || die "required tool $tool is missing"
    done
fi

cat > "$T/env.sh" <<EOF
export PATH="$T/z3:$T/rgbds:$T/wla:$LLVM_BIN:\$PATH"
export NITPICK="$T/npk"
export RGBDS="$T/rgbds"
export WLA="$T/wla"
if [ "\$(ulimit -Sn)" -gt 1024 ] 2>/dev/null; then ulimit -Sn 1024; fi
EOF
say "tools ready; source $T/env.sh"
