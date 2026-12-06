"""Pure identity planner for a future build-555 client bridge; never edits saves.

Inputs must be captured from the same device profile and authenticated account.
Static roster candidates are useful for simulation but are not runtime captures.
"""
from copy import deepcopy
from backend.client555 import ContractError, integer


def indexed(rows, id_key, master_key):
    if type(rows) is not list:
        raise ContractError('Expected an inventory array')
    by_id, by_master = {}, {}
    for row in rows:
        if type(row) is not dict:
            raise ContractError('Expected an inventory object')
        ident = integer(row.get(id_key), id_key, 1)
        master = integer(row.get(master_key), master_key, 1, 0xffffffff)
        if ident in by_id or master in by_master:
            raise ContractError('Ambiguous duplicate owned ID or character master')
        by_id[ident] = master
        by_master[master] = ident
    return by_id, by_master


def plan(local_characters, snapshot, previous=None):
    """Return a candidate persistent mapping, without importing any inventory.

    Local rows use id/master_character_id. Server rows use native_id/character_id.
    Persist the returned mapping atomically before using any translated results.
    Keep one mapping per device profile AND server account; serialize calls with
    draws. A full snapshot cannot detect staleness by itself (no server revision).
    The caller must not apply backend levels/copies to matching offline objects.
    """
    if (type(snapshot) is not dict or type(snapshot.get('version')) is not int
            or snapshot['version'] != 1 or snapshot.get('scope') != 'wallet-and-characters'
            or snapshot.get('complete') is not True):
        raise ContractError('A complete v1 wallet-and-characters snapshot is required')
    player = snapshot.get('player')
    if type(player) is not dict or not isinstance(player.get('id'), str) or not player['id']:
        raise ContractError('Missing server player identity')
    account = player['id']
    local_ids, local_masters = indexed(local_characters, 'id', 'master_character_id')
    server_ids, server_masters = indexed(snapshot.get('inventory'), 'native_id', 'character_id')
    bindings = []
    high_water = max(local_ids, default=0)
    if previous is not None:
        if (type(previous) is not dict or type(previous.get('version')) is not int
                or previous['version'] != 1 or previous.get('player_id') != account
                or previous.get('scope') != 'character-id-map'):
            raise ContractError('Mapping belongs to a different account or format')
        bindings = deepcopy(previous.get('bindings'))
        high_water = max(high_water, integer(previous.get('high_water'), 'high_water'))
        old_ids, old_masters = indexed(bindings, 'server_id', 'character_id')
        client_ids, _ = indexed(bindings, 'client_id', 'character_id')
        if max(client_ids, default=0) > previous['high_water']:
            raise ContractError('Mapping high-water mark is inconsistent')
        for b in bindings:
            sid, mid, cid = b['server_id'], b['character_id'], b['client_id']
            if sid in server_ids and server_ids[sid] != mid:
                raise ContractError('Server owned ID changed character')
            if mid in server_masters and server_masters[mid] != sid:
                raise ContractError('Server character changed owned ID')
            if cid in local_ids and local_ids[cid] != mid:
                raise ContractError('Persisted client ID now belongs to another character')
            if mid in local_masters and local_masters[mid] != cid:
                raise ContractError('Local character ID changed; explicit migration required')
    else:
        old_ids, old_masters, client_ids = {}, {}, {}
    for sid, mid in sorted(server_ids.items()):
        if sid in old_ids:
            continue
        cid = local_masters.get(mid)
        if cid is None:
            high_water = integer(high_water + 1, 'allocated client ID', 1)
            cid = high_water
        if cid in client_ids:
            raise ContractError('Client ID is already reserved')
        client_ids[cid] = mid
        bindings.append({'server_id': sid, 'character_id': mid, 'client_id': cid})
    # Retain absent server entries as reservations: old retry responses may still
    # reference them. This is not a list of currently owned server characters.
    return {'version': 1, 'scope': 'character-id-map', 'player_id': account,
            'high_water': high_water, 'bindings': sorted(bindings, key=lambda b: b['server_id'])}
