# Test coverage and limits

Run the shell regressions from the repository root:

```sh
bash -n PKGBUILD scripts/*.sh tests/*.sh
scripts/check-static.sh
tests/test-grub-entry-generator.sh
tests/test-pci-vendor-identities.sh
tests/test-switcheroo-gmux-domain.sh
IASL=/path/to/iasl tests/test-acpi-pr3-script.sh
```

The ACPI test reads owner-supplied tables from `~/crackbook-qualification/runtime-pm/` by default; raw tables are not stored in this repository. `scripts/validate-source.sh /path/to/linux-6.18.67` checks hashes and cumulatively applies every Arch and CrackBook patch to a disposable tree. `scripts/compare-compiled-source.sh BASELINE COMPILED_TREE` additionally verifies byte equality for every patched file.

The KUnit suite is `apple-gmux-power-transition`; use the pinned source tree and a UML build directory, for example:

```sh
cd build/runtimepm-work
python3 tools/testing/kunit/kunit.py run \
  --arch um --build_dir ../kunit-um \
  --kunitconfig ../../tests/kunitconfig --jobs 1 \
  --summary 'apple-gmux-power-transition.*'
```

The sandbox may deny UML's ptrace operation; the kernel tests themselves do not alter the host. Current KUnit coverage exercises shared transition, identity/topology, PCI restore-order, and access-policy helpers. It does not execute the complete GMUX driver, VGA switcheroo runtime PM callbacks, AMDGPU driver callbacks, actual indexed I/O/GPE, HDA, PRIME, external displays, system sleep, or hardware power transitions. See `runtime-pm-qualification.md` for outstanding integration and physical gates.

`test-switcheroo-gmux-domain.sh` is a source-level regression check for the production callback wiring: only the explicit GMUX domain resolves the optional apple-gmux readiness export; generic AMDGPU PX and nouveau use the original resume path. It does not execute the kernel callbacks or qualify hardware.
