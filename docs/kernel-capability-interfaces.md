# Kernel capability and status interfaces

This note defines the current Linux CrackBook integration surface for future MacControl components. It does not create a custom kernel ABI. Keep `macfand`, `maccontrold`, `macctl`, `mac-applet`, and `mac-overview` in their separate repositories.

## Available observations

- PCI identity and topology come from standard PCI sysfs and `lspci`. Do not query GPU PCI configuration while the Radeon is suspended or its power state is unknown.
- `/sys/bus/pci/devices/0000:01:00.0/power/runtime_status` is the PM core's runtime status. It is not a rail-voltage measurement, does not override GMUX UNKNOWN/recovery state, and should be reported as a kernel PM state rather than physical power proof. Do not write `power/control` as part of monitoring.
- `/sys/kernel/debug/vgaswitcheroo/switch` is a debugfs snapshot of switcheroo's cached route, active-client, and power-control fields. In Linux 6.18.67 its read path only formats cached client fields under the switcheroo mutex; it does not read GMUX or Radeon registers. Debugfs is diagnostic, not a stable userspace ABI, and the cached `Pwr` field does not prove rail state.
- DRM connector status can invoke driver detection and AUX/DDC work. Do not enumerate or poll connectors as a supposedly passive runtime-PM monitor while Radeon is suspended or state is unknown. Use it only while the relevant display device is known ready.
- Kernel log diagnostics identify eligibility refusal and GMUX transition failures, but log text is not a stable machine-readable interface.

## Missing capability reporting

There is currently no stable interface exposing a structured GMUX runtime-PM eligibility result, external connector dependency, GMUX transition state, or recovery-required condition. Do not infer these from module parameters, debugfs `Pwr`, or register `0x50`. The `amdgpu.gmux_runpm` parameter is an opt-in request, not a promise that eligibility passed. The `amdgpu.gmux_external_unplugged` parameter is an operator assertion for the fixed Radeon external route, not hotplug protection.

Before runtime PM is considered for physical qualification, the driver must have a source-reviewed interface or existing standard mechanism that lets a monitor distinguish eligible, disabled, transitioning, confirmed software-on/off, unknown, and recovery-required states without touching sleeping Radeon hardware. Prefer an upstreamable, documented ABI and a cached reason code over userspace probing. Never expose a cached state as proof of the physical rail state.

Until then, MacControl should treat runtime PM as unsupported/unknown, rely on existing kernel services for ordinary graphics, and avoid polling DRM connector state or GPU PCI configuration for monitoring. The always-powered Radeon mode remains the supported choice for external display use.
