# Recovery and later temporary boot procedure

Phase 1 stops before installation, boot entry creation, or physical activation. Keep the stock `linux-lts` image, modules, boot entry, and recovery initramfs intact. Do not run package installation commands from this project.

Before a separately scheduled hardware qualification, first prove SSH login from another host and retain a known-good stock boot path. Do not begin risky tests without an independent recovery route.

When the owner later authorizes hardware qualification, install only through a deliberate manual process. Build an independent initramfs preset using package base `linux-crackbook`; include modules in this order:

```text
MODULES=(apple_gmux i915 amdgpu)
```

Use the experimental kernel image stored at `/usr/lib/modules/6.18.67-2-crackbook/vmlinuz`. For a one-time GRUB test, select the experimental menu entry from GRUB's one-time menu or use `grub-reboot` only after confirming the entry identifier locally. Do not change the saved default. Boot once with the normal Radeon path and `apple_gmux.force_igd=0` first; only later test the opt-in value `apple_gmux.force_igd=1` after remote recovery is proven. If display initialization fails, reboot and select the preserved stock `linux-lts` entry. Never modify EFI variables, firmware, partitions, or thermal controls as recovery steps.
