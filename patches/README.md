# Patch provenance and licensing

Project patches are intended for the Linux kernel tree and are distributed under the kernel's GPL-2.0-only terms. They do not replace upstream file copyright or SPDX headers.

1. `0001-i915-macbookpro11-5-ddi-a-four-lanes.patch` is a narrow backport based on Theo Andersen Carton's v3 proposal at https://lists.openwall.net/linux-kernel/2026/09/17/2543. The proposal's `Signed-off-by` attribution and Jani Nikula review are documented at https://lists.openwall.net/linux-kernel/2026/10/30/847. The local patch hash is pinned in `docs/source-manifest.sha256`.
2. `0002-apple-gmux-indexed-igd-routing.patch` adapts the early-select idea from Orlando Chamberlain's T2 Linux patch, based on work by Kerem Karabay. It uses indexed GMUX callbacks and exact MacBookPro11,5 guards, saves/restores routing and VGA default on probe failure/removal, and exports the VGA default setter required by modular apple-gmux. The source patch is immutable at T2 commit `210dd28b751eb389c55e25689aa042d3b6d992f9`; its content hash is in `docs/upstream-references.md`.
3. `0003-apple-gmux-routing-diagnostics.patch` adds before/after route diagnostics for the opt-in selection.

Arch's three downstream patches are retrieved unchanged from packaging commit `94fc7f3e6f8cd776601103fbf2e679bb5882c30f` and retain their original text and hashes.
