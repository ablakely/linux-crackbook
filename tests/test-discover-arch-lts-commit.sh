#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d "$root/build/arch-lts-discovery.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/git" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ ${1-} == ls-remote && ${2-} == --exit-code && ${3-} == --refs ]] || exit 90
case ${MOCK_MODE:-ok} in
	ok) printf '%s\trefs/heads/main\n' "${MOCK_SHA:-0123456789abcdef0123456789abcdef01234567}" ;;
	wrong-ref) printf '%s\trefs/heads/other\n' 0123456789abcdef0123456789abcdef01234567 ;;
	duplicate) printf '%s\trefs/heads/main\n%s\trefs/heads/main\n' \
		0123456789abcdef0123456789abcdef01234567 1123456789abcdef0123456789abcdef01234567 ;;
	bad-hash) printf 'not-a-commit\trefs/heads/main\n' ;;
	missing) exit 2 ;;
	*) exit 91 ;;
esac
MOCK
chmod +x "$tmp/bin/git"

PATH="$tmp/bin:$PATH" "$root/scripts/discover-arch-lts-commit.sh" > "$tmp/result.json"
python3 - "$tmp/result.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
assert m == {
    "schema": 1,
    "repository": "https://gitlab.archlinux.org/archlinux/packaging/packages/linux-lts.git",
    "ref": "refs/heads/main",
    "commit": "0123456789abcdef0123456789abcdef01234567",
}
PY

for mode in wrong-ref duplicate bad-hash missing; do
	if PATH="$tmp/bin:$PATH" MOCK_MODE="$mode" \
		"$root/scripts/discover-arch-lts-commit.sh" >"$tmp/out" 2>"$tmp/err"; then
		echo "malformed remote response unexpectedly passed: $mode" >&2
		exit 1
	fi
done

echo 'PASS: Arch linux-lts discovery emits an immutable commit and rejects malformed, duplicate, wrong-ref, and failed responses'
