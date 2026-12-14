# FaceTime HD camera workstream

## Current evidence

The owner-supplied CrackBook PCI topology log labels `0000:05:00.0` as a Broadcom FaceTime HD camera behind `0000:00:1c.3`. It does not contain numeric vendor/device/subsystem IDs. No driver binding, V4L2 node, capture stream, suspend behavior, or camera power behavior has been qualified on MacBookPro11,5. The next useful hardware input is read-only output of:

```sh
sudo lspci -nnvv -s 0000:05:00.0
readlink -f /sys/bus/pci/devices/0000:05:00.0/driver || true
find /dev -maxdepth 1 -name 'video*' -print
```

This identifies PCI function and current binding only; it does not load a module or start the camera.

## Driver and firmware status

The existing `patjak/facetimehd` driver is GPL-2.0 and explicitly experimental. The separate `patjak/facetimehd-firmware` project provides an extractor; licensing of the extractor does not grant redistribution rights for Apple firmware or calibration data. Do not add extracted Apple files to this repository or its packages.

The 2026-11-06 in-tree submission and associated OpenFTHD firmware proposal are not accepted upstream. The maintainer questioned whether the proposed firmware implements the original ISP pipeline; the submitter later characterized it as an exploratory proof of concept and agreed it was incomplete. A GPL declaration alone does not establish code provenance, functional equivalence, device compatibility, or permission to redistribute. The modernizing PR #368 remains open and is not a substitute for maintainer review or MacBookPro11,5 testing. See the immutable/source links and dated status in `upstream-references.md`.

The current kernel project will not import either pending driver code or firmware. Reconsider integration after upstream review resolves firmware provenance/completeness and a maintained driver path is accepted. Prefer packaging a separately maintained driver if that becomes the upstream recommendation; avoid kernel-specific code until an in-tree interface is accepted.

## Qualification gates if upstream status changes

1. Record exact PCI/subsystem IDs, DMI model/board, kernel, and firmware source/hash without changing hardware state.
2. Review accepted driver code, V4L2 API, firmware request names, license/provenance, and configuration dependencies against the selected kernel.
3. Build and package in isolation; test module load/unload and malformed/missing firmware handling without claiming camera operation.
4. With separate owner authorization on CrackBook, test camera enumeration, supported formats, sustained V4L2 capture, PipeWire use, close/reopen, suspend/resume, and removal. Record logs and verify the camera closes cleanly before system sleep.
5. Keep the camera optional; it must not become a dependency of the CrackBook graphics kernel or MacControl userspace.

No camera stream or hardware power behavior is currently qualified. This workstream is independent of GMUX runtime PM and must not be used to justify any GPU transition.
