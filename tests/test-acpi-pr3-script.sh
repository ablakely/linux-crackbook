#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
evidence=${1:-/home/aaron/crackbook-qualification/runtime-pm}
iasl=${IASL:-iasl}
command -v "$iasl" >/dev/null 2>&1 || [[ -x $iasl ]] || {
	echo "iasl not found: $iasl" >&2
	exit 2
}
tmp=$(mktemp -d "$root/build/acpi-pr3-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

expect_fail() {
	local label=$1
	shift
	if "$@" >"$tmp/stdout" 2>"$tmp/stderr"; then
		echo "expected failure: $label" >&2
		cat "$tmp/stdout" "$tmp/stderr" >&2
		exit 1
	fi
}

expect_fail 'missing evidence directory' \
	env IASL="$iasl" "$root/scripts/check-acpi-pr3.sh" "$tmp/missing"
expect_fail 'missing iASL executable' \
	env IASL="$tmp/no-iasl" "$root/scripts/check-acpi-pr3.sh" "$evidence"
expect_fail 'missing DSDT' \
	env IASL="$iasl" "$root/scripts/check-acpi-pr3.sh" "$tmp"

mkdir "$tmp/empty"
cp "$evidence/dsdt.dat" "$tmp/empty/"
expect_fail 'missing SSDT' \
	env IASL="$iasl" "$root/scripts/check-acpi-pr3.sh" "$tmp/empty"

mkdir "$tmp/bad-iasl"
cp "$evidence/dsdt.dat" "$tmp/bad-iasl/dsdt.dat"
cp "$evidence/ssdt1.dat" "$tmp/bad-iasl/ssdt1.dat"
printf 'not an ACPI table\n' >"$tmp/bad-iasl/ssdt2.dat"
expect_fail 'malformed ACPI table' \
	env IASL="$iasl" "$root/scripts/check-acpi-pr3.sh" "$tmp/bad-iasl"

env IASL="$iasl" "$root/scripts/check-acpi-pr3.sh" "$evidence" \
	>"$tmp/no-pr3.log"
grep -Fq 'No _PR3 nameseg found' "$tmp/no-pr3.log"

cat >"$tmp/pr3.asl" <<'EOF'
DefinitionBlock ("", "SSDT", 2, "TEST", "PR3TEST", 0x00000001)
{
    Scope (\_SB)
    {
	    Name (_PR3, Package (0) {})
    }
}
EOF
"$iasl" -tc -p "$tmp/pr3" "$tmp/pr3.asl" >"$tmp/compile.log" 2>&1
mkdir "$tmp/with-pr3"
cp "$evidence/dsdt.dat" "$tmp/with-pr3/dsdt.dat"
cp "$evidence/ssdt1.dat" "$tmp/with-pr3/ssdt1.dat"
cp "$tmp/pr3.aml" "$tmp/with-pr3/ssdt99.dat"
expect_fail '_PR3 nameseg detection' \
	env IASL="$iasl" "$root/scripts/check-acpi-pr3.sh" "$tmp/with-pr3"
grep -Fq '_PR3' "$tmp/stdout"

echo 'ACPI inspection script checks passed.'
