#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Audit the shipped AArch64 Chromium libraries in a Graphite APK.

This is binary evidence only. It does not replace source/build checks or
runtime isolation tests. It checks ELF properties that must be present in the
signed APK: AArch64, no writable+executable LOAD segment, non-executable GNU
stack, GNU_RELRO, immediate binding (BIND_NOW/DF_1_NOW) and AArch64 BTI.
"""

from __future__ import annotations

import hashlib
import json
import pathlib
import struct
import sys
import zipfile

ELF_MAGIC = b"\x7fELF"
ELFCLASS64 = 2
ELFDATA2LSB = 1
ET_DYN = 3
EM_AARCH64 = 183
PT_LOAD = 1
PT_DYNAMIC = 2
PT_GNU_STACK = 0x6474E551
PT_GNU_RELRO = 0x6474E552
PT_GNU_PROPERTY = 0x6474E553
PF_X = 0x1
PF_W = 0x2
DT_NULL = 0
DT_BIND_NOW = 24
DT_FLAGS = 30
DT_FLAGS_1 = 0x6FFFFFFB
DF_BIND_NOW = 0x8
DF_1_NOW = 0x1
NT_GNU_PROPERTY_TYPE_0 = 5
GNU_PROPERTY_AARCH64_FEATURE_1_AND = 0xC0000000
GNU_PROPERTY_AARCH64_FEATURE_1_BTI = 0x1
REQUIRED_LIBS = ("lib/arm64-v8a/libchrome.so",)
OPTIONAL_LIBS = ("lib/arm64-v8a/libchromium_android_linker.so",)
ABI_PREFIX = "lib/"


def u16(data: bytes, offset: int) -> int:
    return struct.unpack_from("<H", data, offset)[0]


def u32(data: bytes, offset: int) -> int:
    return struct.unpack_from("<I", data, offset)[0]


def u64(data: bytes, offset: int) -> int:
    return struct.unpack_from("<Q", data, offset)[0]


def parse_notes(blob: bytes) -> list[tuple[int, bytes, bytes]]:
    """Return (type, name, description) GNU/Android notes from a segment."""
    notes = []
    position = 0
    while position + 12 <= len(blob):
        namesz, descsz, note_type = struct.unpack_from("<III", blob, position)
        position += 12
        name_end = position + namesz
        desc_start = position + ((namesz + 3) & ~3)
        desc_end = desc_start + descsz
        if name_end > len(blob) or desc_end > len(blob):
            raise ValueError("truncated ELF note")
        name = blob[position:name_end]
        desc = blob[desc_start:desc_end]
        notes.append((note_type, name, desc))
        position = desc_start + ((descsz + 3) & ~3)
    return notes


def parse_gnu_properties(desc: bytes) -> list[tuple[int, bytes]]:
    """Parse GNU_PROPERTY_TYPE_0 description entries (64-bit alignment)."""
    properties = []
    position = 0
    while position + 8 <= len(desc):
        prop_type, prop_size = struct.unpack_from("<II", desc, position)
        data_start = position + 8
        data_end = data_start + prop_size
        if data_end > len(desc):
            raise ValueError("truncated GNU property")
        properties.append((prop_type, desc[data_start:data_end]))
        position = data_start + ((prop_size + 7) & ~7)
    return properties


def audit_elf(data: bytes) -> dict:
    """Return ELF hardening facts and a list of failed required checks."""
    if len(data) < 64 or data[:4] != ELF_MAGIC:
        return {"error": "not an ELF file", "failures": ["elf-header"]}
    elf_class, elf_data = data[4], data[5]
    if elf_class != ELFCLASS64 or elf_data != ELFDATA2LSB:
        return {"error": "not a 64-bit little-endian ELF", "failures": ["elf-class"]}
    e_type = u16(data, 16)
    e_machine = u16(data, 18)
    e_phoff = u64(data, 32)
    e_phentsize = u16(data, 54)
    e_phnum = u16(data, 56)
    if e_phentsize < 56 or e_phoff + e_phentsize * e_phnum > len(data):
        return {"error": "truncated ELF program headers", "failures": ["program-headers"]}

    loads = []
    dynamic = None
    relro = False
    stack_flags = None
    property_blobs = []
    for index in range(e_phnum):
        offset = e_phoff + index * e_phentsize
        p_type, p_flags, p_offset, _vaddr, _paddr, p_filesz, _memsz, _align = (
            struct.unpack_from("<IIQQQQQQ", data, offset)
        )
        if p_type == PT_LOAD:
            if p_offset + p_filesz > len(data):
                return {"error": "ELF LOAD segment outside file", "failures": ["load-segment"]}
            loads.append({"flags": p_flags, "offset": p_offset, "filesz": p_filesz})
        elif p_type == PT_DYNAMIC:
            if p_offset + p_filesz > len(data):
                return {"error": "ELF DYNAMIC segment outside file", "failures": ["dynamic-segment"]}
            dynamic = data[p_offset:p_offset + p_filesz]
        elif p_type == PT_GNU_RELRO:
            relro = True
        elif p_type == PT_GNU_STACK:
            stack_flags = p_flags
        elif p_type == PT_GNU_PROPERTY:
            if p_offset + p_filesz > len(data):
                return {"error": "ELF GNU_PROPERTY outside file", "failures": ["gnu-property"]}
            property_blobs.append(data[p_offset:p_offset + p_filesz])

    if not loads:
        return {"error": "ELF has no LOAD segments", "failures": ["load-segment"]}

    writable_executable = [load for load in loads if (load["flags"] & (PF_W | PF_X)) == (PF_W | PF_X)]
    stack_nx = stack_flags is not None and not (stack_flags & PF_X)

    bind_now = False
    if dynamic is not None:
        for offset in range(0, len(dynamic) - 15, 16):
            tag, value = struct.unpack_from("<qQ", dynamic, offset)
            if tag == DT_NULL:
                break
            if tag == DT_BIND_NOW:
                bind_now = True
            elif tag == DT_FLAGS and (value & DF_BIND_NOW):
                bind_now = True
            elif tag == DT_FLAGS_1 and (value & DF_1_NOW):
                bind_now = True
    else:
        bind_now = False

    bti = False
    try:
        for blob in property_blobs:
            for note_type, name, desc in parse_notes(blob):
                if note_type != NT_GNU_PROPERTY_TYPE_0 or name != b"GNU\x00":
                    continue
                for prop_type, prop_data in parse_gnu_properties(desc):
                    if prop_type == GNU_PROPERTY_AARCH64_FEATURE_1_AND and len(prop_data) >= 4:
                        features = struct.unpack_from("<I", prop_data)[0]
                        bti = bti or bool(features & GNU_PROPERTY_AARCH64_FEATURE_1_BTI)
    except ValueError as error:
        return {"error": str(error), "failures": ["gnu-property-parse"]}

    failures = []
    if e_type != ET_DYN:
        failures.append("elf-type")
    if e_machine != EM_AARCH64:
        failures.append("elf-machine")
    if writable_executable:
        failures.append("writable-executable-load")
    if not stack_nx:
        failures.append("executable-stack")
    if not relro:
        failures.append("gnu-relro")
    if not bind_now:
        failures.append("bind-now")
    if not bti:
        failures.append("bti")
    return {
        "aarch64": e_machine == EM_AARCH64,
        "elf_type_dyn": e_type == ET_DYN,
        "load_count": len(loads),
        "no_writable_executable_load": not writable_executable,
        "stack_nx": stack_nx,
        "gnu_relro": relro,
        "bind_now": bind_now,
        "bti": bti,
        "failures": failures,
    }


def file_sha256(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def audit_apk(path: pathlib.Path) -> dict:
    result = {
        "schema_version": 1,
        "apk": path.name,
        "apk_sha256": file_sha256(path),
        "apk_size": path.stat().st_size,
        "status": "FAIL",
        "failures": [],
        "libraries": {},
    }
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)):
            result["failures"].append("duplicate-zip-entries")
        native_names = sorted({name for name in names if name.startswith(ABI_PREFIX) and "/" in name[4:]})
        foreign_abis = sorted(
            name for name in native_names
            if not name.startswith("lib/arm64-v8a/")
        )
        if foreign_abis:
            result["failures"].append("unexpected-abi")
            result["unexpected_native_entries"] = foreign_abis[:20]
        for required in REQUIRED_LIBS:
            if required not in names:
                result["failures"].append(f"missing:{required}")
        for name in REQUIRED_LIBS + tuple(n for n in OPTIONAL_LIBS if n in names):
            if name not in names:
                continue
            details = audit_elf(archive.read(name))
            result["libraries"][name] = details
            for failure in details.get("failures", []):
                result["failures"].append(f"{name}:{failure}")
    if not result["failures"]:
        result["status"] = "PASS"
    return result


def main() -> int:
    arguments = sys.argv[1:]
    if not arguments or arguments[0].startswith("-"):
        print("usage: audit-apk-elf.py <apk>", file=sys.stderr)
        return 2
    apk = pathlib.Path(arguments[0])
    if not apk.is_file():
        print(f"error: APK not found: {apk}", file=sys.stderr)
        return 1
    try:
        result = audit_apk(apk)
    except (OSError, zipfile.BadZipFile, struct.error, ValueError) as error:
        print(f"error: APK ELF audit failed: {error}", file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2, sort_keys=True))
    if result["status"] != "PASS":
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
