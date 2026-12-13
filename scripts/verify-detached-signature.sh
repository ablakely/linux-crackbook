#!/usr/bin/env bash
set -euo pipefail

usage() {
	echo "usage: verify-detached-signature.sh KEYRING KEYRING_SHA256 FILE SIGNATURE SIGNER_FINGERPRINT" >&2
	exit 2
}

(( $# == 5 )) || usage
keyring=$1
expected_keyring_sha=${2,,}
file=$3
signature=$4
expected_fingerprint=${5^^}

[[ -s $keyring && -s $file && -s $signature ]] || {
	echo 'keyring, signed file, and detached signature must be nonempty files' >&2
	exit 2
}
[[ $expected_keyring_sha =~ ^[0-9a-f]{64}$ ]] || {
	echo 'expected keyring digest must be a 64-digit SHA-256 value' >&2
	exit 2
}
[[ $expected_fingerprint =~ ^[0-9A-F]{40}([0-9A-F]{24})?$ ]] || {
	echo 'expected signer fingerprint must be a 40- or 64-digit hex fingerprint' >&2
	exit 2
}
command -v gpgv >/dev/null || { echo 'gpgv is required' >&2; exit 127; }

umask 077
verify_dir=$(mktemp -d)
trap 'rm -rf -- "$verify_dir"' EXIT
cp -- "$keyring" "$verify_dir/keyring"
cp -- "$file" "$verify_dir/payload"
cp -- "$signature" "$verify_dir/signature"
actual_keyring_sha=$(sha256sum -- "$verify_dir/keyring" | awk '{print $1}')
[[ $actual_keyring_sha == "$expected_keyring_sha" ]] || {
	echo 'keyring SHA-256 mismatch' >&2
	exit 1
}

status_file="$verify_dir/status"
if ! gpgv --status-fd 3 --keyring "$verify_dir/keyring" \
	-- "$verify_dir/signature" "$verify_dir/payload" 3>"$status_file" 2>/dev/null; then
	echo 'detached signature verification failed' >&2
	exit 1
fi

mapfile -t valid_signatures < <(awk '$2 == "VALIDSIG" { print $3, $12 }' "$status_file")
(( ${#valid_signatures[@]} == 1 )) || {
	echo 'signature must contain exactly one valid signing key' >&2
	exit 1
}
read -r signing_fingerprint primary_fingerprint <<<"${valid_signatures[0]}"
signing_fingerprint=${signing_fingerprint^^}
primary_fingerprint=${primary_fingerprint^^}
if [[ $signing_fingerprint != "$expected_fingerprint" && $primary_fingerprint != "$expected_fingerprint" ]]; then
	echo "signature is valid but signer fingerprint does not match the pin: $signing_fingerprint" >&2
	exit 1
fi

echo "PASS: detached signature verified; signer $expected_fingerprint; keyring SHA-256 $actual_keyring_sha"
