# Recovery

Phase 1 does not deploy. Preserve stock `linux-lts`, its modules, boot entry, and recovery initramfs. Any future temporary GRUB boot must select the experimental entry for one boot only and leave the default untouched. Before hardware experiments, qualify SSH recovery from another host and document a known-good stock boot path. If display initialization fails, reboot into the stock entry; do not alter firmware, EFI variables, partitions, or bootloader installation as part of this project.
