#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d "$root/build/patch-series-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/base/a" "$tmp/upstream/a" "$tmp/conflict/a"
printf 'alpha\n' > "$tmp/base/a/state"
printf 'beta\n' > "$tmp/upstream/a/state"
printf 'other\n' > "$tmp/conflict/a/state"
cat > "$tmp/one.patch" <<'EOF'
--- a/a/state
+++ b/a/state
@@ -1 +1 @@
-alpha
+beta
EOF
cat > "$tmp/two.patch" <<'EOF'
--- a/a/state
+++ b/a/state
@@ -1 +1 @@
-beta
+gamma
EOF

out=$("$root/scripts/audit-patch-series.sh" "$tmp/base" "$tmp/one.patch" "$tmp/two.patch")
[[ $(grep -c '^APPLIES' <<<"$out") == 2 ]]
[[ $(<"$tmp/base/a/state") == alpha ]]
out=$("$root/scripts/audit-patch-series.sh" "$tmp/upstream" "$tmp/one.patch" "$tmp/two.patch")
grep -q '^ALREADY_PRESENT' <<<"$out"
grep -q '^APPLIES' <<<"$out"
if "$root/scripts/audit-patch-series.sh" "$tmp/conflict" "$tmp/one.patch" >"$tmp/out" 2>"$tmp/err"; then
	echo 'conflicting patch unexpectedly passed audit' >&2
	exit 1
fi
grep -q 'PATCH_DRIFT' "$tmp/err"
cat > "$tmp/traversal.patch" <<'EOF'
--- a/../../outside
+++ b/../../outside
@@ -1 +1 @@
-a
+b
EOF
if "$root/scripts/audit-patch-series.sh" "$tmp/base" "$tmp/traversal.patch" \
	>"$tmp/out" 2>"$tmp/err"; then
	echo 'path-traversal patch unexpectedly passed audit' >&2
	exit 1
fi
grep -q 'unsafe patch path' "$tmp/err"

echo 'PASS: ordered patch audit detects applicable, already-present, and conflicting changes'
