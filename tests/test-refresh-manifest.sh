#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d "$root/build/refresh-manifest-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
repo="$tmp/packaging"
mkdir -p "$repo"
git -C "$repo" init -q
git -C "$repo" config user.name 'Linux CrackBook Test'
git -C "$repo" config user.email 'test@example.invalid'
cat > "$repo/PKGBUILD" <<'PKG'
pkgver=6.18.67
pkgrel=1
PKG
git -C "$repo" add PKGBUILD
git -C "$repo" commit -qm fixture
commit=$(git -C "$repo" rev-parse HEAD)
mkdir -p "$tmp/linux-6.18.67"
cat > "$tmp/linux-6.18.67/Makefile" <<'MK'
VERSION = 6
PATCHLEVEL = 18
SUBLEVEL = 67
MK
tar -C "$tmp" -cJf "$tmp/linux-6.18.67.tar.xz" linux-6.18.67
printf 'CONFIG_TEST=y\n' > "$tmp/config"
printf '%s\n' '--- a/x' '+++ b/x' '@@ -1 +1 @@' '-a' '+b' > "$tmp/fix.patch"

out="$tmp/manifest.json"
source_sha=$(sha256sum "$tmp/linux-6.18.67.tar.xz" | awk '{print $1}')
config_sha=$(sha256sum "$tmp/config" | awk '{print $1}')
"$root/scripts/prepare-refresh-manifest.sh" "$repo" "$commit" PKGBUILD \
	"$tmp/linux-6.18.67.tar.xz" "$tmp/config" "$source_sha" "$config_sha" \
	"$out" "$tmp/fix.patch" >/dev/null
python3 - "$out" "$commit" <<'PY'
import json
import sys
m = json.load(open(sys.argv[1]))
assert m['arch_packaging_commit'] == sys.argv[2]
assert m['pkgver'] == '6.18.67' and m['pkgrel'] == '1'
assert len(m['kernel_source_sha256']) == len(m['kernel_config_sha256']) == 64
assert m['patches'][0]['sha256'] and len(m['patches'][0]['sha256']) == 64
PY

sed -i 's/pkgver=6.18.67/pkgver=6.18.66/' "$repo/PKGBUILD"
git -C "$repo" add PKGBUILD
git -C "$repo" commit -qm mismatch
bad_commit=$(git -C "$repo" rev-parse HEAD)
if "$root/scripts/prepare-refresh-manifest.sh" "$repo" "$bad_commit" PKGBUILD \
	"$tmp/linux-6.18.67.tar.xz" "$tmp/config" "$source_sha" "$config_sha" \
	"$tmp/bad.json" "$tmp/fix.patch" \
	>"$tmp/out" 2>"$tmp/err"; then
	echo 'source/package version mismatch unexpectedly passed' >&2
	exit 1
fi
grep -q 'does not match kernel source' "$tmp/err"
if "$root/scripts/prepare-refresh-manifest.sh" "$repo" "$commit" PKGBUILD \
	"$tmp/linux-6.18.67.tar.xz" "$tmp/config" "$(printf '0%.0s' {1..64})" \
	"$config_sha" "$tmp/bad-hash.json" "$tmp/fix.patch" >"$tmp/out" 2>"$tmp/hash.err"; then
	echo 'source hash mismatch unexpectedly passed' >&2
	exit 1
fi
grep -q 'kernel source SHA-256 mismatch' "$tmp/hash.err"
if "$root/scripts/prepare-refresh-manifest.sh" "$repo" "$commit" PKGBUILD \
	"$tmp/linux-6.18.67.tar.xz" "$tmp/config" "$source_sha" \
	"$(printf '0%.0s' {1..64})" "$tmp/bad-config.json" "$tmp/fix.patch" \
	>"$tmp/out" 2>"$tmp/config.err"; then
	echo 'configuration hash mismatch unexpectedly passed' >&2
	exit 1
fi
grep -q 'kernel configuration SHA-256 mismatch' "$tmp/config.err"
echo 'PASS: pinned manifest records inputs; version and source/config hash mismatches fail closed'
