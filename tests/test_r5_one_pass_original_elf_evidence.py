"""Offline tests only; synthetic tiny AArch64 ELF, NEVER live game files."""
import hashlib
import importlib.util
import struct
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

SOURCE = Path(__file__).resolve().parents[1] / "tools" / "r5_one_pass_original_elf_evidence.py"
spec = importlib.util.spec_from_file_location("r5_static_evidence", SOURCE)
r5 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r5)


def bl(site, dest):
    d = dest - site
    if d % 4:
        raise ValueError("unaligned BL")
    v = d // 4
    if not -(1 << 25) <= v < (1 << 25):
        raise ValueError("BL range")
    return 0x94000000 | (v & 0x03FFFFFF)


def fixture(word_overrides=None, machine=183):
    image = bytearray(0x300)
    image[:7] = b"\x7fELF\x02\x01\x01"
    struct.pack_into("<H", image, 16, 3)  # original Android ET_DYN
    struct.pack_into("<H", image, 18, machine)
    struct.pack_into("<Q", image, 32, 64)
    struct.pack_into("<H", image, 54, 56)
    struct.pack_into("<H", image, 56, 1)
    struct.pack_into("<IIQQQQQQ", image, 64,
                     1, 5, 0x100, 0x1000, 0, 0x60, 0x60, 0x1000)
    # First is forward branch, second is negative branch, last another target.
    words = {
        0x1000: bl(0x1000, 0x1020),
        0x1004: bl(0x1004, 0x1000),
        0x1008: 0xD65F03C0,  # RET; never claim as an original target call
        0x100C: bl(0x100C, 0x1020),
    }
    words.update(word_overrides or {})
    for rva, word in words.items():
        struct.pack_into("<I", image, 0x100 + rva - 0x1000, word)
    return bytes(image)


class OnePassOriginalEvidenceTests(unittest.TestCase):

    def test_signed_positive_and_negative_aarch64_bl(self):
        self.assertEqual(r5.decode_bl_target(bl(0x1000, 0x1020), 0x1000), 0x1020)
        self.assertEqual(r5.decode_bl_target(bl(0x1004, 0x1000), 0x1004), 0x1000)
        self.assertIsNone(r5.decode_bl_target(0xD65F03C0, 0x1008))
        self.assertEqual(r5.decode_bl_target(bl(0x11B9DB4, 0x11ABC4C), 0x11B9DB4),
                         0x11ABC4C)

    def test_executable_pt_load_and_short_bounded_hex_windows(self):
        img = fixture()
        self.assertEqual(r5.executable_segments(img), [(0x100, 0x1000, 0x60)])
        window = r5.bounded_original_window(img, r5.executable_segments(img), 0x1000)
        self.assertEqual(window["start_rva"], "0x00001000")
        self.assertTrue(window["bytes_hex"].startswith(
            struct.pack("<I", bl(0x1000, 0x1020)).hex()))
        self.assertLessEqual(len(window["bytes_hex"]), 0x60 * 2)

    def test_report_collects_all_target_xrefs_not_just_first_appearance(self):
        data = fixture()
        targets = {"forward": 0x1020, "backwards": 0x1000}
        checks = {0x1000: 0x1020, 0x1004: 0x1000}
        result = r5.analyse(data, targets=targets, checks=checks,
                            expected_receiver_sites=None)
        self.assertEqual(result["targets"]["forward"]["direct_bl_count"], 2)
        self.assertEqual(result["targets"]["forward"]["all_direct_bl_sites"],
                         ["0x00001000", "0x0000100c"])
        self.assertEqual(result["targets"]["backwards"]["all_direct_bl_sites"],
                         ["0x00001004"])
        self.assertFalse(result["installed_or_mutated_game"])
        self.assertFalse(result["backend_contacted"])
        self.assertFalse(result["scene_names_inferred_from_call_proximity"])
        self.assertFalse(result["playable_native_level_hydration_proven"])
        self.assertEqual(
            result["bounded_original_target_code_windows"]["forward"]["start_rva"],
            "0x00001000",
        )
        self.assertIn("bytes_hex", result["bounded_original_target_code_windows"]["backwards"])

    def test_one_pass_explicitly_collects_real_level_getter_and_candidate_screen_callers(self):
        self.assertEqual(r5.TARGETS["original_native_level_getter"], 0x00B2D224)
        self.assertEqual(r5.TARGETS["original_level_ui_setter"], 0x01020C84)
        self.assertEqual(r5.TARGETS["original_observed_member_selection_entry"], 0x011AC65C)
        self.assertEqual(r5.TARGETS["original_unproven_direct_wrapper_entry"], 0x011B9EAC)
        self.assertEqual(r5.TARGETS["candidate_global_char_iteration_b"], 0x013B8930)
        self.assertEqual(r5.EXPECTED_CALLS[0x11B9DB4], 0x11ABC4C)

    def test_one_pass_mechanically_groups_known_level_and_local_copy_calls_but_never_claims_scene(self):
        hits = {
            "original_native_level_getter": [(0x11AED30, 0), (0x11AF8D4, 0)],
            "original_level_ui_setter": [(0x11AED40, 0), (0x11AF8E4, 0)],
            "original_global_roster_getter": [(0x11B9D94, 0)],
            "original_shallow_local_vector_copy": [(0x11B9DA0, 0)],
            "original_other_local_filter": [(0x11B9DA8, 0)],
            "original_common_receiver": [(0x11B9DB4, 0)],
        }
        pairs = r5.correlate_original_callsite_proximity(hits)
        self.assertEqual(len(
            pairs["candidate_level_getter_to_ui_setter_proximity_not_proof"]), 2)
        self.assertEqual([
            p["byte_distance"] for p in
            pairs["candidate_level_getter_to_ui_setter_proximity_not_proof"]], [16, 16])
        seqs = pairs["candidate_roster_copy_filter_receiver_proximity_not_proof"]
        self.assertEqual(len(seqs), 1)
        self.assertEqual(seqs[0]["direct_receiver_bl_rva"], "0x011b9db4")
        self.assertFalse(seqs[0]["actual_screen_ownership_proven"])
        self.assertFalse(seqs[0]["original_x1_vector_lifetime_proven"])

    def test_out_of_order_or_distant_arm64_calls_are_not_false_scene_matches(self):
        hits = {
            "original_native_level_getter": [(0x1000, 0)],
            "original_level_ui_setter": [(0x1200, 0)],
            "original_global_roster_getter": [(0x3000, 0)],
            "original_shallow_local_vector_copy": [(0x2FFC, 0)],
            "original_other_local_filter": [(0x3008, 0)],
            "original_common_receiver": [(0x3010, 0)],
        }
        pairs = r5.correlate_original_callsite_proximity(hits)
        self.assertEqual(pairs["candidate_level_getter_to_ui_setter_proximity_not_proof"], [])
        self.assertEqual(pairs["candidate_roster_copy_filter_receiver_proximity_not_proof"], [])

    def test_dense_original_callsites_have_bounded_deterministic_output(self):
        dense = {
            "original_native_level_getter": [(0x1000 + 4 * i, 0) for i in range(80)],
            "original_level_ui_setter": [(0x1004 + 4 * i, 0) for i in range(80)],
            "original_global_roster_getter": [(0x3000, 0)],
            "original_shallow_local_vector_copy":
                [(0x3004 + 4 * i, 0) for i in range(8)],
            "original_other_local_filter":
                [(0x3030 + 4 * i, 0) for i in range(9)],
            "original_common_receiver":
                [(0x3070 + 4 * i, 0) for i in range(8)],
        }
        result = r5.correlate_original_callsite_proximity(dense, max_correlations=17)
        self.assertEqual(result["max_correlations_per_group"], 17)
        self.assertTrue(result["candidate_level_proximity_truncated"])
        self.assertTrue(result["candidate_roster_proximity_truncated"])
        self.assertEqual(len(
            result["candidate_level_getter_to_ui_setter_proximity_not_proof"]), 17)
        self.assertEqual(len(
            result["candidate_roster_copy_filter_receiver_proximity_not_proof"]), 17)
        self.assertEqual(result, r5.correlate_original_callsite_proximity(
            dense, max_correlations=17))
        self.assertFalse(result[
            "candidate_roster_copy_filter_receiver_proximity_not_proof"][0][
                "same_original_function_proven"])
        with self.assertRaisesRegex(r5.EvidenceStop, "maximum output"):
            r5.correlate_original_callsite_proximity(dense, max_correlations=0)

    def test_oversized_original_elf_or_apk_entry_fails_before_reading_or_hash(self):
        image = fixture()
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            elf = root / "oversized.so"
            apk = root / "oversized_arm64.apk"
            elf.write_bytes(image)
            with zipfile.ZipFile(apk, "w", compression=zipfile.ZIP_DEFLATED) as zf:
                zf.writestr("lib/arm64-v8a/libcocos2dcpp.so", image)
            with patch.object(r5, "MAX_ORIGINAL_ELF_BYTES", len(image) - 1):
                with self.assertRaisesRegex(r5.EvidenceStop, "bounded input size"):
                    r5.load_original(elf=elf, split_apk=None)
                with self.assertRaisesRegex(r5.EvidenceStop, "ZIP entry exceeds"):
                    r5.load_original(elf=None, split_apk=apk)

    def test_refuse_wrong_original_opcode_even_if_some_target_xrefs_match(self):
        image = fixture({0x1000: 0xD65F03C0})
        with self.assertRaisesRegex(r5.EvidenceStop, "pinned original BL mismatch"):
            r5.analyse(image, targets={"forward": 0x1020}, checks={0x1000: 0x1020},
                       expected_receiver_sites=None)

    def test_exact_manifest_direct_receiver_callers_must_match(self):
        data = fixture()
        with self.assertRaisesRegex(r5.EvidenceStop, "receiver.*manifest"):
            r5.analyse(data, targets={"original_common_receiver": 0x1020},
                       checks={}, expected_receiver_sites=(0x1000,))
        good = r5.analyse(data, targets={"original_common_receiver": 0x1020},
                          checks={}, expected_receiver_sites=(0x1000, 0x100c))
        self.assertEqual(good["targets"]["original_common_receiver"]["direct_bl_count"], 2)

    def test_no_full_original_elf_means_hash_failure_not_fake_evidence(self):
        with self.assertRaisesRegex(r5.EvidenceStop, "wrong original build555 ELF"):
            r5.verify_original(fixture())

    def test_reject_wrong_architecture_or_malformed_executable(self):
        with self.assertRaisesRegex(r5.EvidenceStop, "AArch64"):
            r5.executable_segments(fixture(machine=62))
        with self.assertRaisesRegex(r5.EvidenceStop, "ELF64"):
            r5.executable_segments(b"not an ELF")
        wrong = bytearray(fixture())
        struct.pack_into("<Q", wrong, 64 + 8, len(wrong) + 16)
        with self.assertRaisesRegex(r5.EvidenceStop, "span"):
            r5.executable_segments(bytes(wrong))

    def test_read_elf_or_original_apk_without_modifying_archive_or_game(self):
        image = fixture()
        expected = hashlib.sha256(image).hexdigest()
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            elf = root / "original.so"
            apk = root / "original_arm64.apk"
            elf.write_bytes(image)
            with zipfile.ZipFile(apk, "w") as zf:
                zf.writestr("lib/arm64-v8a/libcocos2dcpp.so", image)
            before = (elf.read_bytes(), apk.read_bytes())
            # TEST-ONLY pinned-hash substitution: production constant remains
            # hard-coded and CLI cannot offer any bypass argument.
            with patch.object(r5, "ORIGINAL_ELF_SHA256", expected):
                self.assertEqual(r5.load_original(elf=elf, split_apk=None), image)
                self.assertEqual(r5.load_original(elf=None, split_apk=apk), image)
            self.assertEqual(before, (elf.read_bytes(), apk.read_bytes()))

    def test_source_never_runs_app_installer_or_native_network_commands(self):
        code = SOURCE.read_text(encoding="utf8")
        for forbidden in ("subprocess", "adb.exe", "install-multiple", "Frida.attach",
                          "supabase.create", "CREATE TABLE"):
            self.assertNotIn(forbidden, code)


if __name__ == "__main__":
    unittest.main()
