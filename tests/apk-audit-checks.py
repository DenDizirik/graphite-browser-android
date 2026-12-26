#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Regression checks for the pure-Python APK ELF audit parser."""

from __future__ import annotations

import importlib.util
import pathlib
import struct
import sys
import tempfile
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "audit_apk_elf", ROOT / "scripts" / "audit-apk-elf.py"
)
AUDIT = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(AUDIT)


def make_elf(
    *,
    rwx_load: bool = False,
    executable_stack: bool = False,
    relro: bool = True,
    bind_now: bool = True,
    bti: bool = True,
    machine: int = AUDIT.EM_AARCH64,
) -> bytes:
    data = bytearray(0x400)
    phdrs = []

    def phdr(p_type, flags, offset, filesz):
        phdrs.append(
            struct.pack(
                "<IIQQQQQQ",
                p_type,
                flags,
                offset,
                0,
                0,
                filesz,
                0,
                8,
            )
        )

    phdr(AUDIT.PT_LOAD, 5 | (AUDIT.PF_W if rwx_load else 0), 0, 0x100)
    phdr(AUDIT.PT_LOAD, 6, 0x100, 0x20)
    phdr(AUDIT.PT_DYNAMIC, 6, 0x200, 0x40)
    phdr(AUDIT.PT_GNU_STACK, 7 if executable_stack else 6, 0, 0)
    if relro:
        phdr(AUDIT.PT_GNU_RELRO, 4, 0x100, 0x20)
    phdr(AUDIT.PT_GNU_PROPERTY, 4, 0x280, 0x20)

    header = bytearray(64)
    header[:4] = AUDIT.ELF_MAGIC
    header[4] = AUDIT.ELFCLASS64
    header[5] = AUDIT.ELFDATA2LSB
    struct.pack_into("<HHIQQQIHHHHHH", header, 16, 3, machine, 1, 0, 64, 0, 0, 64, 56, len(phdrs), 0, 0, 0)
    data[:64] = header
    for index, entry in enumerate(phdrs):
        start = 64 + index * 56
        data[start:start + 56] = entry
    if bind_now:
        struct.pack_into("<qQ", data, 0x200, AUDIT.DT_FLAGS, AUDIT.DF_BIND_NOW)
        struct.pack_into("<qQ", data, 0x210, AUDIT.DT_FLAGS_1, AUDIT.DF_1_NOW)
    struct.pack_into("<qQ", data, 0x220, AUDIT.DT_NULL, 0)
    # GNU_PROPERTY_TYPE_0 note with AArch64 BTI feature.
    desc = struct.pack("<II", AUDIT.GNU_PROPERTY_AARCH64_FEATURE_1_AND, 4)
    desc += struct.pack("<I", AUDIT.GNU_PROPERTY_AARCH64_FEATURE_1_BTI if bti else 0)
    desc += b"\0" * 4
    note = struct.pack("<III", 4, len(desc), AUDIT.NT_GNU_PROPERTY_TYPE_0)
    note += b"GNU\0" + desc
    data[0x280:0x280 + len(note)] = note
    return bytes(data)


def check(name: str, expected: str | None, **kwargs) -> None:
    global failures
    result = AUDIT.audit_elf(make_elf(**kwargs))
    found = result.get("failures", [])
    if expected is None:
        if found:
            print(f"FAIL: {name} unexpectedly failed: {found}", file=sys.stderr)
            failures += 1
        else:
            print(f"ok: {name}")
    elif expected in found:
        print(f"ok: {name} rejected ({expected})")
    else:
        print(f"FAIL: {name} did not report {expected}: {found}", file=sys.stderr)
        failures += 1


failures = 0
check("valid ELF properties", None)
check("writable executable LOAD", "writable-executable-load", rwx_load=True)
check("executable stack", "executable-stack", executable_stack=True)
check("missing GNU_RELRO", "gnu-relro", relro=False)
check("missing BIND_NOW", "bind-now", bind_now=False)
check("missing BTI", "bti", bti=False)
check("wrong ELF machine", "elf-machine", machine=62)

with tempfile.TemporaryDirectory(prefix="graphite-apk-audit-") as directory:
    temp = pathlib.Path(directory)
    good_apk = temp / "good.apk"
    with zipfile.ZipFile(good_apk, "w") as archive:
        archive.writestr("lib/arm64-v8a/libchrome.so", make_elf())
    result = AUDIT.audit_apk(good_apk)
    if result["status"] == "PASS":
        print("ok: valid APK ELF audit")
    else:
        print(f"FAIL: valid APK ELF audit failed: {result['failures']}", file=sys.stderr)
        failures += 1

    foreign_apk = temp / "foreign.apk"
    with zipfile.ZipFile(foreign_apk, "w") as archive:
        archive.writestr("lib/arm64-v8a/libchrome.so", make_elf())
        archive.writestr("lib/armeabi-v7a/libfoo.so", b"x")
    result = AUDIT.audit_apk(foreign_apk)
    if "unexpected-abi" in result["failures"]:
        print("ok: foreign ABI rejected (unexpected-abi)")
    else:
        print(f"FAIL: foreign ABI not rejected: {result['failures']}", file=sys.stderr)
        failures += 1

if failures:
    print(f"{failures} APK ELF audit check(s) failed", file=sys.stderr)
    raise SystemExit(1)
print("APK ELF audit checks passed")
