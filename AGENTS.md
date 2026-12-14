# Repository guidance and continuous execution policy

Continue Linux CrackBook runtime PM implementation autonomously through source review, implementation, regression qualification, compilation/package work, recovery documentation, and incremental checkpoint publication. Treat checkpoints as progress records and continue automatically. Keep ROADMAP.md current and select the next unfinished task after each completed one. Fix and rerun failed checks where practical; continue independent work if a task is externally blocked. A checkpoint does not authorize crossing the safety boundary below.

Current host constraint: use no more than eight build jobs on THICCpad until the owner changes this limit. Before full builds, retain at least 20 GiB free space and monitor thermals; reduce or stop at sustained 90°C.

Keep kernel source and build outputs out of committed project history. Pin immutable source revisions and cryptographic hashes; preserve attribution and license terms. Keep semantic changes in separate reviewable patches. Distinguish source review, patch application, build, package, and physical hardware qualification.

THICCpad uses a slow mechanical drive. Do not interrupt a valid long-running source, compile, or packaging operation solely because storage I/O is slow. Avoid redundant full source copies/extractions and concurrent disk-heavy jobs; inspect free space before builds and preserve verified artifacts. Monitor CPU temperature during sustained compilation; reduce concurrency or stop if it approaches the owner's 90°C limit.

The owner is currently using THICCpad; cap compilation at eight jobs until the owner changes this limit.

Safety boundary: never install or activate the experimental kernel, deploy to CrackBook, write bootloader/EFI/firmware/partition configuration, disable thermal protection, force AMDGPU runtime PM, or power down the Radeon. Stop before installation, reboot, and physical hardware power-transition experiments; these require separate owner authorization. Keep experimental runtime PM opt-in and default-disabled, fail closed on unknown topology/state, and never treat GMUX acknowledgement as proof PCI/MMIO access is safe. Keep kernel source and build outputs out of committed project history. Pin external sources immutably and preserve attribution/licensing. Distinguish source review, patch application, build, package, and physical qualification.
