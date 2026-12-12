#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
jobs=${JOBS:-4}
mkdir -p "$root/build" "$root/packages" "$root/dist"
export MAKEFLAGS="-j$jobs --jobserver-style=pipe"
export SRCDEST="$root/dist"
export BUILDDIR="$root/build"
export PKGDEST="$root/packages"
export RUSTC=rustc BINDGEN=bindgen CC=gcc
if [[ ${NO_BUILD:-0} == 1 ]]; then
  export CRACKBOOK_SKIP_BUILD=1
fi
if [[ -d "$root/build/rust-root/usr/bin" ]]; then
  export PATH="$root/build/rust-root/usr/bin:$PATH"
  export RUST_LIB_SRC="$root/build/rust-root/usr/lib/rustlib/src/rust/library"
fi
cd "$root"
makepkg_args=(--force --nodeps)
if [[ ${CLEANBUILD:-0} == 1 || ! -f "$BUILDDIR/linux-crackbook/src/linux-6.18.67/.config" ]]; then
  makepkg_args+=(--cleanbuild)
else
  makepkg_args+=(--noextract)
fi
makepkg "${makepkg_args[@]}" -p PKGBUILD 2>&1 | tee -a "$root/build/package-build.log"
