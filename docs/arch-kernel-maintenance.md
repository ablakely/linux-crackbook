# Arch LTS kernel refresh workflow

This workflow prepares a reviewable source-refresh manifest. It does not fetch or trust a moving branch, edit the Arch packaging checkout, build packages, sign artifacts, promote a repository channel, or install anything.

## Candidate preparation

1. Fetch the Arch `linux-lts` packaging repository into a separate disposable checkout. Select a full commit hash and inspect its `PKGBUILD`, `.SRCINFO`, configuration, patch list, signatures, and change history.
2. Obtain the corresponding kernel source archive and independently verify its upstream detached signature before using the manifest helper. Run `scripts/verify-detached-signature.sh KEYRING KEYRING_SHA256 SOURCE.tar.xz SOURCE.tar.xz.sig SIGNER_FINGERPRINT`; independently establish the keyring digest and signer fingerprint from a trusted source. The helper snapshots inputs, verifies the pinned keyring SHA-256, and requires exactly one `VALIDSIG` status matching the signer pin. Keep the archive in the ignored local `dist/` cache.
3. Run `scripts/prepare-refresh-manifest.sh` with the packaging checkout, full commit, package file path, source archive, kernel config, the source/config SHA-256 values taken from the pinned packaging inputs, output path, and complete ordered downstream patch list. It verifies that the commit exists locally, the source archive passes `xz -t`, the supplied hashes match, the Arch package version matches the source `Makefile`, and records SHA-256 values for every input.
4. Run `scripts/audit-patch-series.sh SOURCE_TREE PATCH...`. Each patch is classified as `APPLIES`, `ALREADY_PRESENT`, or `PATCH_DRIFT`. The audit works on a disposable copy of affected source files and never modifies the supplied source tree. Review any already-present patch manually before removing it from a candidate series; partial upstreaming fails closed as drift.
5. Rebuild the exact Arch config, validate the full ordered series, run regression tests, compile/package, compare every patched file against the compiled tree, verify fingerprints, and inspect package ownership. Source refresh does not transfer hardware qualification from a previous kernel.
6. Record a development candidate first. Promote to candidate/stable only after source/build review and separately authorized hardware qualification; preserve a verified last-known-good recovery package before any upgrade.

## Channels and promotion records

Planned channels are development, candidate, stable, and last-known-good recovery. Development and candidate artifacts remain unsigned/private until repository signing infrastructure is separately authorized. Stable metadata must reference the exact source-refresh manifest, build fingerprint, package hashes, qualification record, and recovery artifact. A promotion record must fail closed if any referenced digest is absent or changed. Never publish an unqualified kernel as stable.

## Synthetic checks

`tests/test-patch-series-audit.sh` covers ordered application, already-present changes, and conflicts. `tests/test-refresh-manifest.sh` uses a disposable Git repository and synthetic kernel archive to verify immutable commit recording, input hashes, version matching, and fail-closed source/config digest mismatch handling. The signature test checks verifier status parsing with a mocked `gpgv` protocol fixture; it does not perform cryptography. At use time the production helper invokes real `gpgv` on private snapshots of the supplied files. The signer and keyring digest still require independent trust establishment. These tests do not fetch source, evaluate dynamic PKGBUILD shell logic, sign packages, or test a live repository transaction.

Run `python3 scripts/validate-promotion-record.py RECORD.json --root ARTIFACT_ROOT` to validate a local JSON promotion record without changing repository metadata. It checks source, build, qualification, package, and recovery artifact digests. Candidate/stable channels require software qualification plus kernel and headers packages. Stable additionally requires a passing physical qualification record and a separately versioned, independently bootable recovery artifact. Paths must remain under the supplied artifact root. Run `bash tests/test-promotion-record.sh` for candidate acceptance, missing recovery, package mutation, and traversal rejection. This validates record integrity and declared gates; it cannot independently prove qualification claims or that a recovery kernel boots.

## Limitations and next steps

The manifest helper currently accepts a locally verified source archive and a pinned packaging commit; it does not discover upstream updates, download/verify signatures, parse dynamic shell expressions in PKGBUILDs, or infer that a downstream patch is semantically obsolete. Those operations require explicit review. Promotion-record validation is local-only and is not integrated with signed repository metadata or pacman. Repository creation, signing keys, pacman configuration, and actual stable promotion remain outside this development scope.
