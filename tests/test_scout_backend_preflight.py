import json
import pytest
from tools.check_scout_backend import check, read_capture, ACCOUNT, BANNER

def inputs():
    capture = {'characters': [{'id': 1, 'master_character_id': 36011}]}
    snapshot = {'version': 1, 'scope': 'wallet-and-characters', 'complete': True,
                'player': {'id': ACCOUNT, 'diamonds': 10000}, 'inventory': []}
    banners = [{'id': BANNER, 'cost': 25, 'active': True}]
    rates = {'banner_id': BANNER, 'items': [{'character_id': 36011}, {'character_id': 99999997}]}
    return capture, snapshot, banners, rates

def test_preflight_reports_unsupported_masters_without_enabling_draws():
    result = check(*inputs())
    assert result['unverifiedLocalMasters'] == [99999997]
    assert result['backendDiamonds'] == 10000
    assert result['elevenCost'] == 275
    assert result['drawsSubmitted'] == 0
    assert result['liveClientDrawsEnabled'] is False

@pytest.mark.parametrize('case', ['account', 'price', 'pool', 'snapshot'])
def test_invalid_server_contracts_reject(case):
    capture, snapshot, banners, rates = inputs()
    if case == 'account': snapshot['player']['id'] = 'other'
    if case == 'price': banners[0]['cost'] = 30
    if case == 'pool': rates['items'] = []
    if case == 'snapshot': snapshot['complete'] = False
    with pytest.raises(ValueError): check(capture, snapshot, banners, rates)

def test_capture_requires_complete_runtime_event(tmp_path):
    path = tmp_path / 'capture.jsonl'
    row = {'event':'scout-preview-player-state', 'version':1,'build':555,'complete':True,
           'scope':'client-character-identities-and-levels','count':1,
           'characters':[{'id':1,'master_character_id':36011,'level':100}]}
    path.write_text(json.dumps(row))
    assert read_capture(path)['count'] == 1
    path.write_text(json.dumps(row)+'\n'+json.dumps(row))
    with pytest.raises(ValueError):read_capture(path)
