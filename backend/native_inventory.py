"""Native character result rendering on the caller's existing draw transaction.

No default enum/duplicate policy is supplied. Native item metadata must still
come from a verified profile; ownership and owned-item IDs come from the DB.
"""
from copy import deepcopy
from .client555 import ContractError, draw_result, integer


def character_renderer(metadata_for):
    """Build a renderer for draw_native555 using explicit per-result metadata.

    metadata_for(custom_item) provides item_type, animation_rarity, amount,
    total, replacement fields and is_evolution. It must not provide identity
    fields. Its exceptions abort the same wallet/inventory transaction.
    """
    if not callable(metadata_for):
        raise ContractError('An explicit native metadata policy is required')

    def render(db, user, response):
        results=response.get('results')
        if type(results) is not list or not results:
            raise ContractError('Expected custom character results')
        character_ids=[]
        for result in results:
            if type(result) is not dict:
                raise ContractError('Invalid custom result')
            character_ids.append(integer(result.get('character_id'),'character_id',1,0xffffffff))
            if type(result.get('is_new')) is not bool:
                raise ContractError('Invalid is_new value')
        rows=db.execute('''SELECT character_id,native_id FROM saomd.inventory
                           WHERE player_id=%s AND character_id=ANY(%s) FOR SHARE''',
                        (user,sorted(set(character_ids)))).fetchall()
        owned={row['character_id']:integer(row['native_id'],'native_id',1) for row in rows}
        if set(owned)!=set(character_ids):
            raise ContractError('Native result references a character not owned by this player')
        items=[]
        for result in results:
            metadata=metadata_for(deepcopy(result))
            if type(metadata) is not dict:
                raise ContractError('Native metadata must be an object')
            if {'master_data_id','user_data_id','is_new'} & set(metadata):
                raise ContractError('Native metadata cannot override authoritative identity')
            items.append(dict(metadata,master_data_id=result['character_id'],
                              user_data_id=owned[result['character_id']],is_new=result['is_new']))
        return draw_result(items,response['balance'])

    return render
