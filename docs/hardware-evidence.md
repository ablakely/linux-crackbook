# Hardware evidence supplied for Phase 1

Target: MacBookPro11,5 (Mid-2015 15-inch), i7-4870HQ, Intel 8086:0d26 at 0000:00:02.0, AMD 1002:6821 at 0000:01:00.0, indexed Apple GMUX firmware 4.0.20, 2880x1800 panel. Installed reference kernel: Arch `6.18.67-1-lts`.

Both GPUs have accelerated rendering qualification reported by the owner. AMDGPU is boot VGA; Intel has no registered eDP connector. Intel DDI A AUX times out (-110), while AMD reports 4 lanes at HBR 2.7 Gbit/s. GMUX register values and switcheroo state are recorded in the project request. These are supplied observations, not independently reproduced here. GMUX selection alone may not fix AUX: panel power sequencing, firmware setup, and display-engine initialization may also be prerequisites.
