# Linux CrackBook

Experimental Arch Linux kernel packaging for legacy dual-GPU Apple MacBook Pros, starting with MacBookPro11,5. Phase 1 is source review, reproducible packaging, and compile qualification on THICCpad. It does not authorize deployment or hardware experiments.

## Status

The repository is a packaging overlay, not a kernel source tree. Preserve the stock `linux-lts` and recovery initramfs. The proposed `linux-crackbook` package uses independent image/module paths and the headers package is independently named. Review `ROADMAP.md` and the qualification gates before using any build artifact.

The exact archived Arch packaging revision and the three upstream patch inputs must be pinned and recorded before building. See [upstream references](docs/upstream-references.md). No hardware function is claimed qualified by source review or compilation.
