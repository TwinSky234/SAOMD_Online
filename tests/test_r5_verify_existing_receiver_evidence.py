"""Original bounded R5 receiver ZIP attestation (synthetic offline cases).

The user's ZIP itself is NOT checked into GitHub; this test models its exact
retained executable lengths, site offsets and manifest hash relationships.
"""
import hashlib
import importlib.util
from io import BytesIO
import json
from pathlib import Path
import struct
import unittest
from unittest.mock import patch
import zipfile

SOURCE = Path(__file__).resolve().parents[1] / "tools" / "r5_verify_existing_receiver_evidence.py"
spec = importlib.util.spec_from_file_location("r5_bounded_original", SOURCE)
r5 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r5)


def original_shaped_zip(*, level_mutation=False, wrong_manifest_elf=False,
                        omit_name=None, oversized_name=None):
    receiver = bytearray(24576)
    caller = bytearray(208)
    for rva, expected in r5.EXPECTED_RECEIVER_WORDS.items():
        struct.pack_into("<I", receiver, rva - r5.RECEIVER_START_RVA, expected)
    for rva, expected in r5.EXPECTED_ORIGINAL_CALLER_WORDS.items():
        struct.pack_into("<I", caller, rva - r5.CALLER_START_RVA, expected)
    for level in r5.LEVEL_WINDOWS:
        for rva, expected in level:
            struct.pack_into("<I", receiver, rva - r5.RECEIVER_START_RVA, expected)
    # The caller bytes are independently retained inside the original
    # receiver's larger overlapping 0x6000 window. Synthetic fixture must
    # preserve that exact original relation.
    overlap = r5.CALLER_START_RVA - r5.RECEIVER_START_RVA
    receiver[overlap:overlap + len(caller)] = caller
    if level_mutation:
        struct.pack_into("<I", receiver, 0x11AED34 - r5.RECEIVER_START_RVA, 0xD503201F)
    manifest = {
        "build": 555,
        "original_elf_sha256": ("0" * 64 if wrong_manifest_elf else
                                r5.PINNED_ORIGINAL_ELF_SHA256_FROM_MANIFEST),
        "receiver_start_rva": "0x11abc4c",
        "receiver_retained_byte_length": 24576,
        "receiver_retained_sha256": r5.sha256(receiver),
        "caller_start_rva": "0x11ac65c",
        "caller_retained_byte_length": 208,
        "caller_retained_sha256": r5.sha256(caller),
        "confirmed_r44_receiver_rva": "0x11abc4c",
        "original_handoff_blr_rva": "0x11ac6dc",
    }
    entries = {
        "manifest.json": json.dumps(manifest).encode(),
        r5.RECEIVER_NAME: bytes(receiver),
        r5.CALLER_NAME: bytes(caller),
        "receiver_0x11abc4c_0x6000_disasm.txt": b"",
        "caller_0x11ac65c_0xd0_disasm.txt": b"",
        "receiver_first_hop_direct_bl_windows.txt": b"",
    }
    if omit_name:
        del entries[omit_name]
    if oversized_name:
        entries[oversized_name] = b"x" * (r5.MAX_ZIP_ENTRY_BYTES + 1)
    out = BytesIO()
    with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED) as z:
        for name, value in entries.items():
            z.writestr(name, value)
    return out.getvalue()


def verify_synthetic_zip(data):
    # The production ZIP checksum is unchangeable through its CLI. Only the
    # test uses monkeypatching to exercise manifest/opcode checks in isolation.
    with patch.object(r5, "PINNED_EVIDENCE_ZIP_SHA256", r5.sha256(data)):
        return r5.verify_bounded_original_evidence(data)


class OriginalBoundedReceiverEvidenceTests(unittest.TestCase):
    def test_original_level_bl_positive_and_negative_relocations(self):
        self.assertEqual(r5.bl_target(0x97E5F93D, 0x11AED30), 0xB2D224)
        self.assertEqual(r5.bl_target(0x97F9C7D1, 0x11AED40), 0x1020C84)
        self.assertEqual(r5.bl_target(0x97E5F654, 0x11AF8D4), 0xB2D224)
        self.assertEqual(r5.bl_target(0x97F9C4E8, 0x11AF8E4), 0x1020C84)
        with self.assertRaisesRegex(r5.EvidenceStop, "expected original direct BL"):
            r5.bl_target(0xD503201F, 0x11AED30)

    def test_original_shaped_two_display_windows_verified_but_not_playable_level(self):
        report = verify_synthetic_zip(original_shaped_zip())
        self.assertEqual(len(report["native_level_display_windows"]), 2)
        self.assertEqual(sum(len(p["original_words"]) for p in
                             report["native_level_display_windows"]), 12)
        self.assertEqual(
            [p["native_level_getter_target_rva"] for p in
             report["native_level_display_windows"]],
            ["0x00b2d224", "0x00b2d224"],
        )
        self.assertTrue(report["original_member_selection_virtual_blr_verified"])
        self.assertFalse(report["native_playable_character_level_hydration_proven"])
        self.assertFalse(report["original_full_elf_independently_available_or_rehashed"])
        self.assertFalse(report["original_second_direct_receiver_caller_0x11b9db4_in_this_zip"])
        self.assertFalse(report["signed_or_installed"])

    def test_real_original_zip_sha256_is_pinned_not_a_user_editable_flag(self):
        with self.assertRaisesRegex(r5.EvidenceStop, "ZIP SHA256 mismatch"):
            r5.verify_bounded_original_evidence(original_shaped_zip())
        self.assertEqual(len(r5.PINNED_EVIDENCE_ZIP_SHA256), 64)

    def test_even_with_matching_outer_zip_hash_mutated_level_instruction_fails(self):
        with self.assertRaisesRegex(r5.EvidenceStop, "original bounded Level opcode mismatch"):
            verify_synthetic_zip(original_shaped_zip(level_mutation=True))

    def test_independently_rehashed_wrapper_cannot_hide_invalid_original_manifest(self):
        with self.assertRaisesRegex(r5.EvidenceStop, "manifest field mismatch"):
            verify_synthetic_zip(original_shaped_zip(wrong_manifest_elf=True))

    def test_missing_member_or_oversized_zip_member_fails_before_code_extraction(self):
        with self.assertRaisesRegex(r5.EvidenceStop, "member list differs"):
            verify_synthetic_zip(original_shaped_zip(omit_name=r5.CALLER_NAME))
        with self.assertRaisesRegex(r5.EvidenceStop, "oversized original receiver ZIP member"):
            verify_synthetic_zip(original_shaped_zip(
                oversized_name="receiver_first_hop_direct_bl_windows.txt"))

    def test_no_available_full_elf_and_unverified_second_direct_caller_are_never_claimed(self):
        report = verify_synthetic_zip(original_shaped_zip())
        self.assertFalse(report["native_other_five_screen_entrypoints_proven"])
        self.assertFalse(report["backend_contacted"])
        self.assertFalse(report["game_or_native_save_modified"])
        self.assertEqual(len(report["original_direct_bl_targets_verified"]), 8)

    def test_source_does_not_contact_app_signer_android_device_or_backend(self):
        s = SOURCE.read_text(encoding="utf8")
        for term in ("import subprocess", "import requests", "adb.exe",
                     "install-multiple", "SupabaseClient", "Interceptor.attach"):
            self.assertNotIn(term, s)


if __name__ == "__main__":
    unittest.main()
