#!/usr/bin/env bash
# Build the Väinölang M2 compiler for linux-x86_64 from this tree.
#
# Stage 0  LLVM 21.1.0 + Clang + LLD (static, built with `zig cc` so the C++
#          ABI is libc++, matching `-Dstatic-llvm=true`). Same profile as the
#          documented Windows recipe: Release, all targets, RTTI/EH/assertions
#          off, zlib + zstd FORCE_ON. Cached under $DEPS/llvm.
# Stage 1  "rung": a throwaway copy of this tree with @divCeil call sites
#          mechanically rewritten (tools/rewrite_divceil.py) so the stock Zig
#          0.16 bootstrap compiler -- which predates A-1 -- can build it. The
#          @divCeil implementation is untouched, so the rung understands the
#          builtin.
# Stage 2  This tree, unmodified, built by the rung. This is the artifact.
#
# Requirements: zig 0.16.0 on PATH (or $ZIG), python3, cmake, ninja,
# zlib + zstd development headers, ~20 GB free disk.
#
# Usage: tools/build-toolchain-linux.sh [--out DIR] [--deps DIR] [--jobs N]
#
# Note: the rung is produced from `git archive HEAD`, so run this on a commit
# (local uncommitted changes are not part of the bootstrap).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEPS="${VAINOLANG_DEPS:-${XDG_CACHE_HOME:-$HOME/.cache}/vainolang/toolchain}"
OUT="$ROOT/zig-out-toolchain"
JOBS="$(nproc 2>/dev/null || echo 4)"
ZIG="${ZIG:-zig}"

while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT="$2"; shift 2 ;;
    --deps) DEPS="$2"; shift 2 ;;
    --jobs) JOBS="$2"; shift 2 ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

LLVM_VERSION="21.1.0"
LLVM_SHA256="1672e3efb4c2affd62dbbe12ea898b28a451416c7d95c1bd0190c26cbe878825"
LLVM_URL="https://github.com/llvm/llvm-project/releases/download/llvmorg-${LLVM_VERSION}/llvm-project-${LLVM_VERSION}.src.tar.xz"

mkdir -p "$DEPS/dl" "$DEPS/bin" "$OUT"
echo "== toolchain build: root=$ROOT deps=$DEPS out=$OUT jobs=$JOBS"
"$ZIG" version

# --------------------------------------------------------------------------
# Stage 0: LLVM
# --------------------------------------------------------------------------
LLVM="$DEPS/llvm"
if [ ! -f "$LLVM/lib/cmake/llvm/LLVMConfig.cmake" ]; then
  SRC="$DEPS/llvm-project-${LLVM_VERSION}.src"
  if [ ! -d "$SRC" ]; then
    if [ ! -f "$DEPS/dl/llvm-project.tar.xz" ]; then
      curl -fL --retry 3 -o "$DEPS/dl/llvm-project.tar.xz" "$LLVM_URL"
    fi
    echo "$LLVM_SHA256  $DEPS/dl/llvm-project.tar.xz" | sha256sum -c -
    mkdir -p "$SRC"
    tar -xf "$DEPS/dl/llvm-project.tar.xz" -C "$SRC" --strip-components=1
  fi

  printf '#!/bin/sh\nexec %s cc "$@"\n' "$(command -v "$ZIG")" > "$DEPS/bin/zigcc"
  printf '#!/bin/sh\nexec %s c++ "$@"\n' "$(command -v "$ZIG")" > "$DEPS/bin/zigcxx"
  chmod +x "$DEPS/bin/zigcc" "$DEPS/bin/zigcxx"

  cmake -G Ninja -S "$SRC/llvm" -B "$DEPS/llvm-build" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$LLVM" \
    -DCMAKE_C_COMPILER="$DEPS/bin/zigcc" \
    -DCMAKE_CXX_COMPILER="$DEPS/bin/zigcxx" \
    -DCMAKE_AR="$(command -v ar)" \
    -DCMAKE_RANLIB="$(command -v ranlib)" \
    -DLLVM_ENABLE_PROJECTS="clang;lld" \
    -DLLVM_TARGETS_TO_BUILD=all \
    -DBUILD_SHARED_LIBS=OFF \
    -DLLVM_BUILD_LLVM_DYLIB=OFF \
    -DLLVM_LINK_LLVM_DYLIB=OFF \
    -DLLVM_ENABLE_ASSERTIONS=OFF \
    -DLLVM_ENABLE_EH=OFF \
    -DLLVM_ENABLE_RTTI=OFF \
    -DLLVM_ENABLE_Z3_SOLVER=OFF \
    -DLLVM_ENABLE_LIBXML2=OFF \
    -DLLVM_ENABLE_ZLIB=FORCE_ON \
    -DLLVM_ENABLE_ZSTD=FORCE_ON \
    -DLLVM_INCLUDE_TESTS=OFF \
    -DLLVM_INCLUDE_BENCHMARKS=OFF \
    -DLLVM_INCLUDE_EXAMPLES=OFF \
    -DLLVM_INCLUDE_DOCS=OFF

  cmake --build "$DEPS/llvm-build" -j "$JOBS"
  cmake --install "$DEPS/llvm-build"
else
  echo "== LLVM 21.1.0 already installed at $LLVM"
fi

# --------------------------------------------------------------------------
# Stage 1: rung (this tree + divCeil call-site rewrite), built by stock 0.16
# --------------------------------------------------------------------------
RUNG_SRC="$DEPS/rung-src"
RUNG_PREFIX="$DEPS/rung"
rm -rf "$RUNG_SRC"
mkdir -p "$RUNG_SRC"
if git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1; then
  if [ -n "$(git -C "$ROOT" status --porcelain)" ]; then
    echo "warning: working tree is dirty; the rung uses HEAD only" >&2
  fi
  git -C "$ROOT" archive HEAD | tar -x -C "$RUNG_SRC"
else
  tar -C "$ROOT" --exclude=.git --exclude='zig-out*' --exclude='.zig-cache*' -cf - . | tar -x -C "$RUNG_SRC"
fi
python3 "$ROOT/tools/rewrite_divceil.py" "$RUNG_SRC" | tail -1

"$ZIG" build \
  --zig-lib-dir "$RUNG_SRC/lib" \
  -p "$RUNG_PREFIX" \
  -Dstatic-llvm=true \
  --search-prefix "$LLVM" \
  --search-prefix /usr \
  --global-cache-dir "$DEPS/cache-rung/global" \
  --cache-dir "$RUNG_SRC/.zig-cache-rung"
echo "== rung built: $("$RUNG_PREFIX/bin/zig" version)"

# --------------------------------------------------------------------------
# Stage 2: the artifact — unmodified tree, built by the rung
# --------------------------------------------------------------------------
"$RUNG_PREFIX/bin/zig" build \
  --zig-lib-dir "$ROOT/lib" \
  -p "$OUT" \
  -Dstatic-llvm=true \
  --search-prefix "$LLVM" \
  --search-prefix /usr \
  --global-cache-dir "$DEPS/cache-m2/global" \
  --cache-dir "$ROOT/.zig-cache-toolchain"

echo "== artifact: $OUT"
"$OUT/bin/zig" version
sha256sum "$OUT/bin/zig"
du -sh "$OUT"
