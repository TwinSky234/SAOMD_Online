"""R5 original-data-only one-star Kirito catalogue extraction tests."""
import importlib.util
import json
from pathlib import Path
import unittest

SOURCE = Path(__file__).resolve().parents[1] / "tools" / "r5_original_character_reference.py"
spec = importlib.util.spec_from_file_location("r5_character_reference", SOURCE)
r5 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r5)


def stat(base=10, maximum=70, limit_break=85):
    return {"base_value": base, "max_value": maximum,
            "limit_break_max_value": limit_break}


def originals(*, rarity=1, duplicate=False, missing_attack=False):
    first = {
        "id": 11001, "rarity": rarity,
        "name": "The Swordsman", "character_name": "Kirito",
        "sprite_image": "original_1_kirito_11001",
        "typography": "SAO", "ability_board_id": 31,
        "sword_skills": [101, 102], "passive_skills": [201],
        "hp": stat(100), "mp": stat(5), "attack": stat(18),
        "defense": stat(11), "critical_chance": stat(2),
        "mental": stat(4), "accuracy": stat(5), "evasion": stat(3),
    }
    if missing_attack:
        first["attack"] = None
    items = [first, {"id": 12001, "rarity": 4, "name": "Asuna"}]
    if duplicate:
        items.append(dict(first))
    return {"items": items}


def manifest(decoded, schema):
    return [{
        "source": "character.bin",
        "status": "decoded",
        "schema": "character.schema",
        "sha256": "b" * 64,
        "schema_sha256": r5.canonical_schema_sha256(schema),
        "json_sha256": r5.decoded_json_sha256(decoded),
        "vectors": {"items": len(decoded["items"])},
    }]


def call(decoded=None, schema=None, override_manifest=None):
    data = originals() if decoded is None else decoded
    fmt = {"roottype": "root", "types": []} if schema is None else schema
    return r5.inspect_kirito(
        decoded=data, schema=fmt,
        manifest=manifest(data, fmt) if override_manifest is None else override_manifest,
        original_sha256="b" * 64
    )


class OriginalKiritoReferenceTests(unittest.TestCase):

    def test_one_star_master11001_has_separate_original_stat_base_max_limit_values(self):
        data = call()
        self.assertEqual(data["original_master_id"], 11001)
        self.assertEqual(data["original_catalogue_rarity"], 1)
        self.assertEqual(data["original_character_rows_total"], 2)
        self.assertEqual(data["original_stat_structs"]["hp"]["base_value"], 100)
        self.assertEqual(data["original_stat_structs"]["attack"]["max_value"], 70)
        self.assertEqual(data["original_ability_board_id"], 31)
        self.assertEqual(data["original_sword_skill_catalogue_ids"], [101, 102])
        self.assertFalse(data["source_stat_base_value_is_automatically_playable_level1"])
        self.assertFalse(data["level1_battle_stat_formula_verified"])
        self.assertFalse(data["backend_owner_verified_by_catalogue_data"])
        self.assertFalse(data["apk_built_or_installed"])

    def test_unowned_or_wrong_native_or_backend_item_id_is_not_catalogue_11001(self):
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "EXACTLY one"):
            r5.inspect_kirito(decoded=originals(), manifest=manifest(
                originals(), {"roottype": "root", "types": []}),
                original_sha256="b"*64, schema={"roottype": "root", "types": []},
                master_id=71)

    def test_duplicate_original_master_or_incorrect_rarity_refused(self):
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "EXACTLY one"):
            call(originals(duplicate=True))
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "not rarity1"):
            call(originals(rarity=4))

    def test_missing_original_core_stat_cannot_be_fabricated(self):
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "stat struct unavailable"):
            call(originals(missing_attack=True))

    def test_non_integer_or_unexpected_stat_struct_shape_refused(self):
        a = originals()
        a["items"][0]["hp"] = {"base_value": 123.5, "max_value": 90,
                                 "limit_break_max_value": 120}
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "malformed original stat"):
            call(a)
        b = originals()
        b["items"][0]["hp"]["unexpected_native_offset"] = 100
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "malformed original stat"):
            call(b)

    def test_source_blob_json_and_schema_hash_must_all_match_exact_converter_manifest(self):
        data=originals()
        schema={"roottype":"root","types":[]}
        m=manifest(data,schema)
        broken=[dict(m[0],sha256="0"*64)]
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "hash mismatch"):
            call(data,schema,broken)
        broken=[dict(m[0],json_sha256="0"*64)]
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "hash mismatch"):
            call(data,schema,broken)
        broken=[dict(m[0],schema_sha256="0"*64)]
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "hash mismatch"):
            call(data,schema,broken)

    def test_converter_original_vector_count_must_match(self):
        data=originals()
        schema={"roottype":"root","types":[]}
        m=manifest(data,schema)
        m[0]["vectors"]["items"] = 1000
        with self.assertRaisesRegex(r5.OriginalCatalogueStop, "vector count"):
            call(data,schema,m)

    def test_does_not_contact_backend_or_inject_native_game_code(self):
        code=SOURCE.read_text(encoding="utf8")
        for forbidden in ("requests.post", "import supabase", "Interceptor.attach",
                          "Memory.write", "install-multiple", "adb.exe",
                          "UPDATE saomd.", "CREATE TABLE"):
            self.assertNotIn(forbidden,code)


if __name__=="__main__":
    unittest.main()
