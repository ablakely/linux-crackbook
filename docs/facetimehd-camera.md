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

The 2026-11-06 in-tree submission and associated OpenFTHD firmware proposal are not accepted upstream. The maintainer said he planned to prepare an upstream driver submission himself, questioned whether the proposed firmware implements the original ISP pipeline, and stated that proprietary firmware redistribution had not been the historical blocker. The submitter then described OpenFTHD as an exploratory proof of concept, agreed it was incomplete, apologized for the submission process, and said he would leave future upstream submission to the maintainer. The driver proposal's claims and physical testing were on MacBookPro11,2, not CrackBook.

As rechecked through the GitHub PR API on 2026-12-14, modernization PR #368 remains open against `patjak/facetimehd` master at immutable head `9e4102b6fbec0bc4863143b151ccc9e7ab2d32c4`. It contains 23 commits and 78 changed files (19,919 additions, 342 deletions), with no submitted review objects; the API reports its last update as 2026-11-07. The matching five-message mailing-list thread ends with the submitter agreeing to leave future upstream submission to maintainer Patrik Jakobsson, who had said he planned to prepare it himself. The PR branch and thread report testing on MacBookPro11,2 only. These PR claims are not independent upstream review or MacBookPro11,5 evidence. Because this is a large change set with firmware, ISP, V4L2, DMA, power-management, and user-buffer behavior, do not treat mergeability or the contributor's tests as kernel qualification. A GPL declaration alone does not establish code provenance, firmware completeness, compatibility, or redistribution rights. See the dated source links in `upstream-references.md`.

The current kernel project will not import either pending driver code or firmware. Track the existing maintainer's planned upstream work and reconsider integration after maintained driver code receives substantive subsystem review and its firmware workflow is established. Prefer a separately maintained driver package if upstream recommends that approach; avoid kernel-specific code until an in-tree interface is accepted.

## Qualification gates if upstream status changes

1. Record exact PCI/subsystem IDs, DMI model/board, kernel, and firmware source/hash without changing hardware state.
2. Review accepted driver code, V4L2 API, firmware request names, license/provenance, and configuration dependencies against the selected kernel.
3. Build and package in isolation; test module load/unload and malformed/missing firmware handling without claiming camera operation.
4. With separate owner authorization on CrackBook, test camera enumeration, supported formats, sustained V4L2 capture, PipeWire use, close/reopen, suspend/resume, and removal. Record logs and verify the camera closes cleanly before system sleep.
5. Keep the camera optional; it must not become a dependency of the CrackBook graphics kernel or MacControl userspace.

No camera stream or hardware power behavior is currently qualified. This workstream is independent of GMUX runtime PM and must not be used to justify any GPU transition.
