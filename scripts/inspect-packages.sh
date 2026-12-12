#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
kernel=$(find "$root/packages" -maxdepth 1 -name 'linux-crackbook-[0-9]*.pkg.tar.zst' -print -quit)
headers=$(find "$root/packages" -maxdepth 1 -name 'linux-crackbook-headers-*.pkg.tar.zst' -print -quit)
[[ -n "$kernel" && -n "$headers" ]] || { echo 'kernel and headers packages are required' >&2; exit 2; }
mkdir -p "$root/build/package-inspection/kernel" "$root/build/package-inspection/headers"
pacman -Qip "$kernel" > "$root/build/package-inspection/kernel-info.txt"
pacman -Qip "$headers" > "$root/build/package-inspection/headers-info.txt"
bsdtar -xf "$kernel" -C "$root/build/package-inspection/kernel"
bsdtar -xf "$headers" -C "$root/build/package-inspection/headers"
release=6.18.67-1-crackbook
[[ -f "$root/build/package-inspection/kernel/usr/lib/modules/$release/vmlinuz" ]]
[[ -f "$root/build/package-inspection/kernel/usr/lib/modules/$release/pkgbase" ]]
[[ -f "$root/build/package-inspection/headers/usr/lib/modules/$release/build/Makefile" ]]
[[ "$(cat "$root/build/package-inspection/kernel/usr/lib/modules/$release/pkgbase")" == linux-crackbook ]]
module=$(find "$root/build/package-inspection/kernel/usr/lib/modules/$release" -name 'apple-gmux.ko*' -print -quit)
[[ -n "$module" ]]
modinfo -F parm "$module" | tee "$root/build/package-inspection/apple-gmux-params.txt" | grep -q '^force_igd:'
modinfo -F vermagic "$module" | grep -q "^$release "
sha256sum "$kernel" "$headers" | tee "$root/build/package-inspection/package-sha256.txt"
# Ignore archive metadata and directories: these entries may be shared by
# distinct packages without either package owning the same file.
bsdtar -tf "$kernel" | awk '!/\/$/ && $0 !~ /^\.(BUILDINFO|MTREE|PKGINFO)$/' | sort -u > "$root/build/package-inspection/kernel-files.txt"
bsdtar -tf "$headers" | awk '!/\/$/ && $0 !~ /^\.(BUILDINFO|MTREE|PKGINFO)$/' | sort -u > "$root/build/package-inspection/headers-files.txt"
if comm -12 "$root/build/package-inspection/kernel-files.txt" "$root/build/package-inspection/headers-files.txt" | grep -q .; then
  echo 'kernel and headers packages own overlapping paths' >&2
  exit 1
fi
for package in linux-lts linux-lts-headers; do
  if pacman -Q "$package" >/dev/null 2>&1; then
    pacman -Ql "$package" > "$root/build/package-inspection/$package-files.txt"
    awk '{ p=$2; sub("^/", "", p); if (p != ".") print p }' "$root/build/package-inspection/$package-files.txt" | sort -u > "$root/build/package-inspection/$package-paths.txt"
  elif pacman -Fl "$package" > "$root/build/package-inspection/$package-files.txt" 2>/dev/null; then
    sed -E 's/^[^ ]+ //' "$root/build/package-inspection/$package-files.txt" | sed 's#^/##' | sort -u > "$root/build/package-inspection/$package-paths.txt"
  else
    echo "stock file list unavailable for $package" >&2
    exit 1
  fi
  if [[ -s "$root/build/package-inspection/$package-paths.txt" ]]; then
    comm -12 "$root/build/package-inspection/kernel-files.txt" "$root/build/package-inspection/$package-paths.txt" > "$root/build/package-inspection/$package-kernel-collisions.txt"
    comm -12 "$root/build/package-inspection/headers-files.txt" "$root/build/package-inspection/$package-paths.txt" > "$root/build/package-inspection/$package-headers-collisions.txt"
    [[ ! -s "$root/build/package-inspection/$package-kernel-collisions.txt" && ! -s "$root/build/package-inspection/$package-headers-collisions.txt" ]]
  fi
done
echo "Package names, isolated release $release, force_igd parameter, and file ownership checks passed."
