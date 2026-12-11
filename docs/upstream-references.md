# Upstream references and provenance

Requested review inputs:

- Arch package `linux-lts 6.18.67-1`: https://archlinux.org/packages/core/x86_64/linux-lts/ and file list at https://archlinux.org/packages/core/x86_64/linux-lts/files/ . Obtain archived PKGBUILD/config from Arch packaging history and record the immutable commit ID plus checksums before build. The live package page is not itself an immutable build input.
- DDI-A four-lane quirk proposal: https://lists.openwall.net/linux-kernel/2026/09/17/2543
- GMUX proposal: https://lists.openwall.net/linux-kernel/2026/10/30/847
- T2 early Intel selection patch: https://github.com/t2linux/linux-t2-patches/blob/main/2009-apple-gmux-allow-switching-to-igpu-at-probe.patch . Resolve `main` to a commit and record blob SHA-256 before adoption; inspect dependencies and MMIO/indexed access differences. Do not apply the series wholesale.
- MacBookPro11,5 EFI reference: https://github.com/bbatchelder/macbookpro11-5-intel-efi
- VGA switcheroo documentation: https://www.kernel.org/doc/html/latest/gpu/vga-switcheroo.html
- Stable Linux v6.18.67 tag: https://kernel.googlesource.com/pub/scm/linux/kernel/git/stable/linux-stable.git/+/refs/tags/v6.18.67

Search results indicate the DDI-A quirk proposal exists, but do not establish whether it is included in exact stable v6.18.67. Confirm by inspecting `drivers/gpu/drm/i915/display/intel_display_device.c` in that source before deciding whether to backport. Preserve original author, sign-off, and license notices in each derived patch. Record immutable commit IDs and content hashes in a provenance manifest before incorporating external text.
