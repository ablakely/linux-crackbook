#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
src=${1:?usage: audit-patch-series.sh SOURCE_TREE PATCH...}
shift
(( $# > 0 )) || { echo 'at least one patch is required' >&2; exit 2; }
[[ -d $src ]] || { echo "source tree not found: $src" >&2; exit 2; }
for patch_file in "$@"; do
	[[ -s $patch_file ]] || { echo "missing patch: $patch_file" >&2; exit 2; }
done

mkdir -p "$root/build"
work=$(mktemp -d "$root/build/patch-audit.XXXXXX")
trap 'rm -rf -- "$work"' EXIT

mapfile -t paths < <(
	for patch_file in "$@"; do
		awk '($1 == "---" || $1 == "+++") && $2 != "" { path = $2; if (path != "/dev/null") { sub(/^[ab]\//, "", path); print path } }' "$patch_file"
	done | sort -u
)
for path in "${paths[@]}"; do
	case "/$path/" in
		*'/../'*|*'//'* ) echo "unsafe patch path: $path" >&2; exit 2 ;;
	esac
	mkdir -p "$work/$(dirname -- "$path")"
	if [[ -f $src/$path ]]; then
		cp -p -- "$src/$path" "$work/$path"
	fi
done

for patch_file in "$@"; do
	if patch --batch --forward --dry-run -Np1 -d "$work" < "$patch_file" >/dev/null 2>&1; then
		patch --batch --forward -Np1 -d "$work" < "$patch_file" >/dev/null
		printf 'APPLIES\t%s\n' "$patch_file"
	elif patch --batch --reverse --dry-run -Np1 -d "$work" < "$patch_file" >/dev/null 2>&1; then
		printf 'ALREADY_PRESENT\t%s\n' "$patch_file"
	else
		echo "PATCH_DRIFT: neither forward nor reverse application succeeds: $patch_file" >&2
		exit 1
	fi
done
