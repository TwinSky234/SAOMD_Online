from copy import deepcopy
import pytest
from backend.client555 import ContractError
from tools.prepare_client555_result import prepare


def inputs():
    local = {'version': 1, 'build': 555, 'complete': True,
             'scope': 'client-character-identities-and-levels', 'count': 2,
             'characters': [{'id': 1, 'master_character_id': 100, 'level': 100},
                            {'id': 2, 'master_character_id': 200, 'level': 80}]}
    server = {'version': 1, 'scope': 'wallet-and-characters', 'complete': True,
              'player': {'id': 'account-a', 'diamonds': 9975},
              'inventory': [{'native_id': 1, 'character_id': 200, 'level': 1},
                            {'native_id': 2, 'character_id': 300, 'level': 1}]}
    item = {'master_data_id': 200, 'user_data_id': 1, 'id': 1,
            'master_character_id': 200, 'level': 1, 'item_type': 1,
            'amount': 1, 'total': 1, 'character_replace_item_id': 0,
            'replace_item_amount': 0, 'animation_rarity': 4,
            'is_new': True, 'is_evolution': False}
    result = {'data': {'items': [item], 'remain_resource': 9975}}
    return local, server, result


def test_server_id_collision_preserves_local_identity_and_level():
    args = inputs(); before = deepcopy(args)
    out = prepare(*args, 'account-a')
    item = out['native_response']['data']['items'][0]
    assert item['id'] == item['user_data_id'] == 2
    assert item['level'] == 80 and item['is_new'] is False
    assert args == before
    assert prepare(*args, 'account-a', out['mapping']) == out


def test_eleven_repeats_allocate_one_id_and_only_first_is_new_to_device():
    local, server, response = inputs()
    item = response['data']['items'][0]
    item.update(master_data_id=300, master_character_id=300, id=2, user_data_id=2)
    response['data']['items'] = [deepcopy(item) for _ in range(11)]
    out = prepare(local, server, response, 'account-a')
    records = out['native_response']['data']['items']
    assert {r['id'] for r in records} == {3}
    assert [r['is_new'] for r in records] == [True] + [False] * 10
    assert {r['level'] for r in records} == {1}


@pytest.mark.parametrize('case', ['account', 'wallet', 'alias', 'missing', 'level', 'owner', 'duplicate', 'incomplete'])
def test_conflicts_fail_without_mutation(case):
    local, server, response = inputs()
    item = response['data']['items'][0]
    if case == 'account': server['player']['id'] = 'account-b'
    if case == 'wallet': response['data']['remain_resource'] = 1000
    if case == 'alias': item['id'] = 2
    if case == 'missing': server['inventory'] = []
    if case == 'level': item['level'] = 2
    if case == 'owner': item['user_id'] = 1
    if case == 'duplicate': local['characters'][1]['id'] = 1
    if case == 'incomplete': local['complete'] = False
    before = deepcopy((local, server, response))
    with pytest.raises(ContractError): prepare(local, server, response, 'account-a')
    assert (local, server, response) == before
