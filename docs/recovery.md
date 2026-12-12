# Recovery and temporary boot procedure

The pkgrel 2 hybrid graphics path has passed owner-supplied physical qualification. This repository still does not install packages, create GRUB files, or activate a kernel. Keep the stock `linux-lts` image, modules, boot entry, and recovery initramfs intact.

Before a separately scheduled hardware qualification, first prove SSH login from another host and retain a known-good stock boot path. Do not begin risky tests without an independent recovery route.

For a separately authorized setup, install only through a deliberate manual process. Build an independent initramfs preset using package base `linux-crackbook`; include modules in this order:

```text
MODULES=(apple_gmux i915 amdgpu)
```

Use the experimental kernel image stored at `/usr/lib/modules/6.18.67-2-crackbook/vmlinuz`. The helper `scripts/gen-grub-hybrid-entries.sh` can print two additive entries when supplied with the UUID containing the kernel/initramfs, their GRUB-visible paths, and ordinary root/kernel arguments. Review its output; it only writes to stdout and never invokes `grub-mkconfig`, writes under `/etc`, or changes the saved default. If later authorized, place reviewed entries in an additive custom entry source while preserving generated stock entries. Confirm the stock LTS and Radeon recovery entries remain visible before any one-time boot.

The hybrid entry includes `apple_gmux.force_igd=1 initcall_blacklist=sysfb_init`. The Radeon fallback entry sets `apple_gmux.force_igd=0` and omits the framebuffer workaround. Use GRUB's one-time menu selection; do not change the saved default. If the desktop fails, reboot to preserved stock `linux-lts` or the Radeon fallback. Before any such boot, qualify SSH recovery from another host. Never modify EFI variables, firmware, partitions, thermal controls, or power management as recovery steps.
