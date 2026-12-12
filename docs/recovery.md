# Additive install and recovery procedure (not executed)

The physically qualified graphics baseline is revision 2 (`6.18.67-2-crackbook`). It qualified Intel hybrid output and PRIME; it did not qualify runtime PM. Keep that exact kernel, initramfs, and module tree, as well as stock Arch LTS, independently bootable. Revision 3 runtime PM remains experimental and unqualified. The commands below are preparation for a separately authorized installation; this repository has not executed them.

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

## Prepare revision 3 entries

Create a distinct initramfs for `6.18.67-3-crackbook`; do not overwrite either revision 2 or stock initramfs. Include `apple_gmux`, then `i915`, then `amdgpu` in the initramfs module list so GMUX routing is available before GPU probe. Confirm the generated image contains these modules and matches the candidate release.

The output-only generator prints three additive entries: revision 3 hybrid with GMUX runtime PM explicitly disabled, revision 3 hybrid with the experimental parameter explicitly enabled, and a Radeon fallback entry with Intel selection and GMUX runtime PM disabled. Example invocation (replace UUID and GRUB-visible paths with values verified on CrackBook):

```sh
scripts/gen-grub-hybrid-entries.sh \
  --boot-uuid 12345678-1234-1234-1234-123456789abc \
  --linux-path /vmlinuz-crackbook-3 \
  --initrd-path /initramfs-crackbook-3.img \
  --kernel-args 'root=UUID=REPLACE-ME rw quiet'
```

Review the generated output locally. If later authorized, append it to a separate additive GRUB custom-entry file without replacing generated Arch entries or other owner entries. Never edit the saved default during qualification. The hybrid entries carry the physically qualified display workaround `initcall_blacklist=sysfb_init`; the Radeon recovery path does not.

## Physical qualification sequence (requires separate authorization)

Before the first reboot, confirm SSH login from another machine, power supply, a recovery operator, and visible stock LTS, revision-2, and Radeon-control entries. Select each test entry once from GRUB's one-time menu; do not change saved defaults.

1. Boot revision 3 with `amdgpu.gmux_runpm=0`. Check kernel release, GMUX-before-i915 order, Intel-native 2880x1800 output, active `i915drmfb` framebuffer console, Intel rendering, and Radeon `DRI_PRIME=pci-0000_01_00_0` rendering.
2. Reboot revision 3 with `amdgpu.gmux_runpm=1` only after the disabled boot is stable. Capture GMUX refusal/eligibility diagnostics. The current source requires the exact identity, GMUX 4.0.20+GPE, Intel default routing, and external route already on Intel; the observed CrackBook external route does not meet this gate, so this candidate is expected to refuse activation unless a new read-only qualification establishes otherwise.
3. Do not treat a successful probe or switcheroo state as proof that power changed. Only under separate authorization and after the topology gate is genuinely met, begin with idle observation; then collect PCI config availability, GMUX completion, Radeon runtime state, and board-level power evidence without directly writing power controls.
4. Test PRIME wake and repeated suspend/resume only after a single controlled transition succeeds. Check audio playback and HDMI/DP audio, every external connector and hotplug path, active display/fence/render clients, and driver unbind/removal. Verify wake ordering and no register access before PCI identity/configuration restore.
5. Test system suspend/resume from Radeon active and runtime-suspended states, then battery behavior. Stop on a timeout, uncertain power state, missing PCI function, config mismatch, GPU reset, ring timeout, display loss, failed wake, or loss of SSH/recovery.

These procedures do not assert that revision 3 is physically qualified. Do not force `amdgpu.runpm=1/2`, write runtime PM sysfs controls, write GMUX registers, manually power down the Radeon, modify firmware/EFI/partitions, or disable thermal protection.
