# Validation checks

`../scripts/validate-source.sh /path/to/linux-6.18.67` checks patch applicability. Additional static checks must verify default-disabled behavior, exact DMI/model and PCI guards, module parameter metadata, and no duplicate upstream quirk. Build/package checks belong on THICCpad and must retain logs. No physical hardware tests are part of Phase 1.
