# Maintainer: Andreas Radke <andyrtr@archlinux.org>

pkgbase=linux-crackbook
pkgver=6.18.67
pkgrel=29
pkgdesc='LTS Linux'
url='https://github.com/ablakely/linux-crackbook'
arch=(
  x86_64
)
makedepends=(
  bc
  binutils
  cpio
  gettext
  glibc
  libelf
  libgcc
  openssl
  pahole
  perl
  python
  rust
  rust-bindgen
  rust-src
  tar
  xxhash
  xz
  zlib
  zstd
)
options=(
  !debug
  !strip
)
_srcname=linux-$pkgver
_srctag=v$pkgver
source=(
  https://cdn.kernel.org/pub/linux/kernel/v${pkgver%%.*}.x/${_srcname}.tar.xz
  0001-add-sysctl-to-allow-disabling-unprivileged-CLONE_NEW.patch
  0002-drm-amdgpu-avoid-memory-allocation-in-the-critical-c.patch
  0003-drm-amdgpu-use-GFP_ATOMIC-instead-of-NOWAIT-in-the-c.patch
  0001-i915-macbookpro11-5-ddi-a-four-lanes.patch
  0002-apple-gmux-indexed-igd-routing.patch
  0003-apple-gmux-routing-diagnostics.patch
  0004-apple-gmux-indexed-transactions.patch
  0005-vga-switcheroo-power-errors.patch
  0006-amdgpu-indexed-gmux-runtime-pm.patch
  0007-apple-gmux-kunit-tests.patch
  0008-amdgpu-gmux-off-access-guards.patch
  0009-apple-gmux-access-guard-tests.patch
  patches/0010-amdgpu-gmux-external-route-policy.patch
  patches/0011-apple-gmux-initialize-completion-before-notify.patch
  patches/0012-amdgpu-detect-runtime-pm-once.patch
  patches/0013-amdgpu-gmux-suspend-rollback.patch
  patches/0014-vga-switcheroo-gmux-only-readiness.patch
  patches/0015-amdgpu-gmux-postclose-resume-failure.patch
  patches/0016-amdgpu-gmux-postclose-access-test.patch
  patches/0017-amdgpu-gmux-suspend-rollback-error.patch
  patches/0018-amdgpu-gmux-open-file-cleanup-gate.patch
  patches/0019-amdgpu-gmux-internal-client-suspend-gate.patch
  patches/0020-amdgpu-gmux-system-sleep-client-gate.patch
  patches/0021-fbcon-select-registered-handoff.patch
  patches/0022-amdgpu-dm-guard-irq-on-gmux-loss.patch
  patches/0023-amdgpu-skip-kms-shutdown-on-device-loss.patch
  patches/0024-amdgpu-gmux-release-remove-serialization.patch
  patches/0025-amdgpu-gmux-quiesce-irq-after-access-loss.patch
  patches/0026-amdgpu-gmux-skip-ip-ungate-after-access-loss.patch
  patches/0027-amdgpu-gmux-skip-irq-disable-callbacks-after-access-loss.patch
  patches/0028-amdgpu-dm-guard-queued-work-after-gmux-loss.patch
  patches/0029-amdgpu-dm-guard-async-work-after-gmux-loss.patch
  patches/0030-amdgpu-dm-flush-pending-idle-work.patch
  patches/0031-amdgpu-dm-drain-vrr-offload-work.patch
  patches/0032-amdgpu-dm-flush-vrr-before-d3.patch
  patches/0033-amdgpu-dm-irq-handler-lifetime.patch
  patches/0034-amdgpu-gmux-hpd-work-reference.patch
  patches/0035-amdgpu-gmux-clear-bus-master-on-resume-failure.patch
  patches/0036-amdgpu-dm-display-validation-context.patch
  patches/0037-amdgpu-gmux-suspend-rollback-stage.patch
  patches/0038-amdgpu-gmux-preserve-sleep-state-on-resume-error.patch
  patches/0039-fbmem-ignore-fbcon-takeover-failure.patch
)
source_x86_64=(config.x86_64)
validpgpkeys=(
  ABAF11C65A2970B130ABE3C479BE3E4300411886  # Linus Torvalds
  647F28654894E3BD457199BE38DBBDC86092693E  # Greg Kroah-Hartman
)
sha256sums=(
  '5101aecb9198c8153f6915b5f5186333b8e5f01b7f19ae465f39c14dc3a0a54c'
  'fc4525901142589d4bf7d2b8d1bc474647bff879e610147cd3498eca935a2289'
  'a5497e9e0a47a581cf7d259419b1ede98096512d2e671222caf59a06816c9167'
  '44caa7c6a79055539f16ab118bece58934cdf93557643a50017634366c864b91'
  '59b08f0a8ce6e7f2b4e562ba3693221a8a4cf07851210945c947c4312ea28041'
  'f74b8fed08bf8afa94e84e425b7b3a5b4c2d1ed0629f54f4ff87ad919614ce55'
  'f39d4813ef97534f0aca50db6f7169618769f5bc2b048bb31fc1ecbf139ec088'
  '86cdbc5c49d41767d0969975cf3c09c505be59288fcbdd11254561786097bacf'
  '46e402c6016e758aa73b8d2be4b8506cc9a30e659793fc85f951106c8888daa5'
  'd14e268f3d7efe555f7543bbaf4bbfcd57cdaf0cdcb34a254d21c9189cedd978'
  'c5567ed70e171efb9d22748f71d2cd5cdc6b14d4bca330d89bf42d7f1db9fd21'
  'da69f8b7e8edebe027b84a4843b0bcc72809002c7f9cd4424e92f0c84d77886f'
  'a7469c971287c77c0174476c7ad8bbe23f03333c77f1de613ca511f645168f6b'
  'edc486839643c2cc5d3894b8d2c28f5418ebde5ed28c5678604f492771584c76'
  '2920e73a717a160bed2125479c18624e0f2530fcc6354098ab01351defd4db22'
  '00685714682689028a8b1613b1e26c8c05be94e02c01d84795e5a533dc09e'
  '3a6df1c0b6f436f810c9b61d5faab03489bcb4d89f2275a60b09496d328c386d'
  '5300e81d075f0b0eb6c42d2cee31a8b34ddfdce3f7457eb765d3c15f78c91fa2'
  '1e7160a0d1bbe21cb94c3566e0402fd362960f68a4955a81729462f6884f3e72'
  '5af40fa98480a7309bd165286a01c5904e73ecda9b5a385bf5eefa987ae0fb51'
  'bf94975de6503daeb91e2fccbfb25f2ed85a530d8954e81a8f5069a28e472fdb'
  '1515e94b80cd5f08972ba63f470d482165a38b37754017a8273f72c8780f546e'
  'ad9ea3221cabc8f74efdd3884c5b89015390fd6df29fa646388532f0e73ad6a0'
  'e21bafae509183c9c64d80f868a2b8c036aff9c39c5e51992448fe194c1b5c84'
  '80fd5d4ed37808adf5cf2523107390ebfd34932dc18c9f7dd62de148f0865d30'
  '5b1f4c30ac40a78f3cda07c71262bc445e59331ad4209475749f16ebaa66d1ba'
  '52678257e0da1018bcf9c9a6c2b41e151a74fd4d4a153d3be60caac609229138'
  '6d58b663c73d3001563fd16d92fa8d4895c39851c2188884e2f4a2d092d74bc0'
  'c6e873c7474674f3920fb8fffcc51e1d46d239f18d5b3bd2d126a1c6888538b6'
  'c0eec29b7ef4e020005075b0e636d555ca4fd41bd6b7ca9e5c71181a41b29fc4'
  '097b295f340471ba624f3917cfb75fba7ee4924775f006a6d61c584e17fcba8e'
  '2c8da2b03e1a78588bac1929aa66b9c88183cdd66cc555631965fee41df73d20'
  'ad881d6c37d26a3b0045e594f658dbea09d962ae6d0d00c53b6212e61c12e838'
  'a870523a2bc5db1ac6f830e0b74f1dce086f863481c9b5c134b0fd64581282f7'
  'b4220c1b8e1c98cd99fdf8df7698222062846bc54eac3f8825b75f0e7cbd4503'
  '57454088f2cb7cfcda1b38ef2c78dd8681901fb98408727343f587c67f288999'
  '60b945ad78401768a6ed96c57a046a18c5712978042a28e4d907a6ffdabfa76f'
  '59d6cdea5e5e3340f6ba4e4b19aa1ab342dc2a944821d22049453697ce5f146e'
  '818d34b4463f25eeb0f262a3580c74688ed3a9705f9540990d061d8a612679d0'
  'a1f88f908f6fc78f3b77d452434d2274589df7b4488b4b0f1800512311fcdd02'
  'c435e68c01634bf91230cd149bfb651f4c8c8c4045afb31d4db2047abdea7a8a'
  'a2993dac093613f792e1f173459e6e473f13b7681a80e9c5890fffa07c03662b'
  'a58a731c29783b9b8146fa95f75a0146205ad4f0ca78514c061bff3a245bb39c'
)
sha256sums_x86_64=('97daf031987d101e996715376de23e7ffbe56d47157252adae39013017e70a9c')
b2sums_x86_64=('badfee7e003f51cf65fff32dbc138f1e3d39693784c934febb0223228bed72a402e0a56e37f612068caddd874d179ee0ce370a894a004c3852dc0ceb0555088a')
# https://www.kernel.org/pub/linux/kernel/v6.x/sha256sums.asc

export RUSTC=rustc
export BINDGEN=bindgen
export CC=gcc
export KBUILD_BUILD_HOST=archlinux
export KBUILD_BUILD_USER=$pkgbase
export KBUILD_BUILD_TIMESTAMP="$(date -Ru${SOURCE_DATE_EPOCH:+d @$SOURCE_DATE_EPOCH})"

prepare() {
  cd $_srcname

  echo "Setting version..."
  echo "-$pkgrel" > localversion.10-pkgrel
  echo "${pkgbase#linux}" > localversion.20-pkgname

  local src
  for src in "${source[@]}"; do
    src="${src%%::*}"
    src="${src##*/}"
    src="${src%.zst}"
    [[ $src = *.patch ]] || continue
    echo "Applying patch $src..."
    patch -Np1 < "../$src"
  done

  echo "Setting config..."
  cp ../config.$CARCH .config
  make olddefconfig
  diff -u ../config.$CARCH .config || :

  make -s kernelrelease > version
  echo "Prepared $pkgbase version $(<version)"
}

build() {
  cd $_srcname

  if [[ ${CRACKBOOK_SKIP_BUILD:-0} == 1 ]]; then
    "$startdir/scripts/build-fingerprint.sh" verify "$PWD"
    echo "Skipping compilation; packaging the existing build tree."
    return 0
  fi

  if [[ -f .config && -s vmlinux ]]; then
    if [[ -s "$startdir/build/in-progress-build.sha256" ]]; then
      "$startdir/scripts/build-fingerprint.sh" verify-resume "$PWD"
    else
      "$startdir/scripts/build-fingerprint.sh" verify "$PWD"
    fi
  fi

  make all
  make -C tools/bpf/bpftool vmlinux.h feature-clang-bpf-co-re=1
}

_package() {
  pkgdesc="The $pkgdesc kernel and modules"
  license=(
    'Apache-2.0 OR MIT'

    'BSD-2-Clause OR GPL-2.0-or-later'

    BSD-3-Clause
    'BSD-3-Clause OR GPL-2.0-only'
    'BSD-3-Clause OR GPL-2.0-or-later'
    BSD-3-Clause-Clear

    GPL-1.0-or-later
    'GPL-1.0-or-later OR BSD-3-Clause'

    GPL-2.0-only
    'GPL-2.0-only OR Apache-2.0'
    'GPL-2.0-only OR BSD-2-Clause'
    'GPL-2.0-only OR BSD-3-Clause'
    'GPL-2.0-only OR CDDL-1.0'
    'GPL-2.0-only OR Linux-OpenIB'
    'GPL-2.0-only OR MIT'
    'GPL-2.0-only OR MPL-1.1'
    'GPL-2.0-only OR X11'
    'GPL-2.0-only WITH Linux-syscall-note'

    GPL-2.0-or-later
    'GPL-2.0-or-later OR BSD-2-Clause'
    'GPL-2.0-or-later OR BSD-3-Clause'
    'GPL-2.0-or-later OR MIT'
    'GPL-2.0-or-later OR X11'
    'GPL-2.0-or-later WITH GCC-exception-2.0'

    ISC

    LGPL-2.0-or-later
    'LGPL-2.1-only'
    'LGPL-2.1-only OR BSD-2-Clause'

    LGPL-2.1-or-later

    MIT
    MPL-1.1
    X11
    Zlib
  )
  depends=(
    coreutils
    initramfs
    kmod
  )
  optdepends=(
    "$pkgbase-headers: headers and scripts for building modules"
    'linux-firmware: firmware images needed for some devices'
    'scx-scheds: to use sched-ext schedulers'
    'wireless-regdb: to set the correct wireless channels of your country'
  )
  provides=(
    KSMBD-MODULE
    NTSYNC-MODULE
    VIRTUALBOX-GUEST-MODULES
    WIREGUARD-MODULE
  )
  cd $_srcname
  local modulesdir="$pkgdir/usr/lib/modules/$(<version)"

  echo "Installing boot image..."
  # systemd expects to find the kernel here to allow hibernation
  # https://github.com/systemd/systemd/commit/edda44605f06a41fb86b7ab8128dcf99161d2344
  install -Dm644 "$(make -s image_name)" "$modulesdir/vmlinuz"

  # Used by mkinitcpio to name the kernel
  echo "$pkgbase" | install -Dm644 /dev/stdin "$modulesdir/pkgbase"

  echo "Installing modules..."
  ZSTD_CLEVEL=19 make INSTALL_MOD_PATH="$pkgdir/usr" INSTALL_MOD_STRIP=1 \
    DEPMOD=/doesnt/exist modules_install  # Suppress depmod

  # remove build link
  rm "$modulesdir"/build

  # licenses
  install -vDm 644 LICENSES/deprecated/{GPL-1.0,ISC,Linux-OpenIB,X11,Zlib} -t "$pkgdir/usr/share/licenses/$pkgname/"
  install -vDm 644 LICENSES/preferred/{BSD,MIT}* -t "$pkgdir/usr/share/licenses/$pkgname/"
  install -vDm 644 LICENSES/exceptions/* -t "$pkgdir/usr/share/licenses/$pkgname/"
}

_package-headers() {
  pkgdesc="Headers and scripts for building modules for the $pkgdesc kernel"
  license=(
    BSD-3-Clause
    'BSD-3-Clause OR GPL-2.0-only'

    GPL-1.0-or-later
    'GPL-1.0-or-later WITH Linux-syscall-note'

    GPL-2.0-only
    'GPL-2.0-only OR Apache-2.0'
    'GPL-2.0-only OR BSD-2-Clause'
    'GPL-2.0-only OR BSD-3-Clause'
    'GPL-2.0-only OR CDDL-1.0'
    'GPL-2.0-only OR Linux-OpenIB'
    'GPL-2.0-only OR Linux-OpenIB OR BSD-2-Clause'
    'GPL-2.0-only OR MIT'
    'GPL-2.0-only OR MPL-1.1'
    'GPL-2.0-only OR X11'
    'GPL-2.0-only WITH Linux-syscall-note'
    '(GPL-2.0-only WITH Linux-syscall-note) AND MIT'
    '(GPL-2.0-only WITH Linux-syscall-note) OR BSD-2-Clause'
    '(GPL-2.0-only WITH Linux-syscall-note) OR BSD-3-Clause'
    '(GPL-2.0-only WITH Linux-syscall-note) OR CDDL-1.0'
    '(GPL-2.0-only WITH Linux-syscall-note) OR Linux-OpenIB'
    '(GPL-2.0-only WITH Linux-syscall-note) OR MIT'

    GPL-2.0-or-later
    'GPL-2.0-or-later OR BSD-2-Clause'
    'GPL-2.0-or-later OR BSD-3-Clause'
    'GPL-2.0-or-later OR MIT'
    'GPL-2.0-or-later WITH Linux-syscall-note'
    '(GPL-2.0-or-later WITH Linux-syscall-note) OR BSD-3-Clause'
    '(GPL-2.0-or-later WITH Linux-syscall-note) OR MIT'
    'LGPL-2.0-or-later OR BSD-2-Clause'
    'LGPL-2.0-or-later WITH Linux-syscall-note'

    ISC

    'LGPL-2.0-or-later WITH Linux-syscall-note'
    'LGPL-2.0-or-later OR BSD-2-Clause'

    LGPL-2.1-only
    'LGPL-2.1-only OR BSD-2-Clause'
    'LGPL-2.1-only OR MIT'
    'LGPL-2.1-only WITH Linux-syscall-note'

    LGPL-2.1-or-later
    'LGPL-2.1-or-later OR BSD-2-Clause'
    'LGPL-2.1-or-later WITH Linux-syscall-note'

    MIT
    Zlib
  )
  depends=(
    binutils
    glibc
    libelf
    libgcc
    openssl
    pahole
    xxhash
    zlib
    zstd
  )
  provides=(LINUX-HEADERS)

  cd $_srcname
  local builddir="$pkgdir/usr/lib/modules/$(<version)/build"

  local karch
  case $CARCH in
    x86_64) karch=x86 ;;
    *) echo "Unknown CARCH $CARCH"; exit 1 ;;
  esac

  echo "Installing build files..."
  install -Dt "$builddir" -m644 .config Makefile Module.symvers System.map \
    localversion.* version vmlinux tools/bpf/bpftool/vmlinux.h
  install -Dt "$builddir/kernel" -m644 kernel/Makefile
  install -Dt "$builddir/arch/$karch" -m644 arch/$karch/Makefile
  cp -t "$builddir" --preserve=mode,timestamps -R scripts
  ln -srt "$builddir" "$builddir/scripts/gdb/vmlinux-gdb.py"

  if [[ $(scripts/config -s CONFIG_HAVE_STACK_VALIDATION) = y ]]; then
    install -Dt "$builddir/tools/objtool" tools/objtool/objtool
  fi

  if [[ $(scripts/config -s CONFIG_DEBUG_INFO_BTF_MODULES) = y ]]; then
    install -Dt "$builddir/tools/bpf/resolve_btfids" tools/bpf/resolve_btfids/resolve_btfids
  fi

  echo "Installing headers..."
  cp -t "$builddir" --preserve=mode,timestamps -R include
  cp -t "$builddir/arch/$karch" --preserve=mode,timestamps -R arch/$karch/include
  install -Dt "$builddir/arch/$karch/kernel" -m644 arch/$karch/kernel/asm-offsets.s

  install -Dt "$builddir/drivers/md" -m644 drivers/md/*.h
  install -Dt "$builddir/net/mac80211" -m644 net/mac80211/*.h

  # https://bugs.archlinux.org/task/13146
  install -Dt "$builddir/drivers/media/i2c" -m644 drivers/media/i2c/msp3400-driver.h

  # https://bugs.archlinux.org/task/20402
  install -Dt "$builddir/drivers/media/usb/dvb-usb" -m644 drivers/media/usb/dvb-usb/*.h
  install -Dt "$builddir/drivers/media/dvb-frontends" -m644 drivers/media/dvb-frontends/*.h
  install -Dt "$builddir/drivers/media/tuners" -m644 drivers/media/tuners/*.h

  # https://bugs.archlinux.org/task/71392
  install -Dt "$builddir/drivers/iio/common/hid-sensors" -m644 drivers/iio/common/hid-sensors/*.h

  echo "Installing KConfig files..."
  find . -name 'Kconfig*' -exec install -Dm644 {} "$builddir/{}" \;

  if [[ $(scripts/config -s CONFIG_RUST) = y ]]; then
    echo "Installing Rust files..."
    install -Dt "$builddir/rust" -m644 rust/*.rmeta
    install -Dt "$builddir/rust" rust/*.so
  fi

  echo "Installing unstripped VDSO..."
  make INSTALL_MOD_PATH="$pkgdir/usr" vdso_install \
    link=  # Suppress build-id symlinks

  echo "Removing unneeded architectures..."
  local arch
  for arch in "$builddir"/arch/*/; do
    [[ $arch = */$karch/ ]] && continue
    echo "Removing $(basename "$arch")"
    rm -r "$arch"
  done

  echo "Removing documentation..."
  rm -r "$builddir/Documentation"

  echo "Removing broken symlinks..."
  find -L "$builddir" -type l -printf 'Removing %P\n' -delete

  echo "Removing loose objects..."
  find "$builddir" -type f -name '*.o' -printf 'Removing %P\n' -delete

  echo "Stripping build tools..."
  local file
  while read -rd '' file; do
    case "$(file -Sib "$file")" in
      application/x-sharedlib\;*)      # Libraries (.so)
        strip -v $STRIP_SHARED "$file" ;;
      application/x-archive\;*)        # Libraries (.a)
        strip -v $STRIP_STATIC "$file" ;;
      application/x-executable\;*)     # Binaries
        strip -v $STRIP_BINARIES "$file" ;;
      application/x-pie-executable\;*) # Relocatable binaries
        strip -v $STRIP_SHARED "$file" ;;
    esac
  done < <(find "$builddir" -type f -perm -u+x ! -name vmlinux -print0)

  echo "Stripping vmlinux..."
  strip -v $STRIP_STATIC "$builddir/vmlinux"

  echo "Adding symlink..."
  mkdir -p "$pkgdir/usr/src"
  ln -sr "$builddir" "$pkgdir/usr/src/$pkgbase"

  # licenses
  install -vDm 644 LICENSES/deprecated/{ISC,Linux-OpenIB,X11,Zlib} -t "$pkgdir/usr/share/licenses/$pkgname/"
  install -vDm 644 LICENSES/preferred/{BSD*,MIT} -t "$pkgdir/usr/share/licenses/$pkgname/"
  install -vDm 644 LICENSES/exceptions/* -t "$pkgdir/usr/share/licenses/$pkgname/"
}

_package-docs() {
  pkgdesc="Documentation for the $pkgdesc kernel"
  license=(
    BSD-3-Clause

    GFDL-1.1-no-invariants-or-later

    GPL-2.0-only
    'GPL-2.0-only OR BSD-2-Clause'
    'GPL-2.0-only OR BSD-3-Clause'
    'GPL-2.0-only OR GFDL-1.1-no-invariants-or-later'
    'GPL-2.0-only OR GFDL-1.2-no-invariants-only'
    'GPL-2.0-only OR MIT'

    GPL-2.0-or-later
    'GPL-2.0-or-later OR BSD-2-Clause'
    'GPL-2.0-or-later OR CC-BY-4.0'
    'GPL-2.0-or-later OR MIT'
    'GPL-2.0-or-later OR X11'

    'LGPL-2.1-only OR BSD-2-Clause'

    MIT
  )

  cd $_srcname
  local builddir="$pkgdir/usr/lib/modules/$(<version)/build"

  echo "Installing documentation..."
  local src dst
  while read -rd '' src; do
    dst="${src#Documentation/}"
    dst="$builddir/Documentation/${dst#output/}"
    install -Dm644 "$src" "$dst"
  done < <(
    find Documentation \( -name '.*' -o -name __pycache__ \) -prune \
      -o \! -type d -print0
  )

  echo "Adding symlink..."
  mkdir -p "$pkgdir/usr/share/doc"
  ln -sr "$builddir/Documentation" "$pkgdir/usr/share/doc/$pkgbase"

  # licenses
  install -vDm 644 LICENSES/deprecated/X11 -t "$pkgdir/usr/share/licenses/$pkgname/"
  install -vDm 644 LICENSES/preferred/{BSD*,MIT} -t "$pkgdir/usr/share/licenses/$pkgname/"
}

pkgname=(
  "$pkgbase"
  "$pkgbase-headers"
)
for _p in "${pkgname[@]}"; do
  eval "package_$_p() {
    $(declare -f "_package${_p#$pkgbase}")
    _package${_p#$pkgbase}
  }"
done

# vim:set ts=8 sts=2 sw=2 et:
