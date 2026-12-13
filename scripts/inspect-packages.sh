#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
pkgver=$(sed -n 's/^pkgver=//p' "$root/PKGBUILD")
pkgrel=$(sed -n 's/^pkgrel=//p' "$root/PKGBUILD")
[[ $pkgver =~ ^[0-9]+(\.[0-9]+)+$ && $pkgrel =~ ^[0-9]+$ ]] || {
  echo 'cannot derive a valid release from PKGBUILD' >&2
  exit 2
}
release="$pkgver-$pkgrel-crackbook"
kernel="$root/packages/linux-crackbook-$pkgver-$pkgrel-x86_64.pkg.tar.zst"
headers="$root/packages/linux-crackbook-headers-$pkgver-$pkgrel-x86_64.pkg.tar.zst"
[[ -s "$kernel" && -s "$headers" ]] || {
  echo "matching kernel and headers packages are required for $release" >&2
  exit 2
}
inspection=$(mktemp -d "$root/build/package-inspection.XXXXXX")
mkdir -p "$inspection/kernel" "$inspection/headers"
pacman -Qip "$kernel" > "$inspection/kernel-info.txt"
pacman -Qip "$headers" > "$inspection/headers-info.txt"
bsdtar -xf "$kernel" -C "$inspection/kernel"
bsdtar -xf "$headers" -C "$inspection/headers"
diff -qr "$inspection/kernel/usr" "$root/build/linux-crackbook/pkg/linux-crackbook/usr"
diff -qr "$inspection/headers/usr" "$root/build/linux-crackbook/pkg/linux-crackbook-headers/usr"
kernel_tree="$inspection/kernel/usr/lib/modules/$release"
headers_tree="$inspection/headers/usr/lib/modules/$release/build"
[[ -f "$kernel_tree/vmlinuz" && -f "$kernel_tree/pkgbase" ]]
[[ -f "$headers_tree/Makefile" ]]
cmp "$headers_tree/.config" "$root/build/linux-crackbook/src/linux-6.18.67/.config"
[[ "$(cat "$kernel_tree/pkgbase")" == linux-crackbook ]]
module=$(find "$kernel_tree" -name 'apple-gmux.ko*' -print -quit)
[[ -n "$module" ]]
modinfo -F parm "$module" | tee "$inspection/apple-gmux-params.txt" | grep -q '^force_igd:'
modinfo -F vermagic "$module" | grep -q "^$release "
for module_path in drivers/platform/x86/apple-gmux.ko.zst drivers/gpu/drm/i915/i915.ko.zst \
                   drivers/gpu/drm/amd/amdgpu/amdgpu.ko.zst; do
  packaged_module="$kernel_tree/kernel/$module_path"
  [[ -s "$packaged_module" ]] || { echo "required packaged module missing: $module_path" >&2; exit 1; }
  modinfo -F vermagic "$packaged_module" | grep -q "^$release "
done
amdgpu_module="$kernel_tree/kernel/drivers/gpu/drm/amd/amdgpu/amdgpu.ko.zst"
modinfo -F parm "$amdgpu_module" | tee "$inspection/amdgpu-params.txt" | grep -q '^gmux_runpm:'
modinfo -F parm "$amdgpu_module" | grep -q '^runpm:'
zstd -dc "$module" | strings > "$inspection/apple-gmux-strings.txt"
grep -Fq 'GMUX route readback failed; expected display=' "$inspection/apple-gmux-strings.txt"
grep -Fq 'rollback readback confirmed display=' "$inspection/apple-gmux-strings.txt"
grep -Fq 'rollback readback mismatch; expected display=' "$inspection/apple-gmux-strings.txt"
grep -Fq 'force_igd: current default VGA is' "$inspection/apple-gmux-strings.txt"
grep -Fq 'GMUX display=0x%02x DDC=0x%02x; Intel default VGA selected' "$inspection/apple-gmux-strings.txt"
grep -Fq 'force_igd_active' "$inspection/apple-gmux-strings.txt"
grep -Fq 'force_igd_saved_display' "$inspection/apple-gmux-strings.txt"
zstd -dc "$amdgpu_module" | strings > "$inspection/amdgpu-strings.txt"
grep -Fq 'gmux_runpm' "$inspection/amdgpu-strings.txt"
grep -Fq 'GMUX runtime PM refused:' "$inspection/amdgpu-strings.txt"
grep -Fq 'GMUX PCI D3hot transition failed' "$inspection/amdgpu-strings.txt"
grep -Fq 'GMUX rail-on acknowledged but PCI identity did not become ready' \
  "$inspection/apple-gmux-strings.txt"
cmp "$kernel_tree/vmlinuz" "$root/build/linux-crackbook/src/linux-6.18.67/arch/x86/boot/bzImage"
for file in scripts/Makefile scripts/sign-file scripts/mod/modpost tools/objtool/objtool \
            include/generated/autoconf.h include/generated/utsrelease.h \
            include/config/auto.conf Module.symvers; do
  [[ -s "$headers_tree/$file" ]] || { echo "required module-build file missing: $file" >&2; exit 1; }
done
[[ -x "$headers_tree/scripts/sign-file" && -x "$headers_tree/scripts/mod/modpost" && -x "$headers_tree/tools/objtool/objtool" ]]
sha256sum "$kernel" "$headers" | tee "$inspection/package-sha256.txt"
# Ignore archive metadata and directories: these entries may be shared by
# distinct packages without either package owning the same file.
bsdtar -tf "$kernel" | awk '!/\/$/ && $0 !~ /^\.(BUILDINFO|MTREE|PKGINFO)$/' | sort -u > "$inspection/kernel-files.txt"
bsdtar -tf "$headers" | awk '!/\/$/ && $0 !~ /^\.(BUILDINFO|MTREE|PKGINFO)$/' | sort -u > "$inspection/headers-files.txt"
if comm -12 "$inspection/kernel-files.txt" "$inspection/headers-files.txt" | grep -q .; then
  echo 'kernel and headers packages own overlapping paths' >&2
  exit 1
fi
for package in linux-lts linux-lts-headers; do
  if pacman -Q "$package" >/dev/null 2>&1; then
    pacman -Ql "$package" > "$inspection/$package-files.txt"
    awk '{ p=$2; sub("^/", "", p); if (p != ".") print p }' "$inspection/$package-files.txt" | sort -u > "$inspection/$package-paths.txt"
  elif pacman -Fl "$package" > "$inspection/$package-files.txt" 2>/dev/null; then
    sed -E 's/^[^ ]+ //' "$inspection/$package-files.txt" | sed 's#^/##' | sort -u > "$inspection/$package-paths.txt"
  else
    echo "stock file list unavailable for $package" >&2
    exit 1
  fi
  [[ -s "$inspection/$package-paths.txt" ]] || { echo "stock ownership list is empty for $package" >&2; exit 1; }
  comm -12 "$inspection/kernel-files.txt" "$inspection/$package-paths.txt" > "$inspection/$package-kernel-collisions.txt"
  comm -12 "$inspection/headers-files.txt" "$inspection/$package-paths.txt" > "$inspection/$package-headers-collisions.txt"
  [[ ! -s "$inspection/$package-kernel-collisions.txt" && ! -s "$inspection/$package-headers-collisions.txt" ]]
done
echo "Package names, isolated release $release, force_igd module, kernel image, header tooling, and ownership checks passed. Details: $inspection"
