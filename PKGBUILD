# Arch linux-lts-derived packaging scaffold. Populate only from the archived
# 6.18.67-1-lts PKGBUILD and config after verifying its package commit/checksums.
# This placeholder deliberately fails closed until immutable inputs are pinned.
pkgbase=linux-crackbook
pkgname=(linux-crackbook linux-crackbook-headers)
pkgver=6.18.67
pkgrel=1
arch=(x86_64)
url=https://github.com/aaron/linux-crackbook
license=(GPL-2.0-only)
makedepends=(bc cpio gettext libelf pahole perl python rsync tar xz)
options=('!strip')
source=()
sha256sums=()

prepare() {
  echo 'Pin and verify the exact Arch linux-lts packaging revision before building.' >&2
  return 1
}
