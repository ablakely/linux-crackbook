# Linux CrackBook

Experimental Arch kernel packaging for legacy dual-GPU Apple MacBook Pros, initially MacBookPro11,5. This repository contains packaging, config, ordered patches, validation scripts, and qualification documentation; kernel source and build artifacts are excluded.

## Phase 1 status

The target baseline is Arch `linux-lts 6.18.67-1`. Its packaging commit, kernel archive, exact config, downstream patches, and derived patch hashes are recorded in `docs/upstream-references.md` and `docs/source-manifest.sha256`. The Phase 2 corrective candidate increments pkgrel to 2: the kernel release and module directory are isolated as `6.18.67-2-crackbook`; headers are packaged separately as `linux-crackbook-headers`. Physical Intel-routing qualification remains outstanding.

The experimental `apple_gmux.force_igd=1` path is opt-in and restricted to the exact MacBookPro11,5 DMI strings, indexed GMUX, Intel `8086:0d26` at `0000:00:02.0`, and Radeon `1002:6821` at `0000:01:00.0`. Default Radeon routing remains unchanged when disabled. It is not a promise that GMUX routing alone fixes Intel AUX; panel power sequencing and firmware initialization may still matter.

## Build and validation

Use THICCpad or another build host. Verify resource availability first, then run:

```bash
SRCDEST="$PWD/dist" makepkg --verifysource -p PKGBUILD
sha256sum --check docs/source-manifest.sha256
scripts/compare-compiled-source.sh
scripts/build-packages.sh
scripts/inspect-packages.sh
```

The build helper uses four jobs by default, reuses an existing tree only when its source/config/build fingerprint matches, and writes its log under ignored `build/package-build.log`. `NO_BUILD=1 scripts/build-packages.sh` packages an existing verified build without compiling; it fails closed if the fingerprint is absent or stale. These commands do not install packages. See `docs/qualification.md` for qualification stages. Keep stock `linux-lts` and its recovery initramfs intact; do not install, activate, or boot the experimental kernel as part of Phase 1.
