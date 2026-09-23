"""Synthetic contract tests, not official captures or Android tests."""
import pytest
from backend.client555 import BannerMapping, ContractError, DrawOption, active_list, draw_result, translate_draw


def mapping():
    return BannerMapping(123, 'test-banner', (DrawOption(71, 1, 0), DrawOption(82, 10, 0)))


def request():
    return {'master_lottery_id': 123, 'count_type': 82, 'step': 0, 'numbers': []}


def test_explicit_mapping_and_retry_identity():
    first = translate_draw(request(), mapping(), 'draw-key-0001')
    assert first == {'banner_id': 'test-banner', 'count': 10, 'request_key': 'draw-key-0001'}
    assert translate_draw(request(), mapping(), 'draw-key-0001') == first
    assert translate_draw(request(), mapping(), 'draw-key-0002') != first


@pytest.mark.parametrize('change', [
    {'count_type': 10}, {'count_type': True}, {'step': 1}, {'master_lottery_id': 124},
    {'numbers': [1]}, {'numbers': None}, {'price': 0}, {'step': -1}, {'master_lottery_id': 2**32},
])
def test_unsupported_draw_rejected(change):
    with pytest.raises(ContractError):
        translate_draw(dict(request(), **change), mapping(), 'draw-key-0001')


def test_missing_key_and_ambiguous_mapping():
    with pytest.raises(ContractError):
        translate_draw(request(), mapping(), '')
    with pytest.raises(ContractError):
        BannerMapping(123, 'test', (DrawOption(71, 1, 0), DrawOption(71, 10, 0)))


def entry():
    return {'info': {'id': 123, 'type': 99, 'name': 'Synthetic', 'description': 'Test only'},
            'price_list': [{'consume_type': 99, 'consume_master_item_id': 0,
                            'remain_limit_count': 1, 'count_type': 71, 'price': 25,
                            'bonus_item_id': 0, 'button_image_path': 'test-only.png'}]}


def test_list_structure_and_explicit_locks():
    source = [entry()]
    result = active_list(source, [6])
    source[0]['info']['name'] = 'Changed'
    assert result['lottery_list'][0]['info']['name'] == 'Synthetic'
    assert result['function_lock'] == [6]
    with pytest.raises(ContractError):
        active_list([{'id': 123}], [])
    with pytest.raises(ContractError):
        active_list([entry(), entry()], [])


def item():
    return {'master_data_id': 123, 'user_data_id': 456, 'item_type': 99,
            'character_replace_item_id': 0, 'replace_item_amount': 0,
            'amount': 1, 'total': 1, 'animation_rarity': 99,
            'is_new': True, 'is_evolution': False}


def test_native_result_ids_and_bounds():
    source = [item()]
    result = draw_result(source, 975)
    assert result == {'data': {'items': [item()], 'remain_resource': 975}}
    source[0]['user_data_id'] = 999
    assert result['data']['items'][0]['user_data_id'] == 456
    for key, value in [('user_data_id', 'a-uuid'), ('user_data_id', 2**31),
                       ('is_new', 1), ('amount', True), ('master_data_id', 2**32)]:
        bad = item(); bad[key] = value
        with pytest.raises(ContractError):
            draw_result([bad], 975)
    with pytest.raises(ContractError):
        draw_result([item()], 2**31)


def test_eleven_requires_explicit_mapping():
    profile=BannerMapping(123,'test-banner',(DrawOption(82,11,0),))
    assert translate_draw(request(),profile,'eleven-key-001')['count']==11
    for count in (0,2,9,12,True):
        with pytest.raises(ContractError):DrawOption(82,count,0)
