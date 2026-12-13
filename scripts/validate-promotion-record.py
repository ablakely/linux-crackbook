#!/usr/bin/env python3
"""Validate local digests and release gates in a CrackBook promotion record."""

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path


SHA256 = re.compile(r"^[0-9a-f]{64}$")


class InvalidRecord(Exception):
    pass


def fail(message: str) -> None:
    raise InvalidRecord(message)


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def verify_artifact(root: Path, item: object, label: str) -> Path:
    if not isinstance(item, dict):
        fail(f"{label}: expected an object with path and sha256")
    rel = item.get("path")
    expected = item.get("sha256")
    if not isinstance(rel, str) or not rel or Path(rel).is_absolute():
        fail(f"{label}: path must be a nonempty relative path")
    if ".." in Path(rel).parts:
        fail(f"{label}: parent traversal is forbidden")
    if not isinstance(expected, str) or not SHA256.fullmatch(expected):
        fail(f"{label}: sha256 must be 64 lowercase hexadecimal characters")

    path = (root / rel).resolve(strict=True)
    try:
        path.relative_to(root)
    except ValueError:
        fail(f"{label}: resolved path escapes the validation root")
    if not path.is_file():
        fail(f"{label}: artifact is not a regular file")
    actual = sha256_file(path)
    if actual != expected:
        fail(f"{label}: SHA-256 mismatch for {rel}: expected {expected}, got {actual}")
    return path


def load_record(path: Path) -> dict:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        fail(f"cannot read promotion record: {error}")
    if not isinstance(value, dict):
        fail("promotion record must be a JSON object")
    return value


def validate(root: Path, record: dict) -> None:
    if record.get("schema") != 1:
        fail("unsupported promotion-record schema")
    channel = record.get("channel")
    if channel not in {"development", "candidate", "stable", "recovery"}:
        fail("channel must be development, candidate, stable, or recovery")
    release = record.get("kernel_release")
    if not isinstance(release, str) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+-[0-9]+-crackbook", release):
        fail("kernel_release must use the isolated numeric CrackBook release form")

    verify_artifact(root, record.get("source_manifest"), "source_manifest")
    verify_artifact(root, record.get("completed_build"), "completed_build")
    qualification = record.get("qualification")
    if not isinstance(qualification, dict):
        fail("qualification must be an object")
    verify_artifact(root, qualification.get("path_record"), "qualification.path_record")
    if qualification.get("software") not in {"pass", "pending", "fail"}:
        fail("qualification.software must be pass, pending, or fail")
    if qualification.get("physical") not in {"pass", "not_qualified", "fail"}:
        fail("qualification.physical must be pass, not_qualified, or fail")

    packages = record.get("packages")
    if not isinstance(packages, list) or not packages:
        fail("packages must be a nonempty list")
    names = set()
    for index, package in enumerate(packages):
        verify_artifact(root, package, f"packages[{index}]")
        name = package.get("name") if isinstance(package, dict) else None
        if not isinstance(name, str) or not name or name in names:
            fail(f"packages[{index}]: package name is missing or duplicated")
        package_path = package.get("path")
        if not isinstance(package_path, str) or not Path(package_path).name.startswith(name + "-"):
            fail(f"packages[{index}]: path name does not match package {name}")
        names.add(name)
    required = {"linux-crackbook", "linux-crackbook-headers"}
    if channel in {"candidate", "stable"} and not required.issubset(names):
        fail("candidate/stable records must include kernel and headers packages")
    if channel in {"candidate", "stable"} and qualification["software"] != "pass":
        fail("candidate/stable promotion requires software qualification to pass")

    if channel == "stable":
        if qualification["physical"] != "pass":
            fail("stable promotion requires explicit physical qualification to pass")
        recovery = record.get("recovery")
        verify_artifact(root, recovery, "recovery")
        recovery_release = recovery.get("kernel_release") if isinstance(recovery, dict) else None
        if not isinstance(recovery_release, str) or not re.fullmatch(
                r"[0-9]+\.[0-9]+\.[0-9]+-[0-9]+-crackbook", recovery_release):
            fail("stable recovery kernel_release has an invalid format")
        if recovery_release == release:
            fail("stable promotion requires a separately versioned recovery kernel artifact")
        if not recovery.get("independently_bootable") is True:
            fail("stable promotion requires recovery.independently_bootable=true")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("record", type=Path, help="promotion JSON record")
    parser.add_argument("--root", type=Path, default=Path.cwd(), help="artifact validation root (default: current directory)")
    args = parser.parse_args()
    try:
        root = args.root.resolve(strict=True)
        record = load_record(args.record)
        validate(root, record)
    except (InvalidRecord, OSError) as error:
        print(f"promotion record rejected: {error}", file=sys.stderr)
        return 1
    print(f"promotion record valid: {record['channel']} {record['kernel_release']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
