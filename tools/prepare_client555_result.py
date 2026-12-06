"""Pure identity/level preparation; no network, database, save or native calls."""
from copy import deepcopy
from backend.client555 import ContractError, draw_result, integer
from tools.reconcile_character_ids import plan


def prepare(local_capture, server_snapshot, native_response, player_id, previous=None):
    """Prepare a native character response against two authenticated snapshots.

    Caller must authenticate server responses, serialize snapshot/draw processing,
    persist the mapping before delivery, and keep the prepared response for retries.
    This preserves identity/level only, not the full native hydration state.
    """
    if (type(local_capture) is not dict or local_capture.get('version') != 1
            or local_capture.get('build') != 555 or local_capture.get('complete') is not True
            or local_capture.get('scope') != 'client-character-identities-and-levels'):
        raise ContractError('A complete runtime build-555 inventory capture is required')
    local = local_capture.get('characters')
    if type(local) is not list or not local or local_capture.get('count') != len(local):
        raise ContractError('Invalid runtime character count')
    for row in local:
        if type(row) is not dict:
            raise ContractError('Invalid runtime character')
        integer(row.get('level'), 'local level', 1, 1000)
    if (not isinstance(player_id, str) or not player_id or type(server_snapshot) is not dict
            or type(server_snapshot.get('player')) is not dict
            or server_snapshot['player'].get('id') != player_id):
        raise ContractError('Server account does not match the bridge account')
    mapping = plan(local, server_snapshot, previous)
    wallet = integer(server_snapshot['player'].get('diamonds'), 'server balance')
    if (type(native_response) is not dict or set(native_response) != {'data'}
            or type(native_response['data']) is not dict
            or set(native_response['data']) != {'items', 'remain_resource'}):
        raise ContractError('Unsupported result envelope')
    data = native_response['data']
    if integer(data['remain_resource'], 'remaining diamonds') != wallet:
        raise ContractError('Result and snapshot wallet disagree')
    items = data['items']
    if type(items) is not list or len(items) not in (1, 11):
        raise ContractError('Expected one or eleven results')
    draw_result(items, wallet)  # Validate observed native scalar fields.
    bindings = {b['server_id']: b for b in mapping['bindings']}
    owned = {r['native_id']: r for r in server_snapshot['inventory']}
    local_by_master = {r['master_character_id']: r for r in local}
    seen = set(local_by_master)
    translated = []
    for item in items:
        sid, master = item['user_data_id'], item['master_data_id']
        row = owned.get(sid)
        if row is None or row['character_id'] != master:
            raise ContractError('Result is absent from current server ownership')
        binding = bindings[sid]
        if binding['character_id'] != master:
            raise ContractError('Result conflicts with persistent identity mapping')
        if item.get('id') != sid or item.get('master_character_id') != master:
            raise ContractError('Server result identity aliases disagree')
        level = integer(item.get('level'), 'result level', 1, 1000)
        if level != integer(row.get('level'), 'snapshot level', 1, 1000):
            raise ContractError('Result and snapshot level disagree')
        if 'user_id' in item:
            raise ContractError('Server numeric owner IDs cannot be forwarded to the offline save')
        result = deepcopy(item)
        result['id'] = result['user_data_id'] = binding['client_id']
        if master in local_by_master:
            result['level'] = local_by_master[master]['level']
        result['is_new'] = master not in seen
        seen.add(master)
        translated.append(result)
    return {'mapping': mapping, 'native_response': draw_result(translated, wallet),
            'policy': 'preserve-local-character-identities-and-levels'}
