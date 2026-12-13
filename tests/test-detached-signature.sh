#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d "$root/build/signature-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
fingerprint=0123456789ABCDEF0123456789ABCDEF01234567
mkdir "$tmp/bin"
cat >"$tmp/bin/gpgv" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ ${1:-} == --status-fd && ${2:-} == 3 && ${3:-} == --keyring && ${5:-} == -- ]] || exit 2
keyring=$4
signature=$6
file=$7
[[ $(<"$signature") == 'fixture signature' ]] || exit 1
[[ $(<"$file") == 'pinned kernel source fixture' ]] || exit 1
[[ -s $keyring ]] || exit 1
printf '[GNUPG:] VALIDSIG %s 20261213 0 4 0 22 8 00\n' "$FIXTURE_FINGERPRINT" >&3
MOCK
chmod 755 "$tmp/bin/gpgv"
export PATH="$tmp/bin:$PATH" FIXTURE_FINGERPRINT="$fingerprint"
printf 'fixture keyring\n' >"$tmp/keyring.gpg"
printf 'pinned kernel source fixture\n' >"$tmp/source.tar.xz"
printf 'fixture signature' >"$tmp/source.tar.xz.sig"
keyring_sha=$(sha256sum "$tmp/keyring.gpg" | awk '{print $1}')

"$root/scripts/verify-detached-signature.sh" "$tmp/keyring.gpg" "$keyring_sha" \
	"$tmp/source.tar.xz" "$tmp/source.tar.xz.sig" "$fingerprint" >/dev/null

if "$root/scripts/verify-detached-signature.sh" "$tmp/keyring.gpg" "$keyring_sha" \
	"$tmp/source.tar.xz" "$tmp/source.tar.xz.sig" "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF" >"$tmp/out" 2>"$tmp/err"; then
	echo 'unapproved signer fingerprint unexpectedly passed' >&2
	exit 1
fi
grep -q 'signer fingerprint does not match' "$tmp/err"

if "$root/scripts/verify-detached-signature.sh" "$tmp/keyring.gpg" "$(printf '0%.0s' {1..64})" \
	"$tmp/source.tar.xz" "$tmp/source.tar.xz.sig" "$fingerprint" >"$tmp/out" 2>"$tmp/err"; then
	echo 'keyring digest mismatch unexpectedly passed' >&2
	exit 1
fi
grep -q 'keyring SHA-256 mismatch' "$tmp/err"

printf 'tampered source\n' >>"$tmp/source.tar.xz"
if "$root/scripts/verify-detached-signature.sh" "$tmp/keyring.gpg" "$keyring_sha" \
	"$tmp/source.tar.xz" "$tmp/source.tar.xz.sig" "$fingerprint" >"$tmp/out" 2>"$tmp/err"; then
	echo 'modified signed file unexpectedly passed' >&2
	exit 1
fi
grep -q 'detached signature verification failed' "$tmp/err"

echo 'PASS: signature-verifier status handling, keyring digest, signer pin, and mutation rejection (gpgv protocol fixture; cryptographic verification is provided by real gpgv at use time)'
