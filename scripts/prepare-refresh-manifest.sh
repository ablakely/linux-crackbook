#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
repo=${1:?usage: prepare-refresh-manifest.sh PACKAGING_REPO COMMIT PKGBUILD_PATH SOURCE_TAR CONFIG EXPECTED_SOURCE_SHA256 EXPECTED_CONFIG_SHA256 OUTPUT PATCH...}
commit=${2:?}
pkgfile=${3:?}
source_tar=${4:?}
config=${5:?}
expected_source_sha=${6:?}
expected_config_sha=${7:?}
output=${8:?}
shift 8
(( $# > 0 )) || { echo 'at least one patch is required' >&2; exit 2; }
[[ $commit =~ ^[0-9a-f]{40}$ ]] || { echo 'packaging revision must be a full immutable 40-digit commit' >&2; exit 2; }
[[ $expected_source_sha =~ ^[[:xdigit:]]{64}$ && $expected_config_sha =~ ^[[:xdigit:]]{64}$ ]] || {
	echo 'expected source/config checksums must be 64-digit SHA-256 values' >&2
	exit 2
}
git -C "$repo" cat-file -e "$commit^{commit}" || { echo 'packaging commit is unavailable locally' >&2; exit 2; }
[[ -s $source_tar && -s $config ]] || { echo 'source archive or configuration is missing' >&2; exit 2; }
for patch_file in "$@"; do
	[[ -s $patch_file ]] || { echo "missing patch: $patch_file" >&2; exit 2; }
done

xz -t "$source_tar"
pkg_tmp="$root/build/refresh-pkgbuild.$$"
source_makefile="$root/build/refresh-Makefile.$$"
trap 'rm -f -- "$pkg_tmp" "$source_makefile"' EXIT
git -C "$repo" show "$commit:$pkgfile" > "$pkg_tmp"
pkgver=$(sed -n 's/^pkgver=//p' "$pkg_tmp")
pkgrel=$(sed -n 's/^pkgrel=//p' "$pkg_tmp")
[[ $pkgver =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $pkgrel =~ ^[0-9]+$ ]] || {
	echo 'pinned PKGBUILD must contain simple pkgver and pkgrel assignments' >&2
	exit 1
}
mapfile -t makefiles < <(tar -tf "$source_tar" | awk '/^[^/]+\/Makefile$/')
(( ${#makefiles[@]} == 1 )) || { echo 'source archive must contain exactly one top-level Makefile' >&2; exit 1; }
tar -xOf "$source_tar" "${makefiles[0]}" > "$source_makefile"
version=$(sed -n 's/^VERSION = //p' "$source_makefile")
patchlevel=$(sed -n 's/^PATCHLEVEL = //p' "$source_makefile")
sublevel=$(sed -n 's/^SUBLEVEL = //p' "$source_makefile")
source_version="$version.$patchlevel.$sublevel"
[[ $source_version == "$pkgver" ]] || {
	echo "Arch PKGBUILD version $pkgver does not match kernel source $source_version" >&2
	exit 1
}

hash_file() { sha256sum -- "$1" | awk '{print $1}'; }
packaging_file_sha=$(hash_file "$pkg_tmp")
source_sha=$(hash_file "$source_tar")
config_sha=$(hash_file "$config")
[[ $source_sha == "$expected_source_sha" ]] || { echo 'kernel source SHA-256 mismatch' >&2; exit 1; }
[[ $config_sha == "$expected_config_sha" ]] || { echo 'kernel configuration SHA-256 mismatch' >&2; exit 1; }
patch_args=()
for patch_file in "$@"; do
	patch_args+=("$patch_file" "$(hash_file "$patch_file")")
done
python3 - "$output" "$commit" "$pkgfile" "$packaging_file_sha" "$pkgver" "$pkgrel" \
	"$source_tar" "$source_sha" "$config" "$config_sha" "${patch_args[@]}" <<'PY'
import json
from pathlib import Path
import sys

out, commit, pkgfile, pkgsha, pkgver, pkgrel, source, sourcesha, config, configsha, *rest = sys.argv[1:]
patches = [{"path": rest[i], "sha256": rest[i + 1]} for i in range(0, len(rest), 2)]
manifest = {
    "schema": 1,
    "arch_packaging_commit": commit,
    "arch_pkgbuild_path": pkgfile,
    "arch_pkgbuild_sha256": pkgsha,
    "pkgver": pkgver,
    "pkgrel": pkgrel,
    "kernel_source_archive": source,
    "kernel_source_sha256": sourcesha,
    "kernel_config": config,
    "kernel_config_sha256": configsha,
    "patches": patches,
}
path = Path(out)
path.parent.mkdir(parents=True, exist_ok=True)
path.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
PY
echo "Wrote pinned source-refresh manifest: $output"
