#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
jobs=${JOBS:-8}
[[ $jobs =~ ^[1-8]$ ]] || {
	echo 'JOBS must be an integer from 1 through 8 while the temporary THICCpad cap is active' >&2
	exit 2
}
if [[ ${1:-} == --print-jobs && $# == 1 ]]; then
	printf '%s\n' "$jobs"
	exit 0
fi
if (($#)); then
	echo 'usage: build-packages.sh [--print-jobs]' >&2
	exit 2
fi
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
cleanbuild=0
if [[ ${CLEANBUILD:-0} == 1 || ! -f "$BUILDDIR/linux-crackbook/src/linux-6.18.67/.config" ]]; then
  makepkg_args+=(--cleanbuild)
  cleanbuild=1
else
  "$root/scripts/compare-compiled-source.sh"
  if [[ -s "$root/build/in-progress-build.sha256" ]]; then
    "$root/scripts/build-fingerprint.sh" verify-resume "$BUILDDIR/linux-crackbook/src/linux-6.18.67"
  elif [[ -s "$root/build/completed-build.sha256" ]]; then
    "$root/scripts/build-fingerprint.sh" verify "$BUILDDIR/linux-crackbook/src/linux-6.18.67"
  else
    echo 'no verified completed or resumable build fingerprint; refusing artifact reuse' >&2
    exit 1
  fi
  makepkg_args+=(--noextract --noprepare)
fi
if [[ ${NO_BUILD:-0} == 1 && $cleanbuild == 1 ]]; then
  echo 'NO_BUILD requires an existing verified prepared build tree; refusing clean build packaging.' >&2
  exit 1
fi
makepkg "${makepkg_args[@]}" -p PKGBUILD 2>&1 | tee -a "$root/build/package-build.log"
if [[ ${NO_BUILD:-0} != 1 ]]; then
  "$root/scripts/compare-compiled-source.sh"
  "$root/scripts/build-fingerprint.sh" record "$BUILDDIR/linux-crackbook/src/linux-6.18.67"
fi
