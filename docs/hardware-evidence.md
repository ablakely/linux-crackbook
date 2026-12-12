# Hardware evidence supplied by the owner

Target: MacBookPro11,5, Mid-2015 Retina 15-inch, Intel Core i7-4870HQ (Haswell Crystal Well), Intel Iris Pro 5200 PCI `8086:0d26` at `0000:00:02.0`, AMD Radeon R9 M370X PCI `1002:6821` at `0000:01:00.0`, indexed Apple GMUX firmware `4.0.20`, internal Retina panel `2880x1800`. The installed reference kernel is Arch `6.18.67-1-lts`. Development and compilation occur on THICCpad, a separate Arch ThinkPad W520.

Owner-reported qualified behavior: both GPUs provide accelerated rendering; Radeon OpenGL, Vulkan, Xorg, Picom, and Intel PRIME rendering work. Current boot parameters:

```text
radeon.si_support=0 amdgpu.si_support=1 acpi_backlight=native amdgpu.dc=1
```

An independent experimental initramfs with `MODULES=(apple_gmux i915 amdgpu)` loads GMUX before i915, then amdgpu.

Intel eDP initialization fails despite VBT reporting `DP:1 eDP:1`, connector creation on DDI A/PHY A, and AUX channel A selection:

```text
Port A VBT info: DP:1 eDP:1
Adding eDP connector on DDI A/PHY A
Using AUX CH A
AUX A/DDI A/PHY A: timeout (status 0x7143010e)
Too many retries, giving up. First error: -110
failed to retrieve link info, disabling eDP
```

Indexed GMUX register readings:

```text
0x10: 03 03 00 00
0x28: 02 03 00 00
0x40: 01 03 00 00
0x50: 03 03 00 00
```

PCI boot VGA flags:

```text
Intel: 0
AMD:   1
```

VGA switcheroo:

```text
IGD: :Pwr:0000:00:02.0
DIS:+:Pwr:0000:01:00.0
DIS-Audio: :DynOff:0000:01:00.1
```

Intel has no registered eDP connector and all three display pipes are inactive. AMDGPU reports a working internal-panel link:

```text
Current: 4 0xa 16
Verified: 4 0xa 16
Reported: 4 0xa 16
```

This establishes four lanes at HBR 2.7 Gbit/s per lane. AMDGPU reports Runtime PM unavailable. Runtime PM is explicitly outside Phase 1 implementation scope.

These are owner-supplied observations, not independently reproduced by this development session. Changing GMUX routing alone may not restore AUX communication. Panel power sequencing, firmware initialization, and eDP pre-calibration are possible prerequisites. No hardware functionality is claimed as qualified by source review or compilation.

## Phase 2 physical qualification evidence supplied by the owner

Physical machine identity:

```text
DMI vendor: Apple Inc.
Product: MacBookPro11,5
Board: Mac-06F11F11946D27C5
BIOS: 489.0.0.0.0
Intel: 0000:00:02.0, 8086:0d26, subsystem 106b:0148, VGA class 030000
Radeon: 0000:01:00.0, 1002:6821, subsystem 106b:0149, VGA class 030000
```

Radeon control boot: PASS, owner-reported. Kernel `6.18.67-1-crackbook` booted; Radeon R9 M370X acceleration, OpenGL 4.6 with Mesa 26.3.1, both Xorg GPU providers, and native Retina eDP at 2880x1800 were observed. GMUX firmware was indexed 4.0.20, `force_igd=N`, and no GPU resets or ring timeouts appeared in supplied logs.

Intel experimental boot: route attempt BLOCKED by the identity guard. `force_igd=Y`; GMUX loaded before i915 and the MacBookPro11,5 DDI A four-lane quirk was applied. The guard reported “machine or GPU PCI identities do not match MacBookPro11,5”, Radeon remained operational, and routing was not attempted. Thus the reported AUX `-110` remains untested under Intel routing. Source review found the Radeon check used `PCI_VENDOR_ID_AMD` (`0x1022`) while the device reports `0x1002`; the pinned Linux headers define this Radeon vendor as `PCI_VENDOR_ID_ATI`.

These physical results and identity details were supplied by the owner; the correction is based on that evidence and the pinned source constants. The corrected kernel must still be physically tested. No Intel eDP success is claimed.

## Corrected Intel and hybrid graphics physical qualification

Owner-reported physical qualification of `6.18.67-2-crackbook` passed. This supersedes the earlier statement that corrected Intel routing remained outstanding.

- GMUX selected display `0x02` and DDC `0x01`; Intel became default VGA.
- Intel AUX, DPCD, and EDID reads succeeded. Four-lane HBR 2.7 Gbps link training completed.
- Internal Retina eDP ran at 2880x1800, 59.99 Hz; Intel pipe A and eDP transcoder were active and visible output was confirmed.
- Xorg/i3 desktop worked. Both GPUs had OpenGL 4.6 acceleration on Mesa 26.3.1. Intel was the default renderer; Radeon PRIME worked with `DRI_PRIME=pci-0000_01_00_0`.
- `glmark2` passed at 800x600 windowed: Intel 1055, Radeon PRIME 1471.
- Radeon control boot remained successful. No supplied logs showed GPU resets or ring timeouts.

### Framebuffer console handoff

The initial black screen was traced to firmware `simpledrm` owning fb0/fbcon. i915 registered fb1; later AMDGPU removal of the firmware framebuffer left fbcon on the dummy console instead of rebinding to i915. Manual framebuffer binding and direct KMS restored the desktop. A later boot using `initcall_blacklist=sysfb_init` produced Intel `i915drmfb` as fb0, dummy console bind 0 and framebuffer console bind 1 without manual intervention. This is an owner-qualified workaround; it is not a kernel source fix, and the GRUB generator only prints an additive entry carrying it.

### Runtime PM observation (no power-off test)

Owner-supplied sysfs/driver observations while Radeon was operational:

```text
0000:00:02.0 Intel: power/control=auto, runtime_status=active
0000:01:00.0 Radeon: power/control=on, runtime_status=active, runtime_suspended_time=0
0000:01:00.1 Radeon audio: power/control=auto, runtime_status=suspended
amdgpu.runpm=-1
AMDGPU: "Runtime PM not available"
ATIF detected, version 1; no ATPX detection observed
VGA switcheroo enabled, IGD active, both graphics devices powered
Apple indexed GMUX firmware 4.0.20
```

No Radeon runtime suspend or power-off was attempted. The evidence shows AMDGPU's automatic mode did not enable runtime PM; it does not by itself establish whether `_PR3` or the ASIC's BACO capability was absent. See `runtime-pm-analysis.md` for source-derived gates and the data needed to distinguish them.
