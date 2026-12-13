#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
for cmd in makepkg pacman fakeroot; do
	command -v "$cmd" >/dev/null || { echo "missing test dependency: $cmd" >&2; exit 2; }
done
tmp=$(mktemp -d "$root/build/recovery-package-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/pkgs" "$tmp/build" "$tmp/input/boot" \
	"$tmp/input/usr/lib/modules/6.18.67-2-crackbook" \
	"$tmp/old" "$tmp/new" "$tmp/stage" "$tmp/empty-hooks"
input_modules="$tmp/input/usr/lib/modules/6.18.67-2-crackbook"
mkdir -p "$input_modules/kernel/drivers/test"
printf 'revision two kernel\n' > "$tmp/input/boot/vmlinuz"
printf 'revision two initramfs\n' > "$tmp/input/boot/initramfs.img"
printf 'kernel/drivers/test/recovery.ko:\n' > "$input_modules/modules.dep"
printf 'alias pci:v00001002d00006821* recovery\n' > "$input_modules/modules.alias"
printf '# empty fixture\n' > "$input_modules/modules.builtin"
printf 'kernel/drivers/test/recovery.ko\n' > "$input_modules/modules.order"
printf 'revision two module\n' > "$input_modules/kernel/drivers/test/recovery.ko"

mkdir -p "$tmp/recovery"
cp "$root/packaging/recovery/PKGBUILD" "$tmp/recovery/PKGBUILD"
(
	cd "$tmp/recovery"
	CRACKBOOK_RECOVERY_ROOT="$tmp/input" BUILDDIR="$tmp/build" \
		PKGDEST="$tmp/pkgs" makepkg --nodeps --noconfirm --cleanbuild >/dev/null
)
recovery_pkg=$(find "$tmp/pkgs" -maxdepth 1 -name 'linux-crackbook-recovery-*.pkg.tar.*' -print -quit)
[[ -n $recovery_pkg ]]

make_fixture_kernel_pkg() {
	local dir=$1 release=$2 kernel_release=$3
	mkdir -p "$dir/boot" "$dir/usr/lib/modules/$kernel_release"
	cat > "$dir/PKGBUILD" <<EOF
pkgname=linux-crackbook
pkgver=6.18.67
pkgrel=$release
arch=('x86_64')
license=('GPL-2.0-only')
package() {
  install -Dm0644 /dev/null "\$pkgdir/boot/vmlinuz-linux-crackbook"
  install -Dm0644 /dev/null "\$pkgdir/boot/initramfs-linux-crackbook.img"
  install -Dm0644 /dev/null "\$pkgdir/usr/lib/modules/$kernel_release/modules.dep"
  install -Dm0644 /dev/null "\$pkgdir/usr/lib/modules/$kernel_release/modules.alias"
  install -Dm0644 /dev/null "\$pkgdir/usr/lib/modules/$kernel_release/modules.builtin"
  install -Dm0644 /dev/null "\$pkgdir/usr/lib/modules/$kernel_release/kernel/test.ko"
}
EOF
	(
		cd "$dir"
		BUILDDIR="$tmp/build" PKGDEST="$tmp/pkgs" \
			makepkg --nodeps --noconfirm --cleanbuild >/dev/null
	)
}
make_fixture_kernel_pkg "$tmp/old" 2 6.18.67-2-crackbook
make_fixture_kernel_pkg "$tmp/new" 15 6.18.67-15-crackbook
old_pkg=$(find "$tmp/pkgs" -maxdepth 1 -name 'linux-crackbook-6.18.67-2-*.pkg.tar.*' -print -quit)
new_pkg=$(find "$tmp/pkgs" -maxdepth 1 -name 'linux-crackbook-6.18.67-15-*.pkg.tar.*' -print -quit)
[[ -n $old_pkg && -n $new_pkg ]]

cat > "$tmp/pacman.conf" <<EOF
[options]
Architecture = auto
SigLevel = Never
RootDir = $tmp/stage
DBPath = $tmp/stage/var/lib/pacman
CacheDir = $tmp/stage/var/cache/pacman/pkg
HookDir = $tmp/empty-hooks
EOF
mkdir -p "$tmp/stage/var/lib/pacman" "$tmp/stage/var/cache/pacman/pkg"
pacman_stage=(--config "$tmp/pacman.conf" --root "$tmp/stage" --noconfirm)
fakeroot pacman "${pacman_stage[@]}" -U "$old_pkg" >/dev/null

# The replacement and recovery packages are installed in one staged upgrade.
# This validates that pacman can transfer revision-2 module ownership while
# the new primary package takes the generic boot paths.
fakeroot pacman "${pacman_stage[@]}" -U "$new_pkg" "$recovery_pkg" >/dev/null

recovery_modules="$tmp/stage/usr/lib/modules/6.18.67-2-crackbook"
[[ -s "$tmp/stage/boot/vmlinuz-linux-crackbook-2" ]]
[[ -s "$tmp/stage/boot/initramfs-linux-crackbook-2.img" ]]
[[ -s "$recovery_modules/modules.dep" && -s "$recovery_modules/modules.alias" &&
   -s "$recovery_modules/modules.builtin" &&
   -s "$recovery_modules/kernel/drivers/test/recovery.ko" ]]
[[ ! -e "$tmp/stage/usr/lib/modules/6.18.67-2-crackbook/build" ]]
fakeroot pacman "${pacman_stage[@]}" -Q linux-crackbook linux-crackbook-recovery
recovery_db=$(find "$tmp/stage/var/lib/pacman/local" -mindepth 1 -maxdepth 1 \
	-type d -name 'linux-crackbook-recovery-*' -print -quit)
[[ -n $recovery_db ]]
grep -Fqx 'usr/lib/modules/6.18.67-2-crackbook/modules.dep' \
	"$recovery_db/files"
fakeroot pacman "${pacman_stage[@]}" -R linux-crackbook >/dev/null
[[ -s "$recovery_modules/modules.dep" && -s "$tmp/stage/boot/vmlinuz-linux-crackbook-2" ]]
[[ -f $recovery_db/files ]]
echo 'Synthetic pacman upgrade/remove preserved separately owned revision-2 recovery files.'
