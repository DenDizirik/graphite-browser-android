#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Positive/negative checks for the local SLSA-shaped provenance helper."""

from __future__ import annotations

import hashlib
import json
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts" / "provenance.py"
failures = 0


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def expect(name: str, condition: bool) -> None:
    global failures
    if condition:
        print(f"ok: {name}")
    else:
        print(f"FAIL: {name}", file=sys.stderr)
        failures += 1


def run(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, str(SCRIPT), *args], capture_output=True, text=True)


with tempfile.TemporaryDirectory(prefix="graphite-provenance-") as directory:
    root = pathlib.Path(directory)
    version = "159.0.8154.112.15"
    tag = f"v{version}"
    apk = root / f"Graphite-{version}-arm64-v8a.apk"
    source = root / f"graphite-{version}-source.tar.xz"
    notes = root / "RELEASE-NOTES.md"
    manifest_path = root / "release-manifest.json"
    apk.write_bytes(b"apk")
    source.write_bytes(b"source")
    notes.write_text("notes\n", encoding="utf-8")
    provenance = {
        "graphite_patch_series_sha256": "1" * 64,
        "vanadium_patch_series_sha256": "2" * 64,
        "toolchain_identity_sha256": "3" * 64,
        "config_source_lock_sha256": "4" * 64,
    }
    manifest = {
        "version_name": version,
        "repository_commit": "f" * 40,
        "source_key": "a" * 64,
        "provenance": provenance,
        "source": {"sha256": sha(source.read_bytes()), "size": source.stat().st_size},
        "vanadium_config": {"version_code": 231, "resource_revision": "2026-12-19.1"},
    }
    manifest_path.write_text(json.dumps(manifest), encoding="utf-8")

    result = run("generate", "--release-dir", str(root), "--tag", tag, "--output", str(root / "provenance.intoto.json"))
    expect("generate succeeds", result.returncode == 0)
    result = run("verify", "--statement", str(root / "provenance.intoto.json"), "--release-dir", str(root), "--tag", tag)
    expect("valid provenance verifies", result.returncode == 0)

    original = notes.read_bytes()
    notes.write_bytes(original + b"tamper\n")
    result = run("verify", "--statement", str(root / "provenance.intoto.json"), "--release-dir", str(root), "--tag", tag)
    expect("tampered subject rejected", result.returncode != 0)
    notes.write_bytes(original)

    statement_path = root / "provenance.intoto.json"
    statement = json.loads(statement_path.read_text(encoding="utf-8"))
    statement["predicate"]["buildDefinition"]["externalParameters"]["configResourceRevision"] = "bad"
    statement_path.write_text(json.dumps(statement), encoding="utf-8")
    result = run("verify", "--statement", str(statement_path), "--release-dir", str(root), "--tag", tag)
    expect("tampered predicate rejected", result.returncode != 0)

if failures:
    raise SystemExit(f"{failures} provenance check(s) failed")
print("provenance checks passed")
