#!/usr/bin/env python3
"""Read-only attestation of the ALREADY provided ORIGINAL R5 receiver ZIP.

This is a bounded proof of the two native Level *display* call sequences and
the Member Selection source/caller. It NEVER claims that the whole original
ELF has been rehashed or that game/battle Level1 hydration works. No ADB,
network, Frida, APK installation, native write or player-data mutation.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys
import zipfile

PINNED_EVIDENCE_ZIP_SHA256 = (
    "50b0b30c72dcbe5ec14023845071d62379edabff5b856e0100628c2f271345f4"
)
PINNED_ORIGINAL_ELF_SHA256_FROM_MANIFEST = (
    "71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952"
)
RECEIVER_START_RVA = 0x011ABC4C
CALLER_START_RVA = 0x011AC65C
RECEIVER_NAME = "receiver_0x11abc4c_0x6000.bin"
CALLER_NAME = "caller_0x11ac65c_0xd0.bin"
FILES = frozenset((
    "manifest.json", RECEIVER_NAME,
    "receiver_0x11abc4c_0x6000_disasm.txt",
    CALLER_NAME, "caller_0x11ac65c_0xd0_disasm.txt",
    "receiver_first_hop_direct_bl_windows.txt",
))
MAX_ZIP_SIZE = 1024 * 1024
MAX_ZIP_ENTRY_BYTES = 512 * 1024

# All 12 ORIGINAL words are inside the 0x6000-byte user-provided binary,
# NOT derived by repeating a runtime observer or manufacturing ELF bytes.
LEVEL_WINDOWS = (
    ((0x011AED2C, 0x9101C2C0), (0x011AED30, 0x97E5F93D),
     (0x011AED34, 0x2A0003E1), (0x011AED38, 0x2A1F03E2),
     (0x011AED3C, 0xAA1303E0), (0x011AED40, 0x97F9C7D1)),
    ((0x011AF8D0, 0x9101C320), (0x011AF8D4, 0x97E5F654),
     (0x011AF8D8, 0x2A0003E1), (0x011AF8DC, 0x2A1F03E2),
     (0x011AF8E0, 0xAA1303E0), (0x011AF8E4, 0x97F9C4E8)),
)
EXPECTED_RECEIVER_WORDS = {
    0x011ABC4C: 0xA9BA6FFC,
    0x011ABC8C: 0xAA0103F4,
    0x011ABCD4: 0xA9402688,
    0x011ABD00: 0xF8797908,
    0x011ABD04: 0xB9401116,
    0x011ABEC4: 0xD63F0100,
    0x011ABF00: 0xD65F03C0,
}
EXPECTED_ORIGINAL_CALLER_WORDS = {
    0x011AC684: 0x97F0B85B,
    0x011AC690: 0x97EC0FDF,
    0x011AC6BC: 0x97F7D380,
    0x011AC6C8: 0x97F7E6D0,
    0x011AC6CC: 0xF9400268,
    0x011AC6D0: 0xF943B108,
    0x011AC6D4: 0x910003E1,
    0x011AC6D8: 0xAA1303E0,
    0x011AC6DC: 0xD63F0100,
}
EXPECTED_BL_TARGETS = {
    0x011AED30: 0x00B2D224,  # original native readLevel(char+0x70)
    0x011AED40: 0x01020C84,  # original UI value setter
    0x011AF8D4: 0x00B2D224,
    0x011AF8E4: 0x01020C84,
    0x011AC684: 0x00DDA7F0,  # original GameApi+0xE0 header accessor
    0x011AC690: 0x00CB060C,  # original pointer-vector copy
    0x011AC6BC: 0x00FA14BC,  # original Member Selection filter
    0x011AC6C8: 0x00FA6208,  # original local sort
}


class EvidenceStop(ValueError):
    pass


def sha256(blob):
    return hashlib.sha256(blob).hexdigest()


def word(blob, start_rva, rva):
    offset = rva - start_rva
    if offset < 0 or offset % 4 or offset > len(blob) - 4:
        raise EvidenceStop(f"original instruction 0x{rva:08x} not in retained binary")
    return struct.unpack_from("<I", blob, offset)[0]


def bl_target(inst, rva):
    if inst & 0xFC000000 != 0x94000000:
        raise EvidenceStop(f"expected original direct BL at 0x{rva:08x}")
    displacement = inst & 0x03FFFFFF
    if displacement & (1 << 25):
        displacement -= 1 << 26
    return rva + displacement * 4


def verify_bounded_original_evidence(data):
    if sha256(data) != PINNED_EVIDENCE_ZIP_SHA256:
        raise EvidenceStop("one-time original receiver evidence ZIP SHA256 mismatch")
    if len(data) > MAX_ZIP_SIZE:
        raise EvidenceStop("oversized original bounded receiver ZIP")
    from io import BytesIO
    with zipfile.ZipFile(BytesIO(data)) as archive:
        infos = archive.infolist()
        if len(infos) != len(FILES) or {x.filename for x in infos} != FILES:
            raise EvidenceStop("original ZIP member list differs from pinned one-time evidence")
        if any(x.file_size > MAX_ZIP_ENTRY_BYTES for x in infos):
            raise EvidenceStop("oversized original receiver ZIP member")
        manifest = json.loads(archive.read("manifest.json"))
        receiver = archive.read(RECEIVER_NAME)
        caller = archive.read(CALLER_NAME)

    for k, exact in {
        "build": 555,
        "original_elf_sha256": PINNED_ORIGINAL_ELF_SHA256_FROM_MANIFEST,
        "receiver_start_rva": "0x11abc4c",
        "receiver_retained_byte_length": 24576,
        "caller_start_rva": "0x11ac65c",
        "caller_retained_byte_length": 208,
        "confirmed_r44_receiver_rva": "0x11abc4c",
        "original_handoff_blr_rva": "0x11ac6dc",
    }.items():
        if manifest.get(k) != exact:
            raise EvidenceStop(f"original one-time manifest field mismatch: {k}")
    if (len(receiver) != manifest["receiver_retained_byte_length"] or
        len(caller) != manifest["caller_retained_byte_length"] or
        sha256(receiver) != manifest["receiver_retained_sha256"] or
        sha256(caller) != manifest["caller_retained_sha256"]):
        raise EvidenceStop("retained original executable bytes and manifest hashes disagree")
    # The original 0x11AC65C caller is ALSO contained inside the 0x6000
    # receiver-neighbourhood capture. Cross-check the TWO independent saved
    # byte copies instead of accidentally reading an unrelated/zero-filled
    # site from the larger array when verifying the caller BL chain.
    offset = CALLER_START_RVA - RECEIVER_START_RVA
    if offset < 0 or offset + len(caller) > len(receiver) or (
        receiver[offset:offset + len(caller)] != caller
    ):
        raise EvidenceStop("two overlapping original receiver/caller byte copies disagree")
    checked = []
    for start, blob, originals in (
        (RECEIVER_START_RVA, receiver, EXPECTED_RECEIVER_WORDS),
        (CALLER_START_RVA, caller, EXPECTED_ORIGINAL_CALLER_WORDS),
    ):
        for rva, expected in originals.items():
            actual = word(blob, start, rva)
            if actual != expected:
                raise EvidenceStop(f"pinned original opcode mismatch 0x{rva:08x}")
            checked.append({"rva": f"0x{rva:08x}", "original_word": f"0x{actual:08x}"})
    proven_display_windows = []
    for sequence in LEVEL_WINDOWS:
        opcodes = []
        for rva, expected in sequence:
            actual = word(receiver, RECEIVER_START_RVA, rva)
            if actual != expected:
                raise EvidenceStop(f"original bounded Level opcode mismatch at 0x{rva:08x}")
            opcodes.append({"rva": f"0x{rva:08x}", "word": f"0x{actual:08x}"})
        getter = sequence[1][0]
        setter = sequence[-1][0]
        if bl_target(word(receiver, RECEIVER_START_RVA, getter), getter) != 0xB2D224:
            raise EvidenceStop("original Level getter direct BL target mismatch")
        if bl_target(word(receiver, RECEIVER_START_RVA, setter), setter) != 0x1020C84:
            raise EvidenceStop("original Level UI setter direct BL target mismatch")
        proven_display_windows.append({
            "native_level_getter_bl_rva": f"0x{getter:08x}",
            "native_level_getter_target_rva": "0x00b2d224",
            "original_ui_setter_bl_rva": f"0x{setter:08x}",
            "original_ui_setter_target_rva": "0x01020c84",
            "original_words": opcodes,
            "pinned_original_bytes_verified": True,
            "playable_native_level1_proven": False,
        })
    for rva, target in EXPECTED_BL_TARGETS.items():
        # The caller window is a subset of the larger receiver window. Check
        # its OWN independently hashed capture after cross-validating overlap.
        start, blob = ((CALLER_START_RVA, caller)
                       if CALLER_START_RVA <= rva < CALLER_START_RVA + len(caller)
                       else (RECEIVER_START_RVA, receiver))
        if bl_target(word(blob, start, rva), rva) != target:
            raise EvidenceStop(f"original bounded BL target mismatch at 0x{rva:08x}")
    if word(caller, CALLER_START_RVA, 0x11AC6DC) != 0xD63F0100:
        raise EvidenceStop("observed original vtable receiver BLR no longer pinned")
    return {
        "kind": "r5-pinned-bounded-original-receiver-attestation",
        "source_evidence_zip_sha256": PINNED_EVIDENCE_ZIP_SHA256,
        "original_full_elf_sha256_from_pinned_manifest_only":
            PINNED_ORIGINAL_ELF_SHA256_FROM_MANIFEST,
        "original_full_elf_independently_available_or_rehashed": False,
        "receiver_start_rva": "0x011abc4c",
        "receiver_retained_sha256": sha256(receiver),
        "caller_start_rva": "0x011ac65c",
        "caller_retained_sha256": sha256(caller),
        "receiver_and_caller_pinned_words": checked,
        "native_level_display_windows": proven_display_windows,
        "original_direct_bl_targets_verified": [
            {"bl_rva": f"0x{rva:08x}", "target_rva": f"0x{target:08x}"}
            for rva, target in sorted(EXPECTED_BL_TARGETS.items())
        ],
        "original_member_selection_virtual_blr_verified": True,
        "original_second_direct_receiver_caller_0x11b9db4_in_this_zip": False,
        "native_other_five_screen_entrypoints_proven": False,
        "native_playable_character_level_hydration_proven": False,
        "signed_or_installed": False,
        "game_or_native_save_modified": False,
        "backend_contacted": False,
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--one-time-evidence-zip", type=Path, required=True)
    parser.add_argument("--output-json", type=Path, required=True)
    args = parser.parse_args(argv)
    if args.output_json.suffix.lower() != ".json" or args.output_json.exists():
        raise EvidenceStop("output must be a NEW .json file; refuse overwrite")
    if args.one_time_evidence_zip.stat().st_size > MAX_ZIP_SIZE:
        raise EvidenceStop("oversized one-time original ZIP")
    report = verify_bounded_original_evidence(args.one_time_evidence_zip.read_bytes())
    args.output_json.parent.mkdir(parents=True, exist_ok=True)
    with args.output_json.open("x", encoding="utf8") as output:
        json.dump(report, output, indent=2)
        output.write("\n")
    print("PASS: original ZIP manifest, original receiver/caller hashes and 12 Level words")
    print("Only Level DISPLAY flow pinned: native playable Level1 NOT proven")
    print("Report:", args.output_json)
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (EvidenceStop, OSError, ValueError, zipfile.BadZipFile) as exc:
        print("R5 bounded original evidence STOP:", exc, file=sys.stderr)
        raise SystemExit(2) from exc
