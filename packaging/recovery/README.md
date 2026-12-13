# Revision-2 recovery package

`PKGBUILD` describes a separately owned package for the already qualified
`6.18.67-2-crackbook` kernel. It uses immutable boot filenames and keeps the
matching module release at `/usr/lib/modules/6.18.67-2-crackbook`; it does not
provide headers or regenerate an initramfs.

Build input is a verified staging tree with this layout:

```text
boot/vmlinuz
boot/initramfs.img
usr/lib/modules/6.18.67-2-crackbook/{modules.dep,modules.alias,modules.builtin,...}
```

Set `CRACKBOOK_RECOVERY_ROOT` to that tree when running `makepkg`. The builder
rejects missing images, required module indexes, or an empty module set. It
copies the module tree and strips only optional `build` and `source` links,
which would otherwise point to development files owned by another package.

This is a package design, not yet a qualified migration. Exact revision-2
package inputs are not present on THICCpad, and no pacman transaction has been
run against CrackBook. `tests/test-recovery-package-coexistence.sh` constructs
synthetic packages and exercises the upgrade transaction in an isolated pacman
root. Physical recovery still requires preserving the real revision-2 image,
initramfs, and module tree before a future package upgrade, plus independently
verifying stock LTS and SSH recovery.
