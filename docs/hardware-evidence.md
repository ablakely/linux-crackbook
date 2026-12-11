# Hardware evidence supplied for Phase 1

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
