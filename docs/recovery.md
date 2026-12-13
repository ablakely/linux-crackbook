# Additive install and recovery procedure (not executed)

The physically qualified graphics baseline is revision 2 (`6.18.67-2-crackbook`). It qualified Intel hybrid output and PRIME; it did not qualify runtime PM. Keep that exact kernel, initramfs, and module tree, as well as stock Arch LTS, independently bootable. Pkgrel 5 is software-built and package-inspected but uninstalled and not physically qualified. The commands below are preparation for separately authorized installation; this repository has not executed them.

## Preserve revision 2 before a package upgrade

The package name is unchanged between revisions, so upgrading may remove revision 2's files from `/usr/lib/modules/6.18.67-2-crackbook`. Before an upgrade, verify the real image/initramfs paths and free space, then preserve a standalone copy outside package-owned paths. Substitute the actual initramfs path shown by the current boot entry:

```sh
sudo install -d -m 0755 /var/lib/linux-crackbook-recovery/6.18.67-2-crackbook
sudo cp -a /usr/lib/modules/6.18.67-2-crackbook \
  /var/lib/linux-crackbook-recovery/6.18.67-2-crackbook/modules
sudo cp -a /boot/vmlinuz-crackbook-2 \
  /var/lib/linux-crackbook-recovery/6.18.67-2-crackbook/vmlinuz
sudo cp -a /boot/initramfs-crackbook-2.img \
  /var/lib/linux-crackbook-recovery/6.18.67-2-crackbook/initramfs.img
sudo sha256sum /var/lib/linux-crackbook-recovery/6.18.67-2-crackbook/{vmlinuz,initramfs.img}
```

Use the actual qualified revision-2 paths if they differ. Preserve the matching module tree and record the hashes. If the package manager removes the old module directory, restoring it from this backup is a recovery action; do not create symlinks or copy files back until the package transaction is complete and the ownership result is understood. Verify stock LTS still has its own image, initramfs, module directory, and menu entry.

The independent `linux-crackbook-recovery` package layout has passed a synthetic staged pacman upgrade/removal test. It is not yet built from the owner's real revision-2 files: the exact revision-2 image, initramfs, and complete module tree must be staged and verified before that package can serve as recovery.

## Prepare candidate entries

Create a distinct initramfs for the exact candidate release; do not overwrite either revision 2 or stock initramfs. Include `apple_gmux`, then `i915`, then `amdgpu` in the initramfs module list so GMUX routing is available before GPU probe. Confirm the generated image contains these modules and matches the candidate release. Do not rely on paths from this example until package content has been inspected.

The output-only generator prints three additive entries: candidate hybrid with GMUX runtime PM disabled, candidate hybrid with GMUX runtime PM enabled under an explicit no-external-display/audio assertion, and a Radeon fallback entry with GMUX runtime PM disabled. Never choose the experimental entry if an HDMI/Thunderbolt display or associated audio is connected or may be hotplugged during that boot. Example invocation (replace UUID and GRUB-visible paths with values verified on CrackBook):

```sh
scripts/gen-grub-hybrid-entries.sh \
  --boot-uuid 12345678-1234-1234-1234-123456789abc \
  --linux-path /vmlinuz-linux-crackbook \
  --initrd-path /initramfs-linux-crackbook.img \
  --kernel-args 'root=UUID=REPLACE-ME rw quiet'
```

Review the generated output locally. If later authorized, append it to a separate additive GRUB custom-entry file without replacing generated Arch entries or other owner entries. Never edit the saved default during qualification. The hybrid entries carry the physically qualified display workaround `initcall_blacklist=sysfb_init`; the Radeon recovery path does not.

Use paths that have been verified to refer to pkgrel 5's kernel image and matching initramfs. Preserve existing stock Arch LTS and revision-2 entries independently; the generator adds only the three pkgrel-5 choices and does not create or replace either recovery entry.

## Physical qualification sequence (requires separate authorization)

Before the first reboot, confirm SSH login from another machine, power supply, a recovery operator, and visible stock LTS, revision-2, and Radeon-control entries. Select each test entry once from GRUB's one-time menu; do not change saved defaults.

1. Boot the candidate with `amdgpu.gmux_runpm=0`. Check kernel release, GMUX-before-i915 order, Intel-native 2880x1800 output, active `i915drmfb` framebuffer console, Intel rendering, and Radeon `DRI_PRIME=pci-0000_01_00_0` rendering.
2. Do not use the generated runtime-PM entry until its software defects are resolved and separately authorized physical qualification begins. It supplies `amdgpu.gmux_runpm=1 amdgpu.gmux_external_unplugged=1`; the second parameter asserts that every external display and associated audio remain disconnected and will not be hotplugged for the whole boot. A detected connected Radeon connector vetoes suspend, but Radeon has no implemented hotplug wake while off.
3. Do not treat a successful probe or switcheroo state as proof that power changed. Only under separate authorization and after the topology gate is genuinely met, begin with idle observation; then collect PCI config availability, GMUX completion, Radeon runtime state, and board-level power evidence without directly writing power controls.
4. Test PRIME wake and repeated suspend/resume only after a single controlled transition succeeds. Check audio playback and HDMI/DP audio, every external connector and hotplug path, active display/fence/render clients, and driver unbind/removal. Verify wake ordering and no register access before PCI identity/configuration restore.
5. Test system suspend/resume from Radeon active and runtime-suspended states, then battery behavior. Stop on a timeout, uncertain power state, missing PCI function, config mismatch, GPU reset, ring timeout, display loss, failed wake, or loss of SSH/recovery.

These procedures do not assert that any runtime-PM candidate is physically qualified. Do not force `amdgpu.runpm=1/2`, write runtime PM sysfs controls, write GMUX registers, manually power down the Radeon, modify firmware/EFI/partitions, or disable thermal protection.
