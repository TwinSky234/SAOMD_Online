import pytest
from tools.scout_draw_journal import DrawJournal

def test_restart_reuses_intent_and_exact_preparation(tmp_path):
    file = tmp_path / 'journal.sqlite'
    j = DrawJournal(file)
    key = j.begin('account', 'device', 'banner', 11)
    j.record(key, 'account', 'device', 'response', {'draw_id': 'result'})
    j.record(key, 'account', 'device', 'prepared', {'mapping': {'id': 953}, 'is_new': True})
    j.close()
    j = DrawJournal(file)
    assert j.begin('account', 'device', 'banner', 11) == key
    assert j.read(key, 'account', 'device')['prepared']['is_new'] is True
    with pytest.raises(ValueError): j.record(key, 'account', 'device', 'prepared', {'is_new': False})
    j.acknowledge(key, 'account', 'device')
    assert j.begin('account', 'device', 'banner', 11) != key
    j.close()

def test_pending_conflicts_and_ownership_and_transitions(tmp_path):
    j = DrawJournal(tmp_path / 'journal.sqlite')
    key = j.begin('a', 'd', 'b', 1)
    with pytest.raises(ValueError): j.begin('a', 'd', 'b', 11)
    with pytest.raises(ValueError): j.read(key, 'other', 'd')
    with pytest.raises(ValueError): j.read(key, 'a', 'other')
    with pytest.raises(ValueError): j.acknowledge(key, 'a', 'd')
    with pytest.raises(ValueError): j.record(key, 'a', 'd', 'prepared', {})
    j.close()

def test_independent_connections_share_pending_key(tmp_path):
    path = tmp_path / 'journal.sqlite'
    first, second = DrawJournal(path), DrawJournal(path)
    assert first.begin('a','d','b',1) == second.begin('a','d','b',1)
    first.close(); second.close()


def test_request_context_survives_restart_and_is_not_replaced(tmp_path):
    path=tmp_path/'journal.sqlite'
    first={'clientId':600253,'sequence':1,'step':1,'cost':125}
    j=DrawJournal(path)
    key=j.begin('a','d','step-banner',11,first)
    j.close()
    j=DrawJournal(path)
    assert j.begin('a','d','step-banner',11,
                   {'clientId':600253,'sequence':2,'step':2,'cost':250})==key
    assert j.read(key,'a','d')['request']==first
    j.close()
