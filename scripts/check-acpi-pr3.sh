#!/usr/bin/env bash
# Disassemble an owner-supplied ACPI table dump and report _PR3 presence.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
evidence_dir=${1:-}
iasl_bin=${IASL:-iasl}
if [[ -z $evidence_dir || ! -d $evidence_dir ]]; then
	echo "Usage: IASL=/path/to/iasl $0 EVIDENCE_DIR" >&2
	exit 2
fi
command -v "$iasl_bin" >/dev/null 2>&1 || [[ -x $iasl_bin ]] || {
	echo "iasl not found: $iasl_bin" >&2
	exit 2
}
[[ -f $evidence_dir/dsdt.dat ]] || { echo 'dsdt.dat is required' >&2; exit 2; }
ssdt_files=("$evidence_dir"/ssdt*.dat)
[[ -f ${ssdt_files[0]} ]] || { echo 'at least one ssdt*.dat is required' >&2; exit 2; }

tmp=$(mktemp -d "$root/build/acpi-pr3.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/tables"
cp -- "$evidence_dir/dsdt.dat" "${ssdt_files[@]}" "$tmp/tables/"
"$iasl_bin" -d "$tmp/tables/dsdt.dat" "$tmp"/tables/ssdt*.dat >"$tmp/iasl.log" 2>&1 || {
	cat "$tmp/iasl.log" >&2
	echo 'ACPI disassembly failed' >&2
	exit 1
}

if grep -R -nE '\<_PR3\>' "$tmp/tables"/*.dsl; then
	echo 'ACPI dump contains a _PR3 reference/definition; inspect its namespace and owning device.'
	exit 1
fi
grep -Fq 'Device (PEG0)' "$tmp/tables/dsdt.dsl" || {
	echo 'PEG0 device was not found in the disassembled DSDT' >&2
	exit 1
}
echo 'No _PR3 nameseg found in the supplied DSDT/SSDT namespace; inspect root-port scope before inferring AMDGPU has_pr3.'
