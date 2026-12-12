# Linux CrackBook

Experimental Arch kernel packaging for legacy dual-GPU Apple MacBook Pros, initially MacBookPro11,5. This repository contains packaging, config, ordered patches, validation scripts, and qualification documentation; kernel source and build artifacts are excluded.

## Phase 1 status

The target baseline is Arch `linux-lts 6.18.67-1`. Its packaging commit, kernel archive, exact config, downstream patches, and derived patch hashes are recorded in `docs/upstream-references.md` and `docs/source-manifest.sha256`. The Phase 2 corrective candidate increments pkgrel to 2: the kernel release and module directory are isolated as `6.18.67-2-crackbook`; headers are packaged separately as `linux-crackbook-headers`. Owner-supplied physical testing qualified Intel routing, native Retina output, Intel desktop, and Radeon PRIME offload; see `docs/hardware-evidence.md`.

The experimental `apple_gmux.force_igd=1` path is opt-in and restricted to the exact MacBookPro11,5 DMI strings, indexed GMUX, Intel `8086:0d26` at `0000:00:02.0`, and Radeon `1002:6821` at `0000:01:00.0`. The qualified Intel boot used `initcall_blacklist=sysfb_init` for framebuffer-console handoff. It trained four lanes at HBR 2.7 Gbps per lane. Revision 1 has the physically qualified Radeon-control boot; revision 2 has the hybrid/Intel desktop and Radeon PRIME qualification, without a separately reported Radeon-default boot. No AMDGPU runtime-PM transition has been qualified; see `docs/runtime-pm-analysis.md`.

## Build and validation

Use THICCpad or another build host. Verify resource availability first, then run:

```bash
SRCDEST="$PWD/dist" makepkg --verifysource -p PKGBUILD
sha256sum --check docs/source-manifest.sha256
scripts/compare-compiled-source.sh
scripts/build-packages.sh
scripts/inspect-packages.sh
```

The build helper uses four jobs by default, reuses an existing tree only when its source/config/build fingerprint matches, and writes its log under ignored `build/package-build.log`. `NO_BUILD=1 scripts/build-packages.sh` packages an existing verified build without compiling; it fails closed if the fingerprint is absent or stale. These commands do not install packages. `scripts/gen-grub-hybrid-entries.sh` prints additive hybrid and Radeon fallback entries and never edits boot files. See `docs/qualification.md` and `docs/recovery.md`; keep stock `linux-lts` and its recovery initramfs intact.
