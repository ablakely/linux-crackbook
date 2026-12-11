#!/usr/bin/env bash
set -euo pipefail
src=${1:?usage: validate-source.sh KERNEL_SOURCE_DIR}
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
series=(
  0001-add-sysctl-to-allow-disabling-unprivileged-CLONE_NEW.patch
  0002-drm-amdgpu-avoid-memory-allocation-in-the-critical-c.patch
  0003-drm-amdgpu-use-GFP_ATOMIC-instead-of-NOWAIT-in-the-c.patch
  patches/0001-i915-macbookpro11-5-ddi-a-four-lanes.patch
  patches/0002-apple-gmux-indexed-igd-routing.patch
  patches/0003-apple-gmux-routing-diagnostics.patch
)
[[ -f "$src/Makefile" ]] || { echo "not a kernel source tree: $src" >&2; exit 2; }
(
  cd "$root"
  sha256sum --check docs/source-manifest.sha256
)
grep -q '^VERSION = 6$' "$src/Makefile"
grep -q '^PATCHLEVEL = 18$' "$src/Makefile"
grep -q '^SUBLEVEL = 67$' "$src/Makefile"
if grep -q 'QUIRK_DDI_A_FORCE_4_LANES\|Apple MacBookPro11,5' \
  "$src/drivers/gpu/drm/i915/display/intel_quirks.c"; then
  echo "baseline already contains the MacBookPro11,5 DDI-A quirk; review for duplication" >&2
  exit 1
fi
for patch in "${series[@]}"; do
  [[ -s "$root/$patch" ]] || { echo "missing required patch: $patch" >&2; exit 2; }
done
work="$root/build/patch-validation"
rm -rf -- "$work"
mkdir -p "$work"
for path in drivers/gpu/drm/i915/display/intel_ddi.c \
            drivers/gpu/drm/i915/display/intel_quirks.c \
            drivers/gpu/drm/i915/display/intel_quirks.h \
            drivers/platform/x86/apple-gmux.c \
            drivers/pci/vgaarb.c \
            drivers/gpu/drm/amd/amdgpu/amdgpu_device.c \
            kernel/fork.c; do
  mkdir -p "$work/$(dirname "$path")"
  cp "$src/$path" "$work/$path"
done
for patch in "${series[@]}"; do
  echo "Applying $patch"
  git -C "$work" apply --check "$root/$patch"
  git -C "$work" apply "$root/$patch"
done
echo "Ordered patch series applied cumulatively to disposable tree: $work"
