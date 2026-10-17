"""Read public build555 quest item requirements; no game/account/database writes."""
import argparse,hashlib,json
from pathlib import Path
from tools.p436_story_master_contract import FB,ASSETS

MASTER_SHA='184cc944401c825b98648190804634456c37bc99ef325a45b0fe34464f90b409'
def describe(quest_id,source=ASSETS/'quest_condition.bin'):
    data=Path(source).read_bytes()
    if hashlib.sha256(data).hexdigest()!=MASTER_SHA:raise ValueError('Unrecognized reference catalog')
    fb=FB(data)
    for row in fb.table_vector(fb.root(),0):
        if fb.scalar_u32(row,0)==quest_id:
            items=[]
            for condition in fb.table_vector(row,1):
                if fb.scalar_u8(condition,1)==15:
                    items.append({'type':15,'itemId':fb.scalar_u32(condition,2),
                                  'requiredAmount':fb.scalar_u32(condition,6)})
            return {'questId':quest_id,'referenceMasterSha256':MASTER_SHA,'entryItems':items,
                    'runtimeCatalogVerified':False,'accountQuantityRead':False}
    return {'questId':quest_id,'referenceMasterSha256':MASTER_SHA,'entryItems':[],
            'conditionRecordFound':False,'runtimeCatalogVerified':False,'accountQuantityRead':False}

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--quest',type=int,default=4750001)
    parser.add_argument('--source',type=Path,default=ASSETS/'quest_condition.bin')
    args=parser.parse_args()
    print(json.dumps(describe(args.quest,args.source),indent=2))
