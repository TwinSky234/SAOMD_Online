#!/usr/bin/env python3
"""ONE-PASS, READ-ONLY original SAOMD EU build555 ARM64 ELF evidence.

Use the existing ORIGINAL arm64 split APK or an already extracted
libcocos2dcpp.so. No ADB, Frida, Java, signer, network, backend or APK writes.
Reuses the single pinned original ELF SHA256, NOT a guessed newer R4/R5 ELF.
Output is an independent bounded raw-callsite report for offline review.
Direct BL xrefs alone do NOT establish original scene/menu identity.
"""
from __future__ import annotations

import argparse
from bisect import bisect_left, bisect_right
import hashlib
from itertools import islice
import json
import struct
import sys
import zipfile
from pathlib import Path

ORIGINAL_ELF_SHA256 = "71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952"
TARGETS = {
    "original_global_roster_getter": 0x00DDA7F0,
    "original_master_id_getter": 0x00B2C9D0,
    "original_native_level_getter": 0x00B2D224,
    "original_level_ui_setter": 0x01020C84,
    "original_shallow_local_vector_copy": 0x00CB060C,
    "original_member_filter": 0x00FA14BC,
    "original_member_sort": 0x00FA6208,
    "original_other_local_filter": 0x00FA697C,
    "original_common_receiver": 0x011ABC4C,
    # Entrypoints are grounded by original prologue/receiver evidence.
    # Scanning their CALLERS may help establish UI screen ownership later.
    "original_observed_member_selection_entry": 0x011AC65C,
    "original_unproven_direct_wrapper_entry": 0x011B9EAC,
    "candidate_per_character_predicate": 0x013B75E0,
    "candidate_per_character_row_builder": 0x013B8BD0,
    # These are original candidate LOOP locations, not claimed functions.
    "candidate_global_char_iteration_a": 0x013B709C,
    "candidate_global_char_iteration_b": 0x013B8930,
    "candidate_global_char_iteration_c": 0x013BA120,
}
# These pairs are already established by the user's ORIGINAL bounded text,
# manifest or directly tested original machine-word source. Verify all of
# them against the SAME full ELF before accepting the resulting report.
EXPECTED_CALLS = {
    0x011AC684: 0x00DDA7F0,  # observed virtual Member Selection input
    0x011AC690: 0x00CB060C,
    0x011AC6BC: 0x00FA14BC,
    0x011AC6C8: 0x00FA6208,
    0x011AED30: 0x00B2D224,  # candidate Level text renderer
    0x011AF8D4: 0x00B2D224,
    0x011AED40: 0x01020C84,
    0x011AF8E4: 0x01020C84,
    0x011B9D94: 0x00DDA7F0,  # second direct local-copy caller, R11
    0x011B9DA0: 0x00CB060C,
    0x011B9DA8: 0x00FA697C,
    0x011B9DB4: 0x011ABC4C,
    0x011B9EBC: 0x011ABC4C,  # OTHER original direct wrapper: x1 unproven
}
EXISTING_RECEIVER_DIRECT_CALLERS = (0x011B9DB4, 0x011B9EBC)
MACHINE_AARCH64 = 183
PT_LOAD = 1
PF_X = 1
MAX_ORIGINAL_ELF_BYTES = 128 * 1024 * 1024  # exceeds expected build555 original, bounded ZIP input
MAX_REPORT_CORRELATIONS = 512


class EvidenceStop(ValueError):
    """Reject any unknown/mismatched ELF instead of producing false evidence."""


def hex_rva(rva: int) -> str:
    return f"0x{rva:08x}"


def verify_original(image: bytes) -> str:
    digest = hashlib.sha256(image).hexdigest()
    if digest != ORIGINAL_ELF_SHA256:
        raise EvidenceStop(
            "wrong original build555 ELF SHA256; refusing changed R4/R5 module: " + digest
        )
    return digest


def executable_segments(image: bytes) -> list[tuple[int, int, int]]:
    """(file_offset, original ELF virtual/RVA, number of FILE bytes)."""
    if len(image) < 64 or image[:6] != b"\x7fELF\x02\x01":
        raise EvidenceStop("expected ELF64 little-endian original library")
    if struct.unpack_from("<H", image, 16)[0] != 3:
        raise EvidenceStop("expected Android ET_DYN original shared object")
    if struct.unpack_from("<H", image, 18)[0] != MACHINE_AARCH64:
        raise EvidenceStop("original executable is not AArch64")
    phoff = struct.unpack_from("<Q", image, 32)[0]
    phentsize, phnum = struct.unpack_from("<HH", image, 54)
    if phentsize < 56 or not 0 < phnum < 128 or phoff + phnum * phentsize > len(image):
        raise EvidenceStop("ELF executable segment header out of bounds")
    out = []
    for n in range(phnum):
        ptype, flags, offset, vaddr, _paddr, filesz, memsz, _align = struct.unpack_from(
            "<IIQQQQQQ", image, phoff + n * phentsize
        )
        if ptype != PT_LOAD or not flags & PF_X:
            continue
        if offset > len(image) or filesz > len(image) - offset or filesz > memsz:
            raise EvidenceStop("ELF executable file span is invalid")
        if vaddr % 4 or offset % 4 or filesz < 4:
            raise EvidenceStop("ELF executable segment has unaligned file/RVA")
        out.append((offset, vaddr, filesz))
    if not out:
        raise EvidenceStop("no executable ARM64 PT_LOAD present")
    ordered = sorted(out, key=lambda item: item[1])
    for left, right in zip(ordered, ordered[1:]):
        if left[1] + left[2] > right[1]:
            raise EvidenceStop("overlapping executable segments")
    return ordered


def decode_bl_target(word: int, site_rva: int) -> int | None:
    # AArch64 BL: 100101 | signed imm26*4, relative to THIS instruction.
    if (word & 0xFC000000) != 0x94000000:
        return None
    delta = word & 0x03FFFFFF
    if delta & (1 << 25):
        delta -= 1 << 26
    return site_rva + (delta * 4)


def read_word(image: bytes, segments: list[tuple[int, int, int]], rva: int) -> int:
    for file_off, virtual, size in segments:
        if virtual <= rva <= virtual + size - 4:
            return struct.unpack_from("<I", image, file_off + rva - virtual)[0]
    raise EvidenceStop("original expected call site is outside executable ELF: " + hex_rva(rva))


def bounded_original_window(
    image: bytes, segments: list[tuple[int, int, int]], site: int, padding: int = 96
) -> dict:
    """Hex-only source, bounded within the same executable ELF segment."""
    for off, vaddr, size in segments:
        if vaddr <= site < vaddr + size:
            a = max(vaddr, (site - padding) & ~3)
            b = min(vaddr + size, ((site + padding + 4 + 3) & ~3))
            b -= (b - a) % 4
            return {
                "start_rva": hex_rva(a),
                "end_rva_exclusive": hex_rva(b),
                "bytes_hex": image[off + a - vaddr:off + b - vaddr].hex(),
            }
    raise EvidenceStop("cannot bound original executable site " + hex_rva(site))


def collect_direct_bl(image: bytes, segments: list[tuple[int, int, int]], targets: dict):
    wanted = {rva: key for key, rva in targets.items()}
    hits = {key: [] for key in targets}
    for off, virtual, size in segments:
        end = size - size % 4
        for n in range(0, end, 4):
            word = struct.unpack_from("<I", image, off + n)[0]
            if (word & 0xFC000000) != 0x94000000:
                continue
            rva = virtual + n
            target = decode_bl_target(word, rva)
            name = wanted.get(target)
            if name is not None:
                hits[name].append((rva, word))
    return hits


def correlate_original_callsite_proximity(
    hits: dict, max_correlations: int = MAX_REPORT_CORRELATIONS
) -> dict:
    """Bounded index-joined BL proximity, NEVER native scene attribution.

    Candidate groups are NOT a disassembled control-flow graph: calls may be
    separated by branch/return/function boundaries. Every result is labeled
    proximity only, explicitly not proof of a safe native UI hook.
    """
    if not isinstance(max_correlations, int) or not 1 <= max_correlations <= 8192:
        raise EvidenceStop("invalid maximum output correlations")

    def sites(name):
        return sorted(set(site for site, _word in hits.get(name, [])))

    def next_sites(ordered, after, last):
        return ordered[bisect_left(ordered, after):bisect_right(ordered, last)]

    def candidate_levels():
        setters = sites("original_level_ui_setter")
        for getter in sites("original_native_level_getter"):
            for setter in next_sites(setters, getter + 4, getter + 0x60):
                yield {
                    "level_getter_bl_rva": hex_rva(getter),
                    "level_ui_setter_bl_rva": hex_rva(setter),
                    "byte_distance": setter - getter,
                    "proof_of_playable_level1": False,
                    "same_original_function_proven": False,
                }

    def candidate_local_copy():
        copies = sites("original_shallow_local_vector_copy")
        filters = sorted(set(sites("original_other_local_filter") +
                             sites("original_member_filter")))
        receivers = sites("original_common_receiver")
        for getter in sites("original_global_roster_getter"):
            for copy in next_sites(copies, getter + 4, getter + 0x40):
                for filt in next_sites(filters, copy + 4, copy + 0x50):
                    for receiver in next_sites(receivers, filt + 4, filt + 0x80):
                        yield {
                            "roster_getter_bl_rva": hex_rva(getter),
                            "local_copy_bl_rva": hex_rva(copy),
                            "filter_bl_rva": hex_rva(filt),
                            "direct_receiver_bl_rva": hex_rva(receiver),
                            "actual_screen_ownership_proven": False,
                            "original_x1_vector_lifetime_proven": False,
                            "same_original_function_proven": False,
                        }

    level_pairs = list(islice(candidate_levels(), max_correlations + 1))
    local_sequences = list(islice(candidate_local_copy(), max_correlations + 1))
    return {
        "candidate_level_getter_to_ui_setter_proximity_not_proof":
            level_pairs[:max_correlations],
        "candidate_roster_copy_filter_receiver_proximity_not_proof":
            local_sequences[:max_correlations],
        "candidate_level_proximity_truncated": len(level_pairs) > max_correlations,
        "candidate_roster_proximity_truncated": len(local_sequences) > max_correlations,
        "max_correlations_per_group": max_correlations,
    }


def analyse(image: bytes, *, targets: dict = TARGETS, checks: dict = EXPECTED_CALLS,
            expected_receiver_sites: tuple | None = EXISTING_RECEIVER_DIRECT_CALLERS,
            max_windows_per_target: int = 192):
    segments = executable_segments(image)
    for site, target in checks.items():
        word = read_word(image, segments, site)
        if decode_bl_target(word, site) != target:
            raise EvidenceStop(
                f"pinned original BL mismatch: site={hex_rva(site)}, "
                f"expected target={hex_rva(target)}, opcode={word:08x}"
            )
    hits = collect_direct_bl(image, segments, targets)
    if expected_receiver_sites is not None and "original_common_receiver" in hits:
        callers = tuple(sorted(site for site, _ in hits["original_common_receiver"]))
        if callers != tuple(sorted(expected_receiver_sites)):
            raise EvidenceStop(
                "receiver's ORIGINAL direct BL callers disagree with one-time manifest"
            )
    per_target = {}
    for name, target in targets.items():
        refs = hits[name]
        per_target[name] = {
            "target_rva": hex_rva(target),
            "direct_bl_count": len(refs),
            "all_direct_bl_sites": [hex_rva(site) for site, _ in refs],
            "bounded_windows_truncated": len(refs) > max_windows_per_target,
            "first_bounded_executable_windows": [
                {
                    "callsite_rva": hex_rva(site),
                    "original_bl_word": f"0x{word:08x}",
                    **bounded_original_window(image, segments, site),
                }
                for site, word in refs[:max_windows_per_target]
            ],
        }
    return {
        "kind": "original-arm64-one-pass-static-evidence",
        "build": 555,
        "original_elf_sha256": hashlib.sha256(image).hexdigest(),
        "executed_on_android": False,
        "installed_or_mutated_game": False,
        "backend_contacted": False,
        "original_elf_segments": [
            {
                "file_offset": hex_rva(off),
                "virtual_rva": hex_rva(vaddr),
                "file_bytes": size,
            }
            for off, vaddr, size in segments
        ],
        "pinned_existing_direct_calls_verified": [
            {"callsite_rva": hex_rva(site), "target_rva": hex_rva(target)}
            for site, target in sorted(checks.items())
        ],
        "targets": per_target,
        "one_pass_bounded_callsite_correlations": correlate_original_callsite_proximity(hits),
        # The original protected getter/body is NOT contained in the earlier
        # bounded receiver evidence ZIP. Save its REAL code bytes in the same
        # static pass, together with every direct caller, instead of asking
        # for separate native Level1 traces later.
        "bounded_original_target_code_windows": {
            name: bounded_original_window(image, segments, target)
            for name, target in targets.items()
        },
        "scene_names_inferred_from_call_proximity": False,
        "unknown_screen_ownership_requires_separate_evidence": True,
        "playable_native_level_hydration_proven": False,
        "source_only": True,
    }


def load_original(*, elf: Path | None, split_apk: Path | None) -> bytes:
    if (elf is None) == (split_apk is None):
        raise EvidenceStop("supply exactly ONE original ELF or original ARM64 split APK")
    if elf is not None:
        if elf.stat().st_size > MAX_ORIGINAL_ELF_BYTES:
            raise EvidenceStop("original ELF exceeds bounded input size")
        data = elf.read_bytes()
    else:
        with zipfile.ZipFile(split_apk, "r") as package:
            entries = [
                info for info in package.infolist()
                if info.filename in (
                    "lib/arm64-v8a/libcocos2dcpp.so",
                    "lib/arm64_v8a/libcocos2dcpp.so",
                )
            ]
            if len(entries) != 1:
                raise EvidenceStop("original ARM64 split does not contain unique library")
            info = entries[0]
            if info.file_size > MAX_ORIGINAL_ELF_BYTES:
                raise EvidenceStop("original ARM64 ELF ZIP entry exceeds bounded size")
            # The expected single library is finite; no unbounded ZIP extraction.
            with package.open(info, "r") as source:
                data = source.read(MAX_ORIGINAL_ELF_BYTES + 1)
            if len(data) != info.file_size or len(data) > MAX_ORIGINAL_ELF_BYTES:
                raise EvidenceStop("original ARM64 ELF ZIP entry size mismatch")
    verify_original(data)
    return data


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--original-elf", type=Path)
    source.add_argument("--original-arm64-split-apk", type=Path)
    parser.add_argument("--output-json", type=Path, required=True)
    args = parser.parse_args(argv)
    if args.output_json.suffix.lower() != ".json" or args.output_json.exists():
        raise EvidenceStop("choose a NEW output .json path; never overwrite prior evidence")
    image = load_original(elf=args.original_elf, split_apk=args.original_arm64_split_apk)
    report = analyse(image)
    args.output_json.parent.mkdir(parents=True, exist_ok=True)
    with args.output_json.open("x", encoding="utf-8") as target:
        json.dump(report, target, indent=2, ensure_ascii=False)
        target.write("\n")
    print("PASS: original build555 ELF SHA256 + pinned original callsites verified")
    print("Read-only output:", args.output_json)
    print("Original screen attribution / playable Level1: NOT inferred or altered")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (EvidenceStop, OSError, zipfile.BadZipFile) as exc:
        print("R5 one-pass original evidence STOP:", exc, file=sys.stderr)
        raise SystemExit(2) from exc
