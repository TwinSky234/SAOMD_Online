"""Administration/import CLI. Never expose these commands as public HTTP routes."""
import argparse
import hashlib
import json
from pathlib import Path
import secrets
from uuid import UUID,uuid4
from psycopg.types.json import Jsonb
from .db import connect

ROOT=Path(__file__).resolve().parents[1]

def init_db():
    with connect() as db:db.execute((ROOT/'backend/schema.sql').read_text())

def create_player(name,diamonds=10000,token=None):
    token=token or secrets.token_urlsafe(32)
    if not 0<=diamonds<=1_000_000_000:raise ValueError('Invalid initial balance')
    if len(token)<32:raise ValueError('Token must be at least 32 characters')
    uid=uuid4()
    with connect() as db:
        db.execute('INSERT INTO saomd.players(id,display_name,token_sha256,diamonds) VALUES(%s,%s,%s,%s)',(uid,name,hashlib.sha256(token.encode()).hexdigest(),diamonds))
        db.execute('INSERT INTO saomd.currency_ledger(id,player_id,delta,balance_after,reason,request_key) VALUES(%s,%s,%s,%s,%s,%s)',(uuid4(),uid,diamonds,diamonds,'initial personal-use balance','initial'))
    return {'player_id':str(uid),'token':token}

def credit(uid,amount,key):
    if not 1<=amount<=1_000_000_000:raise ValueError('Credit amount out of range')
    if not 8<=len(key)<=100:raise ValueError('Use a request key of 8 to 100 characters')
    with connect() as db:
        player=db.execute('SELECT diamonds FROM saomd.players WHERE id=%s FOR UPDATE',(uid,)).fetchone()
        if not player:raise ValueError('Unknown player')
        old=db.execute('SELECT delta,balance_after FROM saomd.currency_ledger WHERE player_id=%s AND request_key=%s',(uid,'credit:'+key)).fetchone()
        if old:
            if old['delta']!=amount:raise ValueError('Request key already used for a different credit')
            return old['balance_after']
        balance=player['diamonds']+amount
        db.execute('UPDATE saomd.players SET diamonds=%s WHERE id=%s',(balance,uid))
        db.execute('INSERT INTO saomd.currency_ledger(id,player_id,delta,balance_after,reason,request_key) VALUES(%s,%s,%s,%s,%s,%s)',(uuid4(),uid,amount,balance,'personal-use credit','credit:'+key))
        return balance

def import_assets(directory,allow_incomplete=False):
    directory=Path(directory)
    manifest=json.loads((directory/'manifest.json').read_text())
    failures=[r for r in manifest if r['status']!='decoded']
    if failures and not allow_incomplete:
        raise ValueError(f'{len(failures)} assets are not decoded. Review manifest.json; use --allow-incomplete explicitly to import verified files.')
    summary={'imported':0,'unchanged':0,'records':0,'not_imported':failures}
    for entry in manifest:
        if entry['status']!='decoded':continue
        path=directory/entry['output']
        if path.parent.resolve()!=directory.resolve():raise ValueError('Output path escapes decoded directory')
        raw=path.read_bytes()
        if hashlib.sha256(raw).hexdigest()!=entry['json_sha256']:raise ValueError(f'JSON hash mismatch: {path.name}')
        schema=ROOT/'fb'/entry['schema']
        schema_hash=hashlib.sha256(json.dumps(json.loads(schema.read_text()),sort_keys=True,separators=(',',':')).encode()).hexdigest()
        if entry.get('schema_sha256',schema_hash)!=schema_hash:raise ValueError(f'Schema changed: {schema.name}; decode again')
        data=json.loads(raw)
        name=Path(entry['source']).stem
        with connect() as db:
            # Serialize an import of the same source without blocking unrelated sources.
            db.execute('SELECT pg_advisory_xact_lock(hashtext(%s))',('saomd:import:'+name,))
            previous=db.execute('SELECT * FROM saomd.asset_sources WHERE name=%s',(name,)).fetchone()
            if previous and previous['decoded_sha256']==entry['json_sha256'] and previous['schema_sha256']==schema_hash and previous['source_sha256']==entry['sha256']:
                summary['unchanged']+=1;continue
            db.execute('INSERT INTO saomd.asset_sources(name,source_sha256,schema_sha256,decoded_sha256,metadata) VALUES(%s,%s,%s,%s,%s) ON CONFLICT(name) DO UPDATE SET source_sha256=excluded.source_sha256,schema_sha256=excluded.schema_sha256,decoded_sha256=excluded.decoded_sha256,metadata=excluded.metadata,imported_at=now()',
                       (name,entry['sha256'],schema_hash,entry['json_sha256'],Jsonb(entry)))
            db.execute('DELETE FROM saomd.master_records WHERE source_name=%s',(name,))
            batch=[]
            def flush():
                if batch:
                    placeholders=','.join(['(%s,%s,%s,%s,%s)']*len(batch))
                    db.execute('INSERT INTO saomd.master_records(source_name,collection,ordinal,record_key,payload) VALUES '+placeholders,[item for row in batch for item in row])
                    batch.clear()
            for collection,value in data.items():
                values=value if isinstance(value,list) else [value]
                for index,record in enumerate(values):
                    key=None
                    if isinstance(record,dict):
                        key=next((str(record[k]) for k in ['id','quest_id','character_id','event_id'] if k in record and record[k] is not None),None)
                    batch.append((name,collection,index,key,Jsonb(record)))
                    summary['records']+=1
                    if len(batch)>=100:flush()
            flush()
            # Preserve every raw record; the last occurrence of an ID supplies its projection.
            if name=='character':
                db.execute("""INSERT INTO saomd.characters(id,name,rarity,attribute,job,sprite_image,source_name)
                    SELECT DISTINCT ON ((payload->>'id')::bigint) (payload->>'id')::bigint,
                    coalesce(payload->>'name',''),(payload->>'rarity')::integer,
                    coalesce((payload->>'attribute')::integer,0),coalesce((payload->>'job')::integer,0),payload->>'sprite_image',source_name
                    FROM saomd.master_records WHERE source_name=%s AND collection='items'
                    ORDER BY (payload->>'id')::bigint,ordinal DESC
                    ON CONFLICT(id) DO UPDATE SET name=excluded.name,rarity=excluded.rarity,attribute=excluded.attribute,
                    job=excluded.job,sprite_image=excluded.sprite_image,source_name=excluded.source_name""",(name,))
            elif name=='equipment':
                db.execute("""INSERT INTO saomd.equipment(id,name,rarity,category,image,source_name)
                    SELECT DISTINCT ON ((payload->>'id')::bigint) (payload->>'id')::bigint,
                    coalesce(payload->>'name',''),(payload->>'rarity')::integer,(payload->>'category')::integer,payload->>'image',source_name
                    FROM saomd.master_records WHERE source_name=%s AND collection='equipments'
                    ORDER BY (payload->>'id')::bigint,ordinal DESC
                    ON CONFLICT(id) DO UPDATE SET name=excluded.name,rarity=excluded.rarity,category=excluded.category,
                    image=excluded.image,source_name=excluded.source_name""",(name,))
            elif name=='quest':
                db.execute("""INSERT INTO saomd.quests(id,name,world_id,payload,source_name)
                    SELECT DISTINCT ON ((payload->>'quest_id')::bigint) (payload->>'quest_id')::bigint,
                    coalesce(payload->>'name',''),(payload->>'world_id')::bigint,payload,source_name
                    FROM saomd.master_records WHERE source_name=%s AND collection='items'
                    ORDER BY (payload->>'quest_id')::bigint,ordinal DESC
                    ON CONFLICT(id) DO UPDATE SET name=excluded.name,world_id=excluded.world_id,payload=excluded.payload,
                    source_name=excluded.source_name""",(name,))
        summary['imported']+=1
        print(f'Imported {name}',flush=True)
    return summary

def seed_personal():
    """Explicit experimental banner, not reconstructed official lottery odds."""
    with connect() as db:
        if not db.execute('SELECT 1 FROM saomd.characters WHERE rarity>=4 LIMIT 1').fetchone():raise ValueError('Import characters before seeding')
        db.execute("INSERT INTO saomd.banners(id,name,cost,rules_note) VALUES('personal-all-4plus','Personal archive scout (4+)',25,'Experimental personal pool: every imported rarity 4+ character has equal weight; independent pulls; no pity, guarantee, step-up or official rates.') ON CONFLICT(id) DO NOTHING")
        db.execute("INSERT INTO saomd.banner_pool(banner_id,character_id,weight) SELECT 'personal-all-4plus',id,1 FROM saomd.characters WHERE rarity>=4 ON CONFLICT DO NOTHING")
        db.execute("INSERT INTO saomd.ranking_events(id,name,score_cap,max_duration_ms,rules_note) VALUES('personal-freeplay','Solo practice records',1000000000,86400000,'Client-reported personal score, higher is better; equal scores use shorter duration. No original score formula or battle validation is claimed.') ON CONFLICT(id) DO NOTHING")

def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest='command',required=True)
    sub.add_parser('init-db')
    imp=sub.add_parser('import-assets');imp.add_argument('--directory',type=Path,default=ROOT/'decoded');imp.add_argument('--allow-incomplete',action='store_true')
    player=sub.add_parser('create-player');player.add_argument('--name',default='Personal player');player.add_argument('--diamonds',type=int,default=10000)
    add=sub.add_parser('credit');add.add_argument('player_id',type=UUID);add.add_argument('amount',type=int);add.add_argument('--request-key',required=True)
    sub.add_parser('seed-personal')
    a=p.parse_args()
    if a.command=='init-db':init_db();print('Schema ready')
    elif a.command=='import-assets':print(json.dumps(import_assets(a.directory,a.allow_incomplete),indent=2))
    elif a.command=='create-player':print(json.dumps(create_player(a.name,a.diamonds),indent=2))
    elif a.command=='credit':print(credit(a.player_id,a.amount,a.request_key))
    elif a.command=='seed-personal':seed_personal();print('Personal scout and solo event ready')
if __name__=='__main__':main()
