# Repository guidance and continuous execution policy

Continue Linux CrackBook Phase 1 autonomously through research, implementation, source/patch validation, compilation, packaging, documentation, and incremental checkpoint publication. Treat checkpoints as progress records and continue automatically. Keep ROADMAP.md current and select the next unfinished task after each completed one. Fix and rerun failed checks where practical; continue independent work if a task is externally blocked.

Keep kernel source and build outputs out of committed project history. Pin immutable source revisions and cryptographic hashes; preserve attribution and license terms. Keep semantic changes in separate reviewable patches. Distinguish source review, patch application, build, package, and physical hardware qualification.

Safety boundary: never install or activate the experimental kernel, deploy to CrackBook, change bootloader/EFI/firmware/partitions, disable thermal protection, force AMDGPU runtime PM, or power down the Radeon. Stop before physical hardware experiments. Runtime PM remains out of Phase 1.
