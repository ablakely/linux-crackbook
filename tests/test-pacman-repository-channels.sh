#!/usr/bin/env bash
set -euo pipefail

for tool in fakeroot pacman repo-add bsdtar zstd; do
	command -v "$tool" >/dev/null || { echo "missing test dependency: $tool" >&2; exit 2; }
done

# Run the entire fixture in one fakeroot process. All pacman roots, package
# archives, repo databases, caches, and logs remain inside this disposable tree.
if [[ -z ${FAKEROOTKEY:-} ]]; then
	exec fakeroot "$0" --fakeroot-child
fi

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d "$root/build/pacman-channel-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

make_pkg() {
	local name=$1 version=$2 payload=$3 out=$4
	local dir="$tmp/pkgroot/$name"
	rm -rf -- "$dir"
	mkdir -p -- "$dir"
	cat > "$dir/.PKGINFO" <<PKGINFO
pkgname = $name
pkgbase = $name
pkgver = $version
pkgdesc = Linux CrackBook isolated channel fixture
url = https://example.invalid/linux-crackbook-fixture
builddate = 1
packager = Linux CrackBook test
size = 64
arch = x86_64
PKGINFO
	mkdir -p -- "$dir/usr/lib/modules/$payload" "$dir/boot"
	printf '%s\n' "$version" > "$dir/usr/lib/modules/$payload/release"
	case $name in
		linux-crackbook)
			printf '%s\n' "$payload" > "$dir/boot/vmlinuz-linux-crackbook" ;;
		linux-crackbook-recovery)
			printf '%s\n' "$payload" > "$dir/boot/vmlinuz-linux-crackbook-2" ;;
		linux-lts-fixture)
			printf '%s\n' "$payload" > "$dir/boot/vmlinuz-linux-lts" ;;
	esac
	(
		cd "$dir"
		bsdtar --uid 0 --gid 0 --uname root --gname root -cf - .PKGINFO boot usr | zstd -q -o "$out"
	)
}

stable="$tmp/repo/stable"
candidate="$tmp/repo/candidate"
mkdir -p "$stable" "$candidate"

make_pkg linux-crackbook 6.18.67-7 6.18.67-7-crackbook "$stable/linux-crackbook-6.18.67-7-x86_64.pkg.tar.zst"
make_pkg linux-crackbook 6.18.67-8 6.18.67-8-crackbook "$candidate/linux-crackbook-6.18.67-8-x86_64.pkg.tar.zst"
make_pkg linux-crackbook-recovery 6.18.67-2 6.18.67-2-crackbook "$stable/linux-crackbook-recovery-6.18.67-2-x86_64.pkg.tar.zst"
make_pkg linux-lts-fixture 6.18.67-1 6.18.67-1-lts "$stable/linux-lts-fixture-6.18.67-1-x86_64.pkg.tar.zst"

env -u FAKEROOTKEY -u LD_PRELOAD repo-add "$stable/stable.db.tar.gz" \
	"$stable"/*.pkg.tar.zst >/dev/null
env -u FAKEROOTKEY -u LD_PRELOAD repo-add "$candidate/candidate.db.tar.gz" \
	"$candidate/linux-crackbook-6.18.67-8-x86_64.pkg.tar.zst" >/dev/null

stage="$tmp/root"
mkdir -p "$stage/var/lib/pacman/sync" "$stage/var/cache/pacman/pkg" "$stage/var/log"

write_config() {
	local channel=$1
	cat > "$tmp/pacman.conf" <<CONFIG
[options]
RootDir = $stage
DBPath = $stage/var/lib/pacman/
CacheDir = $stage/var/cache/pacman/pkg/
LogFile = $stage/var/log/pacman.log
Architecture = x86_64
SigLevel = Never

[$channel]
Server = file://$tmp/repo/$channel
SigLevel = Never
CONFIG
}

run_pacman() {
	if ! pacman --config "$tmp/pacman.conf" "$@" \
		>"$tmp/pacman.out" 2>>"$tmp/pacman.err"; then
		cat "$tmp/pacman.out" "$tmp/pacman.err" >&2
		return 1
	fi
}

write_config stable
run_pacman -Sy --noconfirm
run_pacman -S --noconfirm linux-crackbook linux-crackbook-recovery linux-lts-fixture

[[ $(cat "$stage/boot/vmlinuz-linux-crackbook") == 6.18.67-7-crackbook ]]
[[ $(cat "$stage/boot/vmlinuz-linux-crackbook-2") == 6.18.67-2-crackbook ]]
[[ $(cat "$stage/boot/vmlinuz-linux-lts") == 6.18.67-1-lts ]]
run_pacman -Ql linux-crackbook-recovery
grep -Fq '/boot/vmlinuz-linux-crackbook-2' "$tmp/pacman.out"

write_config candidate
run_pacman -Sy --noconfirm
run_pacman -Syu --noconfirm
[[ $(cat "$stage/boot/vmlinuz-linux-crackbook") == 6.18.67-8-crackbook ]]
[[ $(cat "$stage/boot/vmlinuz-linux-crackbook-2") == 6.18.67-2-crackbook ]]
[[ $(cat "$stage/boot/vmlinuz-linux-lts") == 6.18.67-1-lts ]]

run_pacman -R --noconfirm linux-crackbook
[[ ! -e "$stage/boot/vmlinuz-linux-crackbook" ]]
[[ $(cat "$stage/boot/vmlinuz-linux-crackbook-2") == 6.18.67-2-crackbook ]]
[[ $(cat "$stage/boot/vmlinuz-linux-lts") == 6.18.67-1-lts ]]
run_pacman -Q linux-crackbook-recovery linux-lts-fixture

echo 'PASS: isolated pacman stable-to-candidate upgrade preserves revision-2 recovery and stock LTS; primary removal leaves both recovery paths owned'
echo 'LIMIT: synthetic payload/repository transaction only; does not qualify real kernel, initramfs, package scripts, signatures, GRUB, or bootability'
