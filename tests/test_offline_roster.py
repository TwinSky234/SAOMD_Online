import pytest
from tools.build_offline_roster import reconstruct


def test_loader_order_and_missing_master_do_not_consume_owned_id():
    entries = [{'type': 2, 'object_id': 90}, {'type': 1, 'object_id': 30},
               {'type': 1, 'object_id': 999}, {'type': 1, 'object_id': 10}]
    masters = [{'id': 10, 'rarity': 1}, {'id': 30, 'rarity': 4}]
    levels = [{'rarity': 1, 'max_level': 50}, {'rarity': 4, 'max_level': 80}]
    result = reconstruct(entries, masters, levels)
    assert result['characters'] == [
        {'native_id': 1, 'character_id': 30, 'level': 100},
        {'native_id': 2, 'character_id': 10, 'level': 70}]
    assert result['skipped_missing_master_ids'] == [999]
    assert result['device_verified'] is False


@pytest.mark.parametrize('case', ['duplicate_master', 'duplicate_roster', 'missing_level', 'boolean_id'])
def test_ambiguous_roster_is_rejected(case):
    entries = [{'type': 1, 'object_id': 10}]
    masters = [{'id': 10, 'rarity': 4}]
    levels = [{'rarity': 4, 'max_level': 80}]
    if case == 'duplicate_master': masters *= 2
    if case == 'duplicate_roster': entries *= 2
    if case == 'missing_level': levels = []
    if case == 'boolean_id': entries[0]['object_id'] = True
    with pytest.raises(ValueError): reconstruct(entries, masters, levels)
