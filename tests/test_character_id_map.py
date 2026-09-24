from copy import deepcopy
import pytest
from backend.client555 import ContractError
from tools.reconcile_character_ids import plan


def snapshot(*pairs, player='account-a'):
    return {'version': 1, 'scope': 'wallet-and-characters', 'complete': True,
            'player': {'id': player}, 'inventory': [
                {'native_id': sid, 'character_id': mid} for sid, mid in pairs]}


LOCAL = [{'id': 1, 'master_character_id': 100}, {'id': 2, 'master_character_id': 200}]


def test_colliding_server_ids_match_master_then_allocate():
    source = snapshot((1, 200), (2, 300))
    before = deepcopy((LOCAL, source))
    result = plan(LOCAL, source)
    assert result['bindings'] == [
        {'server_id': 1, 'character_id': 200, 'client_id': 2},
        {'server_id': 2, 'character_id': 300, 'client_id': 3}]
    assert (LOCAL, source) == before
    assert plan(LOCAL, source, result) == result


def test_empty_account_preserves_local_ids_and_reserves_absent_bindings():
    first = plan(LOCAL, snapshot((1, 300)))
    empty = plan(LOCAL, snapshot(), first)
    assert empty == first
    later = plan(LOCAL, snapshot((2, 400)), empty)
    assert later['bindings'][-1]['client_id'] == 4
    assert plan(LOCAL, snapshot())['high_water'] == 2


@pytest.mark.parametrize('case', ['account', 'server_reused', 'master_rekeyed',
                                 'local_reused', 'local_rekeyed', 'duplicate_local',
                                 'duplicate_server', 'incomplete', 'overflow', 'watermark'])
def test_unsafe_merge_rejected(case):
    local = deepcopy(LOCAL)
    source = snapshot((1, 200))
    previous = plan(local, source)
    if case == 'account': source['player']['id'] = 'account-b'
    if case == 'server_reused': source = snapshot((1, 300))
    if case == 'master_rekeyed': source = snapshot((2, 200))
    if case == 'local_reused': local[1]['master_character_id'] = 999
    if case == 'local_rekeyed': local[1]['id'] = 99
    if case == 'duplicate_local': local.append({'id': 3, 'master_character_id': 200})
    if case == 'duplicate_server': source = snapshot((1, 200), (2, 200))
    if case == 'incomplete': source['complete'] = False
    if case == 'overflow':
        previous['high_water'] = 0x7fffffff
        source = snapshot((1, 200), (2, 300))
    if case == 'watermark': previous['high_water'] = 0
    with pytest.raises(ContractError): plan(local, source, previous)
