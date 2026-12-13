# Apple SMC battery charge limit investigation

## Source findings

Pinned Linux 6.18.67 `drivers/hwmon/applesmc.c` exposes indexed SMC key metadata and read data through hwmon sysfs, but it has no BCLM/BFCL charge threshold interface. Current upstream proposal v3 would expose the real BCLM charge cutoff as the standard `charge_control_end_threshold`; BFCL is only an optional MagSafe LED threshold. Its SMC writes are read back because the SMC may silently ignore unsupported values. The proposed series includes ACPI Control Method and Smart Battery hook changes, so it is broader than a local one-file applesmc change.

The v3 report says the behavior was tested on MacBookAir6,2 and MacBookPro13,1. No evidence establishes that the MacBookPro11,5 SMC has BCLM, BFCL, or the same accepted range. The current mainline `applesmc.c` and the pinned 6.18.67 source lack this support. See immutable message IDs and source references in `upstream-references.md`.

Do not write BCLM, BFCL, or any other undocumented SMC key. Do not apply a charge threshold patch to CrackBook until upstream status, key capability, semantics, minimum value, persistence, and error behavior are established for this model.

## Owner-run SMC key discovery

Use [`scripts/inspect-applesmc-charge-keys.sh`](../scripts/inspect-applesmc-charge-keys.sh) to read indexed key names, types, lengths, and data only for BCLM/BFCL. Writing `key_at_index` changes the driver's temporary sysfs index selector; it does not issue an SMC key write. The subsequent `key_at_index_data` operation reads the selected key. The selector is shared, so run this with no other process concurrently using the `key_at_index_*` attributes. The procedure does not change charging behavior.

```bash
#!/usr/bin/env bash
set -euo pipefail

dev=
for path in /sys/devices/platform/applesmc.*; do
    if [[ -r "$path/key_count" && -w "$path/key_at_index" ]]; then
        dev=$path
        break
    fi
done
[[ -n "$dev" ]] || { echo 'applesmc indexed interface not found' >&2; exit 1; }

printf 'device=%s\nkey_count=%s\n' "$dev" "$(<"$dev/key_count")"
count=$(<"$dev/key_count")
for ((idx = 0; idx < count; idx++)); do
    printf '%s\n' "$idx" > "$dev/key_at_index"
    key=$(<"$dev/key_at_index_name")
    [[ $key == BCLM || $key == BFCL ]] || continue
    type=$(<"$dev/key_at_index_type")
    length=$(<"$dev/key_at_index_data_length")
    printf 'index=%s key=%s type=%s length=%s data=' "$idx" "$key" "$type" "$length"
    od -An -v -N "$length" -tx1 "$dev/key_at_index_data" | tr -d ' \n'
    printf '\n'
done
```

Also capture model identity, kernel release, battery name/status/capacity, applesmc initialization messages, and the ACPI battery driver (`acpi_battery` versus `acpi_sbs`). A missing key is useful evidence; do not infer support from another MacBook model or from a cosmetic BFCL key alone. No CrackBook key dump has been supplied, so hardware availability is currently unknown.

## Development direction

Track the upstream v3 proposal and re-check the exact Linux source before considering a backport. Prefer accepted upstream power-supply APIs over a new private sysfs file. Keep any future MacControl policy in the separate userspace repositories; kernel code should expose only a standard capability when the SMC key is present and validated. Charge-limit writes require separate owner authorization and physical qualification and are not part of this investigation.
