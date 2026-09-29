"""R5: minimal DummyDriver bootstrap + backend-authoritative replacement plan.

This is a source-only JSON transformation. Keep all 955 ORIGINAL character
masters in character.bin. Only trim character entries in infinity_used_ids:
one starter Kirito11001; preserve every non-character entry unchanged.
After account verification, use the complete server-owned inventory to plan
N native UserCharacter instances. Do not silently import 952 dummy objects.

No APK/bin patch, Android attach, native memory or backend write occurs here.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

ORIGINAL_CHARACTER_BIN_SHA256 = "9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf"
ORIGINAL_CHARACTER_JSON_SHA256 = "9af4b990cddc3d672e3345bd496aeb5b49d5e9fa8d7ec7f7d55bd0d069ea41b6"
ORIGINAL_USED_IDS_BIN_SHA256 = "8fb43e22d2f11d13733f5ef390ab7ba1a236c96f31f59cd6fd214de67db02cce"
ORIGINAL_USED_IDS_JSON_SHA256 = "26609bfec6e1bb7b7a4e085fc9e1430788ecfb5894fe54e3679a3233d3f5a6d2"
STARTER_KIRITO = 11001


class RosterStop(ValueError):
    pass


def positive(value, label, maximum=0xFFFFFFFF):
    if type(value) is not int or not 1 <= value <= maximum:
        raise RosterStop("invalid " + label)
    return value


def catalogue_by_id(original_character_rows):
    if not isinstance(original_character_rows, list):
        raise RosterStop("original complete character catalogue missing")
    result = {}
    for row in original_character_rows:
        if not isinstance(row, dict):
            raise RosterStop("invalid original character master row")
        master_id = positive(row.get("id"), "catalogue master ID")
        if master_id in result:
            raise RosterStop("duplicate original character master")
        positive(row.get("rarity"), "catalogue rarity", 6)
        result[master_id] = row
    if STARTER_KIRITO not in result or result[STARTER_KIRITO]["rarity"] != 1:
        raise RosterStop("genuine original one-star Kirito11001 missing")
    return result


def slim_dummy_seed(original_infinity_rows, original_character_rows):
    """Return a decoded-table candidate, NOT an installed or encoded FlatBuffer.

    Crucial: type!=1 entries are retained byte-for-byte at JSON-field level.
    The original DummyDriver character source contains 954 character entries,
    of which two missing masters are skipped; its observed 952 are not ownership.
    """
    masters = catalogue_by_id(original_character_rows)
    if not isinstance(original_infinity_rows, list):
        raise RosterStop("original infinity_used_ids entries missing")
    kept, starter_count, removed, original_character_count = [], 0, 0, 0
    for item in original_infinity_rows:
        if not isinstance(item, dict) or type(item.get("type")) is not int:
            raise RosterStop("malformed original infinity_used_ids entry")
        if item["type"] != 1:
            kept.append(dict(item))
            continue
        original_character_count += 1
        master_id = positive(item.get("object_id"), "dummy character master")
        if master_id == STARTER_KIRITO:
            starter_count += 1
            kept.append(dict(item))
        else:
            removed += 1
    if starter_count != 1 or removed < 1:
        raise RosterStop("expected one original Kirito and multiple dummy character entries")
    if STARTER_KIRITO not in masters:
        raise RosterStop("original starter catalogue identity mismatch")
    return {
        "scope": "r5-source-only-slim-dummy-bootstrap",
        "build": 555,
        "starter_master_character_id": STARTER_KIRITO,
        "retained_character_seed_count": 1,
        "removed_dummy_character_seed_count": removed,
        "original_character_seed_count": original_character_count,
        "modified_decoded_infinity_used_ids_candidate": {"items": kept},
        "original_character_master_catalogue_untouched": True,
        "other_infinity_used_ids_types_preserved": True,
        "original_unmodified_dummy_level_for_kirito_would_be": 70,
        "must_override_via_original_native_level_setter": {
            "dummy_construction_callsite_rva": "0x12be1f8",
            "original_native_setter_rva": "0xc6f510",
            "level_source": "fresh authenticated backend owned-profile (1 for a new account)",
            "raw_character_plus_0x70_write_allowed": False,
        },
        "native_asset_repacked": False,
        "apk_patched_or_installed": False,
        "gameplay_changed": False,
    }


def plan_backend_owned_native_roster(profile, original_character_rows):
    """Plan EXACTLY the server-owned N characters, never the offline 952.

    The caller MUST pass an already authenticated original v0.5a same-account
    profile; structural checks here are not a credential verifier.
    """
    masters = catalogue_by_id(original_character_rows)
    if not isinstance(profile, dict) or profile.get("version") != 1 or (
        profile.get("build") != 555 or profile.get("scope") != "registered-owned-profile"
        or profile.get("complete") is not True
    ):
        raise RosterStop("complete original v0.5a verified profile required")
    inventory, party = profile.get("inventory"), profile.get("party")
    if not isinstance(inventory, list) or not 1 <= len(inventory) <= 4096:
        raise RosterStop("invalid authoritative server-owned inventory")
    if not isinstance(party, list) or not 1 <= len(party) <= 3:
        raise RosterStop("invalid original server Party")
    revision = positive(profile.get("formation_revision"), "formation revision", 2**53-1)
    rows, seen_master, seen_backend = [], set(), set()
    for item in inventory:
        if not isinstance(item, dict):
            raise RosterStop("invalid owned character")
        master_id = positive(item.get("character_id"), "owned character master")
        backend_id = positive(item.get("backend_owned_id"), "backend owned ID", 0x7FFFFFFF)
        level = positive(item.get("level"), "authoritative server Level", 1000)
        rarity = positive(item.get("rarity"), "server rarity", 6)
        copies = positive(item.get("copies"), "copies", 2**53-1)
        master = masters.get(master_id)
        if master is None or master["rarity"] != rarity or (
            master_id in seen_master or backend_id in seen_backend
        ):
            raise RosterStop("unknown/duplicate owned master or original rarity disagreement")
        seen_master.add(master_id)
        seen_backend.add(backend_id)
        rows.append({
            "planned_native_owned_id": len(rows) + 1,
            "original_master_character_id": master_id,
            "backend_owned_id": backend_id,
            "authoritative_level": level,
            "rarity": rarity,
            "copies": copies,
            "original_sprite_image": master.get("sprite_image"),
            "requires_original_user_character_construction": True,
        })
    if STARTER_KIRITO not in seen_master:
        raise RosterStop("this personal-account profile has lost starter Kirito ownership")
    by_master = {r["original_master_character_id"]: r for r in rows}
    slots, party_masters, planned_party = set(), set(), []
    for item in party:
        if not isinstance(item, dict):
            raise RosterStop("malformed server Party slot")
        slot = positive(item.get("slot"), "Party slot", 3)
        master_id = positive(item.get("character_id"), "Party master")
        backend_id = positive(item.get("backend_owned_id"), "Party owned ID", 0x7FFFFFFF)
        owned = by_master.get(master_id)
        if owned is None or owned["backend_owned_id"] != backend_id or (
            slot in slots or master_id in party_masters
        ):
            raise RosterStop("unowned/duplicate/mismatched original Party character")
        slots.add(slot)
        party_masters.add(master_id)
        planned_party.append({"slot": slot, "master_character_id": master_id,
                              "backend_owned_id": backend_id})
    if 1 not in slots:
        raise RosterStop("server Party Slot1 absent")
    favorite = profile.get("favorite_character_id")
    if favorite is not None and favorite not in by_master:
        raise RosterStop("unowned favourite")
    return {
        "scope": "r5-source-only-authoritative-personal-native-roster-plan",
        "build": 555,
        "formation_revision": revision,
        "total_owned_native_models_required": len(rows),
        "original_952_dummy_characters_to_import": 0,
        "owned_characters": rows,
        "party": sorted(planned_party, key=lambda x: x["slot"]),
        "favorite_master_character_id": favorite,
        "new_account_starter_level1": len(rows) == 1 and
            rows[0]["original_master_character_id"] == STARTER_KIRITO and
            rows[0]["authoritative_level"] == 1,
        "original_character_bin_unchanged": True,
        "same_account_v05a_verifier_must_be_checked_by_caller": True,
        "original_native_user_character_factory_and_level_setter_required": True,
        "original_existing_scout_hydrator_candidate_rva": "0xc70dd4",
        "original_dummy_character_source_may_not_be_merged": True,
        "native_models_already_constructed": False,
        "native_save_modified": False,
        "backend_written": False,
        "ready_for_user_apk_install": False,
    }


def verify_decoded_source(decoded, manifest, asset, name, expected_bin_sha, expected_json_sha):
    records = [row for row in manifest if isinstance(row, dict) and row.get("source") == name + ".bin"]
    if len(records) != 1 or records[0].get("status") != "decoded" or (
        records[0].get("sha256") != expected_bin_sha or
        records[0].get("json_sha256") != expected_json_sha
    ):
        raise RosterStop("original conversion manifest mismatch: " + name)
    raw = json.dumps(decoded, ensure_ascii=False, allow_nan=False,
                     separators=(",", ":")).encode("utf-8")
    if hashlib.sha256(raw).hexdigest() != expected_json_sha or (
        hashlib.sha256(asset.read_bytes()).hexdigest() != expected_bin_sha
    ):
        raise RosterStop("original binary or decoded JSON mismatch: " + name)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--decoded", type=Path, default=Path("decoded"))
    parser.add_argument("--asset-dir", type=Path, default=Path("split_InstallTimeAssetPack/assets"))
    parser.add_argument("--output-json", required=True, type=Path)
    args = parser.parse_args(argv)
    if args.output_json.exists() or args.output_json.suffix != ".json":
        raise RosterStop("output must be a NEW JSON path; no overwrites")
    manifest = json.loads((args.decoded / "manifest.json").read_text(encoding="utf8"))
    c = json.loads((args.decoded / "character.json").read_text(encoding="utf8"))
    i = json.loads((args.decoded / "infinity_used_ids.json").read_text(encoding="utf8"))
    verify_decoded_source(c, manifest, args.asset_dir / "character.bin", "character",
                          ORIGINAL_CHARACTER_BIN_SHA256, ORIGINAL_CHARACTER_JSON_SHA256)
    verify_decoded_source(i, manifest, args.asset_dir / "infinity_used_ids.bin", "infinity_used_ids",
                          ORIGINAL_USED_IDS_BIN_SHA256, ORIGINAL_USED_IDS_JSON_SHA256)
    if len(c.get("items", [])) != 955:
        raise RosterStop("original 955-character catalogue mismatch")
    plan = slim_dummy_seed(i["items"], c["items"])
    if plan["original_character_seed_count"] != 954 or (
        plan["removed_dummy_character_seed_count"] != 953
    ):
        raise RosterStop("original 954 DummyDriver source entries drifted")
    plan["original_character_bin_sha256"] = ORIGINAL_CHARACTER_BIN_SHA256
    plan["original_infinity_used_ids_bin_sha256"] = ORIGINAL_USED_IDS_BIN_SHA256
    args.output_json.parent.mkdir(parents=True, exist_ok=True)
    args.output_json.write_text(json.dumps(plan, indent=2, ensure_ascii=False) + "\n", encoding="utf8")
    print("PASS: one original Kirito character seed; 953 unrelated DummyDriver character seeds excluded; other table entries preserved")
    print("Original 955-character catalogue UNMODIFIED; no BIN/APK/native/device/backend patch")


if __name__ == "__main__":
    try:
        main()
    except (RosterStop, OSError, ValueError, KeyError, TypeError) as exc:
        raise SystemExit("R5 slim DummyDriver STOP: " + str(exc)) from exc
