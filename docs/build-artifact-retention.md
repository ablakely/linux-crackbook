# Build artifact retention policy

The project uses a slow mechanical drive with limited free space. Retention should favor reproducibility and recovery evidence over repeated source extraction, while deleting only derived files that can be recreated exactly.

## Always preserve

- `dist/linux-6.18.67.tar.xz` and its recorded checksum, Arch packaging inputs, pinned ACPICA tool archive, configuration, source manifests, and every committed patch.
- The current prepared/compiled kernel tree and its completed-build fingerprint. Do not use `NO_BUILD` or incremental packaging unless the fingerprint matches all source, patch, configuration, scripts, and outputs.
- Every generated kernel and headers package for pkgrel 3–6, including older candidate packages and their published SHA-256 records. Keep pkgrel 2 recovery inputs/packages if found later.
- Build logs, package-inspection evidence for the latest candidate, KUnit results, and qualification records.
- The newest fresh package-inspection extraction and the current QEMU KUnit source/output trees while they are supporting active source review.

## Safe cleanup candidates

`build/package-inspection.<random>` directories are fresh package extractions created only for inspection; the archives and recorded inspection commands can recreate them. Keep the newest successful extraction. Older extractions can be removed after confirming that no makepkg/pacman inspection is using them. This is the only cleanup performed in this checkpoint: four older directories, about 1.96 GiB total, were removed. All package archives and source/build fingerprints were retained.

The synthetic recovery-package test uses `build/recovery-package-test.*` and removes its temporary tree when it exits. Do not manually remove a directory with a running test process.

## Before a kernel build

1. Record `df -h .` and `du -sh build/* packages dist`.
2. Check for active build/package processes before removing any temporary directory.
3. Estimate new source/object, package staging, extraction, and log space from the previous build record. Keep enough space for completion and recovery; do not begin if the estimate would exhaust the filesystem.
4. Verify the exact source/patch/configuration fingerprint before reusing any object or packaging tree. A mismatch means reuse is refused; do not recreate or bypass the stamp to save time.
5. Retain the previous candidate packages until the new candidate's package contents, release, ownership, hashes, and qualification are recorded.

At the pkgrel-6 build, free space fell to roughly 13–15 GiB while generating packages. The owner has since removed unused virtual-machine images. On 2026-12-13 the workspace filesystem reported 76 GiB available (about 82 GB decimal), above the owner's 20 GB minimum. The retained package directory contains kernel and headers archives for pkgrel 3, 4, 5, and 6; the verified Linux 6.18.67 source archive and isolated ACPICA/Rust tools remain under `dist/`/`build/`. No revision-2 package archive or real recovery payload was found. Keep the current four-job limit while THICCpad is in use; monitor temperature and reduce or stop sustained builds at 90°C. The pkgrel-6 prepared source/output tree remains intact, but its completed fingerprint refuses reuse after later patch and metadata changes. No full pkgrel-26 build has started.
