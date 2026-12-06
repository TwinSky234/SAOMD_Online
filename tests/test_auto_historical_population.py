import json
from pathlib import Path

from tools.auto_historical_population import derive_weight_map, missing_normal_fields


def complete_item(tmp_path):
    return {
        "file": tmp_path / "research.json",
        "family": "Example",
        "sources": ["source"],
        "family_status": "verified",
        "variant": {
            "source_target_id": 20001,
            "art_file": "20001_scout_top.png",
            "title": "Example Scout",
            "backend_banner_id": "historical-example-20001-v1",
            "playable": True,
            "pool": {
                "character_ids": [1, 2, 3, 4],
                "new_four_star_ids": [1],
                "existing_four_star_ids": [2],
                "three_star_ids": [3],
                "two_star_ids": [4],
            },
            "rates": {
                "integer_weights": {
                    "each_new_four_star": 4,
                    "each_existing_four_star": 3,
                    "each_three_star": 25,
                    "each_two_star": 71,
                }
            },
            "prices": {"single": 25, "eleven": 250},
        },
    }


def test_complete_research_has_no_missing_fields(tmp_path):
    assert missing_normal_fields(complete_item(tmp_path)) == []


def test_incomplete_research_is_reportable(tmp_path):
    item = complete_item(tmp_path)
    item["variant"]["playable"] = False
    del item["variant"]["prices"]
    missing = missing_normal_fields(item)
    assert "playable_not_verified" in missing
    assert "exact_prices" in missing


def test_weight_groups_cover_exact_pool(tmp_path):
    item = complete_item(tmp_path)
    weights = derive_weight_map(item["variant"]["pool"], item["variant"]["rates"])
    assert weights == {1: 4, 2: 3, 3: 25, 4: 71}


def test_direct_character_weights_are_supported():
    pool = {"character_ids": [10, 20]}
    rates = {"weight_by_character": {"10": 2, "20": 8}}
    assert derive_weight_map(pool, rates) == {10: 2, 20: 8}
