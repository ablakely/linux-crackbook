#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mode=${1:?usage: build-fingerprint.sh record|verify [kernel-source-dir]}
src=${2:-$root/build/linux-crackbook/src/linux-6.18.67}
stamp="$root/build/completed-build.sha256"
patches=(
  0001-add-sysctl-to-allow-disabling-unprivileged-CLONE_NEW.patch
  0002-drm-amdgpu-avoid-memory-allocation-in-the-critical-c.patch
  0003-drm-amdgpu-use-GFP_ATOMIC-instead-of-NOWAIT-in-the-c.patch
  patches/0001-i915-macbookpro11-5-ddi-a-four-lanes.patch
  patches/0002-apple-gmux-indexed-igd-routing.patch
  patches/0003-apple-gmux-routing-diagnostics.patch
  0004-apple-gmux-indexed-transactions.patch
  0005-vga-switcheroo-power-errors.patch
  0006-amdgpu-indexed-gmux-runtime-pm.patch
  0007-apple-gmux-kunit-tests.patch
  0008-amdgpu-gmux-off-access-guards.patch
  0009-apple-gmux-access-guard-tests.patch
)
artifacts=(
  .config
  version
  include/generated/autoconf.h
  include/config/auto.conf
  Module.symvers
  vmlinux
  arch/x86/boot/bzImage
  drivers/pci/vgaarb.o
  drivers/platform/x86/apple-gmux.ko
  drivers/gpu/drm/i915/i915.ko
  drivers/gpu/drm/amd/amdgpu/amdgpu.ko
)
[[ -f "$root/dist/linux-6.18.67.tar.xz" ]] || { echo 'verified kernel source archive missing' >&2; exit 2; }
(
  cd "$root"
  sha256sum --check docs/source-manifest.sha256 >/dev/null
)
mapfile -t patched < <(for p in "${patches[@]}"; do sed -n 's#^+++ b/##p' "$root/$p"; done | sort -u)
for path in "${artifacts[@]}" "${patched[@]}"; do
  [[ -s "$src/$path" ]] || { echo "required completed-build file missing: $src/$path" >&2; exit 2; }
done
module_count=$(find "$src" -type f -name '*.ko' -printf . | wc -c)
(( module_count > 0 )) || { echo 'completed build contains no kernel modules' >&2; exit 2; }

current="$root/build/completed-build.current"
{
  cd "$root"
  sha256sum PKGBUILD PKGBUILD.arch config.x86_64 docs/source-manifest.sha256 \
    scripts/build-packages.sh scripts/build-fingerprint.sh \
    scripts/validate-source.sh scripts/compare-compiled-source.sh \
    scripts/check-static.sh scripts/inspect-packages.sh \
    tests/test-pci-vendor-identities.sh \
    dist/linux-6.18.67.tar.xz "${patches[@]}"
  cd "$src"
  sha256sum "${artifacts[@]}" "${patched[@]}"
  find . -type f -name '*.ko' -print0 | sort -z | xargs -0 sha256sum
} > "$current"

case "$mode" in
  record)
    mv "$current" "$stamp"
    echo "Recorded completed-build fingerprint: $stamp"
    ;;
  verify)
    if [[ ! -s "$stamp" ]] || ! cmp -s "$current" "$stamp"; then
      rm -f "$current"
      echo 'completed-build fingerprint missing or mismatched; refusing incremental/NO_BUILD reuse' >&2
      exit 1
    fi
    rm -f "$current"
    echo 'Source, patch, configuration, compiled source, and output fingerprints match.'
    ;;
  *) echo "unknown mode: $mode" >&2; exit 2 ;;
esac
