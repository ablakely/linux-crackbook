# Qualification gates

Keep results distinct: source review; patch applicability; compilation; package inspection; physical hardware qualification. Record command, source revision, configuration, timestamp, and full logs for each.

On THICCpad: verify source and Arch packaging checksums; apply each patch with `git apply --check`; inspect upstream source for duplicate DDI-A four-lane fix; build kernel and headers; inspect package file lists for collisions with `linux-lts`; confirm `modinfo apple_gmux` exposes `force_igd` and defaults disabled; create a separately named initramfs with GMUX before i915 and amdgpu. Do not install or boot without a separately approved deployment stage.

For later hardware qualification, collect PCI devices by address (not enumeration order), kernel command line, `dmesg`, `lspci -nnk`, switcheroo state, connector/link state, and remote recovery proof before risky experiments. Hardware qualification must be explicitly recorded and cannot be inferred from a successful build.
