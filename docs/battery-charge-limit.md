# Apple SMC battery charge limit investigation

## Source findings

Pinned Linux 6.18.67 `drivers/hwmon/applesmc.c` exposes indexed SMC key metadata and read data through hwmon sysfs, but it has no BCLM/BFCL charge threshold interface. The reviewed upstream proposal exposes the BCLM charge cutoff through the standard `charge_control_end_threshold`; BFCL is optional MagSafe LED behavior. The proposal includes ACPI Control Method and Smart Battery hooks, so it is broader than a local applesmc change.

The v3 proposal reports tests on MacBookAir6,2 and MacBookPro13,1; its ACPI battery hook prerequisites also received a rebase test on a Lenovo. The series is based on a bleeding-edge linux-pm tree and depends on a shared ACPI battery hook API used by both ACPI Control Method and SBS battery drivers. It is therefore not a small applesmc-only backport. No evidence establishes that MacBookPro11,5 has BCLM/BFCL or shares the tested accepted range. Do not write either key or another undocumented SMC key. See immutable references in `upstream-references.md`.

## Read-only owner inspection

The helper reads BCLM/BFCL indexed key names, types, lengths, and data only. Writing `key_at_index` changes the driver's temporary shared selector; it does not issue an SMC key write. The subsequent `key_at_index_data` read returns the selected key. The helper rejects key counts above 4096, lengths above the pinned driver's 32-byte maximum, and short reads, then rereads the key name to detect a selector change during collection. No other process should concurrently use the `key_at_index_*` attributes. Applesmc exposes no lock spanning these sysfs operations, so the final name check is only best-effort detection, not an atomic snapshot or race prevention.

On CrackBook, collect the model, kernel, battery, and driver context, then run the helper (copy it over if needed):

```sh
uname -a
cat /sys/class/dmi/id/{sys_vendor,product_name,board_name}
sudo ./inspect-applesmc-charge-keys.sh
sudo dmesg | grep -i applesmc | tail -40 || true
for p in /sys/class/power_supply/*; do
  [ -d "$p" ] || continue
  printf '\n[%s]\n' "$p"
  for f in type status capacity; do
    if [ -r "$p/$f" ]; then printf '%s=' "$f"; cat "$p/$f"; fi
  done
  readlink -f "$p/device/driver" 2>/dev/null || true
done
```

This procedure changes no charging behavior and writes no SMC key data. A missing key is useful evidence; do not infer support from another Mac model or a cosmetic BFCL key. The owner-supplied `~/crackbook-qualification/runtime-pm/` folder was reviewed and contains ACPI tables plus PCI evidence, but no applesmc key dump. Hardware availability remains unknown.

## Development direction

Track the upstream proposal and re-check the exact Linux source before considering a backport. Prefer standard power-supply semantics over private sysfs. Keep policy in the separate MacControl userspace repositories. Any future threshold writes require model-specific capability evidence, review of range/persistence/error semantics, and separate owner authorization and physical qualification.
