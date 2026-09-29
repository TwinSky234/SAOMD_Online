import copy
import json
from pathlib import Path

import pytest

from tools.flatbuffer import Decoder

from tools.r5_slim_dummy_roster import (
    RosterStop, STARTER_KIRITO, catalogue_by_id,
    slim_dummy_seed, plan_backend_owned_native_roster, encode_slim_infinity_ids,
)


def original_masters():
    return [
        {"id": 11001, "rarity": 1, "name": "Kirito", "sprite_image": "1_kirito_11001"},
        {"id": 12001, "rarity": 2, "name": "Asuna", "sprite_image": "2_asuna_12001"},
        {"id": 36011, "rarity": 4, "name": "Dummy", "sprite_image": "dummy"},
    ]


def original_entries():
    return [
        {"id": 1, "type": 2, "object_id": 50},
        {"id": 2, "type": 1, "object_id": 36011},
        {"id": 3, "type": 1, "object_id": STARTER_KIRITO},
        {"id": 4, "type": 1, "object_id": 12001},
        {"id": 5, "type": 9, "object_id": 66},
    ]


def profile():
    return {
        "version": 1, "build": 555, "scope": "registered-owned-profile",
        "complete": True, "formation_revision": 8,
        "inventory": [
            {"character_id": 11001, "backend_owned_id": 930, "level": 1,
             "rarity": 1, "copies": 1}
        ],
        "party": [{"slot": 1, "character_id": 11001, "backend_owned_id": 930}],
        "favorite_character_id": 11001,
    }


def test_one_kirito_bootstrap_preserves_noncharacter_table_and_originals():
    source = original_entries()
    saved = copy.deepcopy(source)
    masters = original_masters()
    result = slim_dummy_seed(source, masters)
    rows = result["modified_decoded_infinity_used_ids_candidate"]["items"]
    assert [r["object_id"] for r in rows] == [50, 11001, 66]
    assert [r for r in rows if r["type"] == 1] == [saved[2]]
    assert source == saved
    assert masters == original_masters()
    assert result["removed_dummy_character_seed_count"] == 2
    assert result["original_unmodified_dummy_level_for_kirito_would_be"] == 70
    assert result["must_override_via_original_native_level_setter"]["original_native_setter_rva"] == "0xc6f510"
    assert result["native_asset_repacked"] is False
    assert result["gameplay_changed"] is False


def test_kirito_initial_backend_roster_one_genuine_level1_no_952_import():
    result = plan_backend_owned_native_roster(profile(), original_masters())
    assert result["total_owned_native_models_required"] == 1
    assert result["original_952_dummy_characters_to_import"] == 0
    assert result["new_account_starter_level1"] is True
    assert result["owned_characters"] == [{
        "planned_native_owned_id": 1,
        "original_master_character_id": 11001,
        "backend_owned_id": 930,
        "authoritative_level": 1,
        "rarity": 1, "copies": 1,
        "original_sprite_image": "1_kirito_11001",
        "requires_original_user_character_construction": True,
    }]
    assert result["native_models_already_constructed"] is False
    assert result["ready_for_user_apk_install"] is False


def test_earned_asuna_appended_and_can_be_party_favourite_without_resetting_kirito():
    p = profile()
    p["inventory"][0]["level"] = 2  # Legitimate progression is retained.
    p["inventory"].append({
        "character_id": 12001, "backend_owned_id": 1001, "level": 1,
        "rarity": 2, "copies": 1
    })
    p["party"] = [{"slot": 1, "character_id": 12001, "backend_owned_id": 1001}]
    p["favorite_character_id"] = 12001
    p["formation_revision"] += 1
    result = plan_backend_owned_native_roster(p, original_masters())
    assert result["total_owned_native_models_required"] == 2
    assert [(r["original_master_character_id"], r["authoritative_level"])
            for r in result["owned_characters"]] == [(11001, 2), (12001, 1)]
    assert [r["planned_native_owned_id"] for r in result["owned_characters"]] == [1, 2]
    assert result["party"][0]["master_character_id"] == 12001
    assert result["favorite_master_character_id"] == 12001
    assert result["new_account_starter_level1"] is False


@pytest.mark.parametrize("change", ["not_verified", "unowned", "bad_rarity", "duplicate",
                                     "missing_starter", "invalid_party", "unowned_favourite"])
def test_never_construct_unsafe_or_unowned_native_characters(change):
    p = profile()
    if change == "not_verified":
        p["complete"] = False
    elif change == "unowned":
        p["inventory"].append({"character_id": 999999, "backend_owned_id": 999,
                               "level": 1, "rarity": 2, "copies": 1})
    elif change == "bad_rarity":
        p["inventory"][0]["rarity"] = 6
    elif change == "duplicate":
        p["inventory"].append(copy.deepcopy(p["inventory"][0]))
    elif change == "missing_starter":
        p["inventory"] = [{"character_id": 12001, "backend_owned_id": 1001,
                           "level": 1, "rarity": 2, "copies": 1}]
        p["party"] = [{"slot": 1, "character_id": 12001, "backend_owned_id": 1001}]
        p["favorite_character_id"] = None
    elif change == "invalid_party":
        p["party"][0]["backend_owned_id"] = 999
    elif change == "unowned_favourite":
        p["favorite_character_id"] = 12001
    with pytest.raises(RosterStop):
        plan_backend_owned_native_roster(p, original_masters())


def test_reject_duplicate_original_master_and_duplicate_kirito_seed():
    with pytest.raises(RosterStop):
        catalogue_by_id(original_masters() + [original_masters()[0]])
    source = original_entries()
    source.append(copy.deepcopy(source[2]))
    with pytest.raises(RosterStop):
        slim_dummy_seed(source, original_masters())


def test_reject_missing_original_kirito_seed_without_fabricating_it():
    rows = [x for x in original_entries()
            if not (x["type"] == 1 and x["object_id"] == 11001)]
    with pytest.raises(RosterStop):
        slim_dummy_seed(rows, original_masters())

def test_actual_schema_flatbuffer_encoder_roundtrips_preserved_noncharacter_rows():
    source = original_entries()
    candidate = slim_dummy_seed(source, original_masters())[
        "modified_decoded_infinity_used_ids_candidate"
    ]
    schema = json.loads(Path("fb/infinity_used_ids.schema").read_text(encoding="utf8"))
    blob = encode_slim_infinity_ids(candidate["items"])
    assert len(blob) == 24 + 32 * len(candidate["items"])
    assert Decoder(blob, schema).decode() == candidate
    assert source == original_entries()
    assert [e["object_id"] for e in Decoder(blob, schema).decode()["items"]
            if e["type"] == 1] == [11001]


@pytest.mark.parametrize("item", [
    {"id": 1, "type": 1, "object_id": 11001, "unknown": 9},
    {"id": -1, "type": 1, "object_id": 11001},
    {"id": 1, "type": 256, "object_id": 11001},
    {"id": 1, "type": True, "object_id": 11001},
])
def test_encoder_rejects_incompatible_original_schema_rows(item):
    with pytest.raises(RosterStop):
        encode_slim_infinity_ids([item])
