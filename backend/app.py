"""Authenticated personal-use API. This is NOT the original SAOMD wire protocol."""
import hashlib
import json
import secrets
from typing import Annotated, Literal
from uuid import UUID, uuid4
from fastapi import Depends, FastAPI, HTTPException, Query, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, ConfigDict, Field
from psycopg.types.json import Jsonb
from .db import connect

app=FastAPI(title='SAOMD Personal Backend',version='0.1.0',description='Custom API; original APK integration is not yet implemented.')
auth=HTTPBearer(auto_error=False)

class StrictBody(BaseModel):
    model_config=ConfigDict(extra='forbid',strict=True)

class DrawRequest(StrictBody):
    banner_id: str=Field(min_length=1,max_length=100)
    count: Literal[1,10,11]=1
    request_key: str=Field(min_length=8,max_length=100,pattern=r'^[A-Za-z0-9_-]+$')

class RunRequest(StrictBody):
    event_id: str=Field(min_length=1,max_length=100)
    request_key: str=Field(min_length=8,max_length=100,pattern=r'^[A-Za-z0-9_-]+

def player(credentials: Annotated[HTTPAuthorizationCredentials|None,Depends(auth)]):
    if not credentials or len(credentials.credentials)>256:
        raise HTTPException(401,'Bearer token required')
    digest=hashlib.sha256(credentials.credentials.encode()).hexdigest()
    with connect() as db:
        row=db.execute('SELECT id FROM saomd.players WHERE token_sha256=%s',(digest,)).fetchone()
    if not row:
        raise HTTPException(401,'Invalid token')
    return row['id']

Player=Annotated[UUID,Depends(player)]

@app.get('/health')
def health():
    with connect() as db:
        db.execute('SELECT 1 FROM saomd.players LIMIT 1')
    return {'status':'ok','client_protocol':'custom-v1'}

@app.get('/v1/me')
def me(user:Player):
    with connect() as db:
        return db.execute('SELECT id,display_name,diamonds,created_at FROM saomd.players WHERE id=%s',(user,)).fetchone()

@app.get('/v1/player-state')
def player_state(response:Response,user:Player):
    # One SELECT gives wallet and inventory the same PostgreSQL MVCC snapshot.
    # No pagination: callers must never mistake a first page for full ownership.
    with connect() as db:
        rows=db.execute('''SELECT p.id AS player_id,p.display_name,p.diamonds,
                               i.character_id,i.native_id,i.copies,i.level
                        FROM saomd.players p LEFT JOIN saomd.inventory i ON i.player_id=p.id
                        WHERE p.id=%s ORDER BY i.native_id''',(user,)).fetchall()
    if not rows:raise HTTPException(404,'Player not found')
    first=rows[0]
    response.headers['Cache-Control']='no-store'
    return {'version':1,'scope':'wallet-and-characters','complete':True,
            'player':{'id':first['player_id'],'display_name':first['display_name'],'diamonds':first['diamonds']},
            'inventory':[{k:row[k] for k in ('character_id','native_id','copies','level')}
                         for row in rows if row['native_id'] is not None]}


@app.post('/v1/player-state/merge-local')
def merge_local_inventory(body:LocalInventoryMergeRequest,user:Player):
    if body.count!=len(body.characters) or not body.characters or len(body.characters)>4096:
        raise HTTPException(422,'Invalid runtime character count')
    local_ids=[row.id for row in body.characters]
    masters=[row.master_character_id for row in body.characters]
    levels=[row.level for row in body.characters]
    if len(set(local_ids))!=len(local_ids) or len(set(masters))!=len(masters):
        raise HTTPException(422,'Duplicate local owned ID or character master')
    with connect() as db:
        db.execute('SELECT id FROM saomd.players WHERE id=%s FOR UPDATE',(user,))
        known={row['id'] for row in db.execute(
            'SELECT id FROM saomd.characters WHERE id=ANY(%s::bigint[])',(masters,)).fetchall()}
        if known!=set(masters):
            raise HTTPException(422,'Unknown character master in local inventory')
        before=db.execute('SELECT count(*) AS n FROM saomd.inventory WHERE player_id=%s',(user,)).fetchone()['n']
        db.execute('''INSERT INTO saomd.inventory(player_id,character_id,copies,level)
                      SELECT %s,incoming.character_id,1,incoming.level
                      FROM unnest(%s::bigint[],%s::integer[]) AS incoming(character_id,level)
                      ON CONFLICT(player_id,character_id) DO UPDATE
                      SET level=GREATEST(saomd.inventory.level,excluded.level)''',
                   (user,masters,levels))
        after=db.execute('SELECT count(*) AS n FROM saomd.inventory WHERE player_id=%s',(user,)).fetchone()['n']
    return {'version':1,'scope':'server-character-baseline-merge','complete':True,
            'capture_count':body.count,'added':after-before,'inventory_count':after,
            'copies_policy':'preserve-existing-or-one','level_policy':'maximum-existing-or-local'}

@app.get('/v1/catalog/characters')
def characters(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT * FROM saomd.characters ORDER BY id LIMIT %s OFFSET %s',(limit,offset)).fetchall()

@app.get('/v1/catalog/equipment')
def equipment(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT * FROM saomd.equipment ORDER BY id LIMIT %s OFFSET %s',(limit,offset)).fetchall()

@app.get('/v1/catalog/quests')
def quests(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT id,name,world_id FROM saomd.quests ORDER BY id LIMIT %s OFFSET %s',(limit,offset)).fetchall()

@app.get('/v1/catalog/sources')
def sources(user:Player):
    with connect() as db:
        return db.execute('SELECT * FROM saomd.asset_sources ORDER BY name').fetchall()

@app.get('/v1/catalog/{source}/records')
def records(source:str,user:Player,limit:int=Query(20,ge=1,le=50),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT collection,ordinal,record_key,payload FROM saomd.master_records WHERE source_name=%s ORDER BY collection,ordinal LIMIT %s OFFSET %s',(source,limit,offset)).fetchall()

@app.get('/v1/banners')
def banners(user:Player):
    with connect() as db:
        return db.execute('SELECT * FROM saomd.banners WHERE active AND (starts_at IS NULL OR starts_at<=now()) AND (ends_at IS NULL OR ends_at>now()) ORDER BY id').fetchall()

@app.get('/v1/banners/{banner_id}/rates')
def rates(banner_id:str,user:Player):
    with connect() as db:
        rows=db.execute('SELECT p.character_id,c.name,c.rarity,p.weight FROM saomd.banner_pool p JOIN saomd.characters c ON c.id=p.character_id WHERE p.banner_id=%s ORDER BY p.character_id',(banner_id,)).fetchall()
    if not rows:raise HTTPException(404,'No pool for this banner')
    total=sum(r['weight'] for r in rows)
    return {'banner_id':banner_id,'total_weight':total,'items':[dict(r,probability=r['weight']/total) for r in rows]}

def choose(pool):
    ticket=secrets.randbelow(sum(r['weight'] for r in pool))
    for row in pool:
        ticket-=row['weight']
        if ticket<0:return row
    raise RuntimeError('Invalid pool')

@app.post('/v1/gacha/draw')
def draw(body:DrawRequest,user:Player):
    return execute_draw(body,user)


def draw_native555(body,user,mapping,request_key,renderer):
    """Internal only: caller must authenticate user and supply a verified profile.

    renderer(db, user, custom_response) must allocate native IDs and validate
    its response on this SAME transaction connection. No HTTP route is enabled.
    """
    from .client555 import translate_draw
    custom=DrawRequest(**translate_draw(body,mapping,request_key))
    # Freeze the original request before executing code supplied by the adapter.
    native_request=json.loads(json.dumps(body,allow_nan=False))
    return execute_draw(custom,user,native_request=native_request,renderer=renderer)


def execute_draw(body,user,*,native_request=None,renderer=None):
    native=native_request is not None
    if native != (renderer is not None) or (native and not callable(renderer)):
        raise ValueError('Native draws require both their original request and renderer')
    # ':' is disallowed in public DrawRequest keys, keeping protocol retries separate.
    request_key=('build555:'+body.request_key) if native else body.request_key
    with connect() as db:
        wallet=db.execute('SELECT diamonds FROM saomd.players WHERE id=%s FOR UPDATE',(user,)).fetchone()
        if not wallet:raise HTTPException(404,'Player not found')
        old=db.execute('SELECT banner_id,pull_count,response FROM saomd.draws WHERE player_id=%s AND request_key=%s',(user,request_key)).fetchone()
        if old:
            if old['banner_id']!=body.banner_id or old['pull_count']!=body.count:
                raise HTTPException(409,'Request key already used with different draw parameters')
            if native:
                stored=old['response'].get('native_build555')
                if not isinstance(stored,dict) or stored.get('request')!=native_request:
                    raise HTTPException(409,'Request key already used with different native parameters')
                return stored['response']
            return old['response']
        banner=db.execute('SELECT * FROM saomd.banners WHERE id=%s AND active AND (starts_at IS NULL OR starts_at<=now()) AND (ends_at IS NULL OR ends_at>now()) FOR SHARE',(body.banner_id,)).fetchone()
        if not banner:raise HTTPException(404,'Banner is not available')
        if banner.get('step_rules') is not None:raise HTTPException(409,'Step-up requires the hosted step-up API')
        pool=db.execute('SELECT p.character_id,p.weight,c.name,c.rarity FROM saomd.banner_pool p JOIN saomd.characters c ON c.id=p.character_id WHERE banner_id=%s ORDER BY character_id FOR SHARE OF p',(body.banner_id,)).fetchall()
        if not pool:raise HTTPException(409,'Banner pool is empty')
        cost=banner['cost']*body.count
        if wallet['diamonds']<cost:raise HTTPException(409,'Not enough personal-use diamonds')
        result=[]
        for _ in range(body.count):
            selected=choose(pool)
            owned=db.execute('INSERT INTO saomd.inventory(player_id,character_id,copies) VALUES(%s,%s,1) ON CONFLICT(player_id,character_id) DO UPDATE SET copies=saomd.inventory.copies+1 RETURNING copies',(user,selected['character_id'])).fetchone()
            result.append({'character_id':selected['character_id'],'name':selected['name'],'rarity':selected['rarity'],'copies':owned['copies'],'is_new':owned['copies']==1})
        balance=wallet['diamonds']-cost
        draw_id=uuid4()
        response={'draw_id':str(draw_id),'banner_id':body.banner_id,'cost':cost,'balance':balance,'results':result}
        db.execute('UPDATE saomd.players SET diamonds=%s WHERE id=%s',(balance,user))
        if native:
            # Rendering and strict JSON serialization happen BEFORE committing.
            # Any exception rolls back the wallet, inventory and renderer's writes.
            native_response=renderer(db,user,json.loads(json.dumps(response)))
            if type(native_response) is not dict:
                raise ValueError('Native renderer must return a JSON object')
            native_response=json.loads(json.dumps(native_response,allow_nan=False))
            response['native_build555']={'request':native_request,'response':native_response}
        db.execute('INSERT INTO saomd.draws(id,player_id,request_key,banner_id,pull_count,cost,response) VALUES(%s,%s,%s,%s,%s,%s,%s)',(draw_id,user,request_key,body.banner_id,body.count,cost,Jsonb(response)))
        db.execute('INSERT INTO saomd.currency_ledger(id,player_id,delta,balance_after,reason,request_key) VALUES(%s,%s,%s,%s,%s,%s)',(uuid4(),user,-cost,balance,'gacha:'+body.banner_id,'draw:'+request_key))
        return native_response if native else response

@app.get('/v1/inventory')
def inventory(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT i.character_id,c.name,c.rarity,i.copies,i.level FROM saomd.inventory i JOIN saomd.characters c ON c.id=i.character_id WHERE player_id=%s ORDER BY i.character_id LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()

@app.get('/v1/gacha/history')
def history(user:Player,limit:int=Query(20,ge=1,le=100),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT id,created_at,response FROM saomd.draws WHERE player_id=%s ORDER BY created_at DESC,id DESC LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()

@app.get('/v1/gacha/history/{draw_id}')
def draw_detail(draw_id:UUID,user:Player):
    with connect() as db:
        row=db.execute('SELECT id,created_at,response FROM saomd.draws WHERE id=%s AND player_id=%s',(draw_id,user)).fetchone()
        if not row:raise HTTPException(404,'Draw not found')
        return row

@app.get('/v1/wallet/ledger')
def ledger(user:Player,limit:int=Query(50,ge=1,le=100),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT id,delta,balance_after,reason,created_at FROM saomd.currency_ledger WHERE player_id=%s ORDER BY created_at DESC,id DESC LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()

@app.get('/v1/ranking/events')
def events(user:Player):
    with connect() as db:return db.execute('SELECT * FROM saomd.ranking_events WHERE active ORDER BY id').fetchall()

@app.post('/v1/ranking/runs')
def submit_run(body:RunRequest,user:Player):
    with connect() as db:
        db.execute('SELECT id FROM saomd.players WHERE id=%s FOR UPDATE',(user,))
        old=db.execute('SELECT * FROM saomd.ranking_runs WHERE player_id=%s AND request_key=%s',(user,body.request_key)).fetchone()
        if old:
            if any(old[k]!=getattr(body,k) for k in ['event_id','score','duration_ms','quest_id']):raise HTTPException(409,'Request key already used with different run parameters')
            return old
        event=db.execute('SELECT * FROM saomd.ranking_events WHERE id=%s AND active FOR SHARE',(body.event_id,)).fetchone()
        if not event:raise HTTPException(404,'Ranking event is not available')
        if body.score>event['score_cap'] or body.duration_ms>event['max_duration_ms']:raise HTTPException(422,'Run exceeds personal event limits')
        if body.quest_id is not None and not db.execute('SELECT id FROM saomd.quests WHERE id=%s',(body.quest_id,)).fetchone():raise HTTPException(422,'Unknown quest')
        run_id=uuid4()
        row=db.execute('INSERT INTO saomd.ranking_runs(id,player_id,event_id,request_key,score,duration_ms,quest_id) VALUES(%s,%s,%s,%s,%s,%s,%s) RETURNING *',(run_id,user,body.event_id,body.request_key,body.score,body.duration_ms,body.quest_id)).fetchone()
        if body.quest_id is not None:
            db.execute('INSERT INTO saomd.quest_progress(player_id,quest_id,clear_count,best_duration_ms,last_run_id) VALUES(%s,%s,1,%s,%s) ON CONFLICT(player_id,quest_id) DO UPDATE SET clear_count=saomd.quest_progress.clear_count+1,best_duration_ms=LEAST(saomd.quest_progress.best_duration_ms,excluded.best_duration_ms),last_run_id=excluded.last_run_id',(user,body.quest_id,body.duration_ms,run_id))
        return row

@app.get('/v1/ranking/{event_id}/leaderboard')
def leaderboard(event_id:str,user:Player):
    # Solo mode: only this player's best run, never another player's records.
    with connect() as db:
        rows=db.execute('SELECT id,score,duration_ms,quest_id,created_at FROM saomd.ranking_runs WHERE event_id=%s AND player_id=%s ORDER BY score DESC,duration_ms,created_at,id LIMIT 1',(event_id,user)).fetchall()
        return [dict(row,rank=1) for row in rows]

@app.get('/v1/ranking/runs')
def runs(user:Player,limit:int=Query(50,ge=1,le=100),offset:int=Query(0,ge=0)):
    with connect() as db:return db.execute('SELECT * FROM saomd.ranking_runs WHERE player_id=%s ORDER BY created_at DESC,id DESC LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()

@app.get('/v1/ranking/runs/{run_id}')
def run_detail(run_id:UUID,user:Player):
    with connect() as db:
        row=db.execute('SELECT * FROM saomd.ranking_runs WHERE id=%s AND player_id=%s',(run_id,user)).fetchone()
        if not row:raise HTTPException(404,'Run not found')
        return row

@app.get('/v1/progress')
def progress(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:return db.execute('SELECT * FROM saomd.quest_progress WHERE player_id=%s ORDER BY quest_id LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()
)
    score: int=Field(ge=0,le=1_000_000_000)
    duration_ms: int=Field(gt=0,le=86_400_000)
    quest_id: int | None=Field(default=None,gt=0,le=4294967295)

class LocalCharacter(StrictBody):
    id: int=Field(gt=0,le=2_147_483_647)
    master_character_id: int=Field(gt=0,le=4_294_967_295)
    level: int=Field(gt=0,le=1000)

class LocalInventoryMergeRequest(StrictBody):
    version: Literal[1]
    build: Literal[555]
    scope: Literal['client-character-identities-and-levels']
    complete: Literal[True]
    count: int=Field(gt=0,le=4096)
    characters: list[LocalCharacter]


def player(credentials: Annotated[HTTPAuthorizationCredentials|None,Depends(auth)]):
    if not credentials or len(credentials.credentials)>256:
        raise HTTPException(401,'Bearer token required')
    digest=hashlib.sha256(credentials.credentials.encode()).hexdigest()
    with connect() as db:
        row=db.execute('SELECT id FROM saomd.players WHERE token_sha256=%s',(digest,)).fetchone()
    if not row:
        raise HTTPException(401,'Invalid token')
    return row['id']

Player=Annotated[UUID,Depends(player)]

@app.get('/health')
def health():
    with connect() as db:
        db.execute('SELECT 1 FROM saomd.players LIMIT 1')
    return {'status':'ok','client_protocol':'custom-v1'}

@app.get('/v1/me')
def me(user:Player):
    with connect() as db:
        return db.execute('SELECT id,display_name,diamonds,created_at FROM saomd.players WHERE id=%s',(user,)).fetchone()

@app.get('/v1/player-state')
def player_state(response:Response,user:Player):
    # One SELECT gives wallet and inventory the same PostgreSQL MVCC snapshot.
    # No pagination: callers must never mistake a first page for full ownership.
    with connect() as db:
        rows=db.execute('''SELECT p.id AS player_id,p.display_name,p.diamonds,
                               i.character_id,i.native_id,i.copies,i.level
                        FROM saomd.players p LEFT JOIN saomd.inventory i ON i.player_id=p.id
                        WHERE p.id=%s ORDER BY i.native_id''',(user,)).fetchall()
    if not rows:raise HTTPException(404,'Player not found')
    first=rows[0]
    response.headers['Cache-Control']='no-store'
    return {'version':1,'scope':'wallet-and-characters','complete':True,
            'player':{'id':first['player_id'],'display_name':first['display_name'],'diamonds':first['diamonds']},
            'inventory':[{k:row[k] for k in ('character_id','native_id','copies','level')}
                         for row in rows if row['native_id'] is not None]}


@app.get('/v1/catalog/characters')
def characters(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT * FROM saomd.characters ORDER BY id LIMIT %s OFFSET %s',(limit,offset)).fetchall()

@app.get('/v1/catalog/equipment')
def equipment(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT * FROM saomd.equipment ORDER BY id LIMIT %s OFFSET %s',(limit,offset)).fetchall()

@app.get('/v1/catalog/quests')
def quests(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT id,name,world_id FROM saomd.quests ORDER BY id LIMIT %s OFFSET %s',(limit,offset)).fetchall()

@app.get('/v1/catalog/sources')
def sources(user:Player):
    with connect() as db:
        return db.execute('SELECT * FROM saomd.asset_sources ORDER BY name').fetchall()

@app.get('/v1/catalog/{source}/records')
def records(source:str,user:Player,limit:int=Query(20,ge=1,le=50),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT collection,ordinal,record_key,payload FROM saomd.master_records WHERE source_name=%s ORDER BY collection,ordinal LIMIT %s OFFSET %s',(source,limit,offset)).fetchall()

@app.get('/v1/banners')
def banners(user:Player):
    with connect() as db:
        return db.execute('SELECT * FROM saomd.banners WHERE active AND (starts_at IS NULL OR starts_at<=now()) AND (ends_at IS NULL OR ends_at>now()) ORDER BY id').fetchall()

@app.get('/v1/banners/{banner_id}/rates')
def rates(banner_id:str,user:Player):
    with connect() as db:
        rows=db.execute('SELECT p.character_id,c.name,c.rarity,p.weight FROM saomd.banner_pool p JOIN saomd.characters c ON c.id=p.character_id WHERE p.banner_id=%s ORDER BY p.character_id',(banner_id,)).fetchall()
    if not rows:raise HTTPException(404,'No pool for this banner')
    total=sum(r['weight'] for r in rows)
    return {'banner_id':banner_id,'total_weight':total,'items':[dict(r,probability=r['weight']/total) for r in rows]}

def choose(pool):
    ticket=secrets.randbelow(sum(r['weight'] for r in pool))
    for row in pool:
        ticket-=row['weight']
        if ticket<0:return row
    raise RuntimeError('Invalid pool')

@app.post('/v1/gacha/draw')
def draw(body:DrawRequest,user:Player):
    return execute_draw(body,user)


def draw_native555(body,user,mapping,request_key,renderer):
    """Internal only: caller must authenticate user and supply a verified profile.

    renderer(db, user, custom_response) must allocate native IDs and validate
    its response on this SAME transaction connection. No HTTP route is enabled.
    """
    from .client555 import translate_draw
    custom=DrawRequest(**translate_draw(body,mapping,request_key))
    # Freeze the original request before executing code supplied by the adapter.
    native_request=json.loads(json.dumps(body,allow_nan=False))
    return execute_draw(custom,user,native_request=native_request,renderer=renderer)


def execute_draw(body,user,*,native_request=None,renderer=None):
    native=native_request is not None
    if native != (renderer is not None) or (native and not callable(renderer)):
        raise ValueError('Native draws require both their original request and renderer')
    # ':' is disallowed in public DrawRequest keys, keeping protocol retries separate.
    request_key=('build555:'+body.request_key) if native else body.request_key
    with connect() as db:
        wallet=db.execute('SELECT diamonds FROM saomd.players WHERE id=%s FOR UPDATE',(user,)).fetchone()
        if not wallet:raise HTTPException(404,'Player not found')
        old=db.execute('SELECT banner_id,pull_count,response FROM saomd.draws WHERE player_id=%s AND request_key=%s',(user,request_key)).fetchone()
        if old:
            if old['banner_id']!=body.banner_id or old['pull_count']!=body.count:
                raise HTTPException(409,'Request key already used with different draw parameters')
            if native:
                stored=old['response'].get('native_build555')
                if not isinstance(stored,dict) or stored.get('request')!=native_request:
                    raise HTTPException(409,'Request key already used with different native parameters')
                return stored['response']
            return old['response']
        banner=db.execute('SELECT * FROM saomd.banners WHERE id=%s AND active AND (starts_at IS NULL OR starts_at<=now()) AND (ends_at IS NULL OR ends_at>now()) FOR SHARE',(body.banner_id,)).fetchone()
        if not banner:raise HTTPException(404,'Banner is not available')
        if banner.get('step_rules') is not None:raise HTTPException(409,'Step-up requires the hosted step-up API')
        pool=db.execute('SELECT p.character_id,p.weight,c.name,c.rarity FROM saomd.banner_pool p JOIN saomd.characters c ON c.id=p.character_id WHERE banner_id=%s ORDER BY character_id FOR SHARE OF p',(body.banner_id,)).fetchall()
        if not pool:raise HTTPException(409,'Banner pool is empty')
        cost=banner['cost']*body.count
        if wallet['diamonds']<cost:raise HTTPException(409,'Not enough personal-use diamonds')
        result=[]
        for _ in range(body.count):
            selected=choose(pool)
            owned=db.execute('INSERT INTO saomd.inventory(player_id,character_id,copies) VALUES(%s,%s,1) ON CONFLICT(player_id,character_id) DO UPDATE SET copies=saomd.inventory.copies+1 RETURNING copies',(user,selected['character_id'])).fetchone()
            result.append({'character_id':selected['character_id'],'name':selected['name'],'rarity':selected['rarity'],'copies':owned['copies'],'is_new':owned['copies']==1})
        balance=wallet['diamonds']-cost
        draw_id=uuid4()
        response={'draw_id':str(draw_id),'banner_id':body.banner_id,'cost':cost,'balance':balance,'results':result}
        db.execute('UPDATE saomd.players SET diamonds=%s WHERE id=%s',(balance,user))
        if native:
            # Rendering and strict JSON serialization happen BEFORE committing.
            # Any exception rolls back the wallet, inventory and renderer's writes.
            native_response=renderer(db,user,json.loads(json.dumps(response)))
            if type(native_response) is not dict:
                raise ValueError('Native renderer must return a JSON object')
            native_response=json.loads(json.dumps(native_response,allow_nan=False))
            response['native_build555']={'request':native_request,'response':native_response}
        db.execute('INSERT INTO saomd.draws(id,player_id,request_key,banner_id,pull_count,cost,response) VALUES(%s,%s,%s,%s,%s,%s,%s)',(draw_id,user,request_key,body.banner_id,body.count,cost,Jsonb(response)))
        db.execute('INSERT INTO saomd.currency_ledger(id,player_id,delta,balance_after,reason,request_key) VALUES(%s,%s,%s,%s,%s,%s)',(uuid4(),user,-cost,balance,'gacha:'+body.banner_id,'draw:'+request_key))
        return native_response if native else response

@app.get('/v1/inventory')
def inventory(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT i.character_id,c.name,c.rarity,i.copies,i.level FROM saomd.inventory i JOIN saomd.characters c ON c.id=i.character_id WHERE player_id=%s ORDER BY i.character_id LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()

@app.get('/v1/gacha/history')
def history(user:Player,limit:int=Query(20,ge=1,le=100),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT id,created_at,response FROM saomd.draws WHERE player_id=%s ORDER BY created_at DESC,id DESC LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()

@app.get('/v1/gacha/history/{draw_id}')
def draw_detail(draw_id:UUID,user:Player):
    with connect() as db:
        row=db.execute('SELECT id,created_at,response FROM saomd.draws WHERE id=%s AND player_id=%s',(draw_id,user)).fetchone()
        if not row:raise HTTPException(404,'Draw not found')
        return row

@app.get('/v1/wallet/ledger')
def ledger(user:Player,limit:int=Query(50,ge=1,le=100),offset:int=Query(0,ge=0)):
    with connect() as db:
        return db.execute('SELECT id,delta,balance_after,reason,created_at FROM saomd.currency_ledger WHERE player_id=%s ORDER BY created_at DESC,id DESC LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()

@app.get('/v1/ranking/events')
def events(user:Player):
    with connect() as db:return db.execute('SELECT * FROM saomd.ranking_events WHERE active ORDER BY id').fetchall()

@app.post('/v1/ranking/runs')
def submit_run(body:RunRequest,user:Player):
    with connect() as db:
        db.execute('SELECT id FROM saomd.players WHERE id=%s FOR UPDATE',(user,))
        old=db.execute('SELECT * FROM saomd.ranking_runs WHERE player_id=%s AND request_key=%s',(user,body.request_key)).fetchone()
        if old:
            if any(old[k]!=getattr(body,k) for k in ['event_id','score','duration_ms','quest_id']):raise HTTPException(409,'Request key already used with different run parameters')
            return old
        event=db.execute('SELECT * FROM saomd.ranking_events WHERE id=%s AND active FOR SHARE',(body.event_id,)).fetchone()
        if not event:raise HTTPException(404,'Ranking event is not available')
        if body.score>event['score_cap'] or body.duration_ms>event['max_duration_ms']:raise HTTPException(422,'Run exceeds personal event limits')
        if body.quest_id is not None and not db.execute('SELECT id FROM saomd.quests WHERE id=%s',(body.quest_id,)).fetchone():raise HTTPException(422,'Unknown quest')
        run_id=uuid4()
        row=db.execute('INSERT INTO saomd.ranking_runs(id,player_id,event_id,request_key,score,duration_ms,quest_id) VALUES(%s,%s,%s,%s,%s,%s,%s) RETURNING *',(run_id,user,body.event_id,body.request_key,body.score,body.duration_ms,body.quest_id)).fetchone()
        if body.quest_id is not None:
            db.execute('INSERT INTO saomd.quest_progress(player_id,quest_id,clear_count,best_duration_ms,last_run_id) VALUES(%s,%s,1,%s,%s) ON CONFLICT(player_id,quest_id) DO UPDATE SET clear_count=saomd.quest_progress.clear_count+1,best_duration_ms=LEAST(saomd.quest_progress.best_duration_ms,excluded.best_duration_ms),last_run_id=excluded.last_run_id',(user,body.quest_id,body.duration_ms,run_id))
        return row

@app.get('/v1/ranking/{event_id}/leaderboard')
def leaderboard(event_id:str,user:Player):
    # Solo mode: only this player's best run, never another player's records.
    with connect() as db:
        rows=db.execute('SELECT id,score,duration_ms,quest_id,created_at FROM saomd.ranking_runs WHERE event_id=%s AND player_id=%s ORDER BY score DESC,duration_ms,created_at,id LIMIT 1',(event_id,user)).fetchall()
        return [dict(row,rank=1) for row in rows]

@app.get('/v1/ranking/runs')
def runs(user:Player,limit:int=Query(50,ge=1,le=100),offset:int=Query(0,ge=0)):
    with connect() as db:return db.execute('SELECT * FROM saomd.ranking_runs WHERE player_id=%s ORDER BY created_at DESC,id DESC LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()

@app.get('/v1/ranking/runs/{run_id}')
def run_detail(run_id:UUID,user:Player):
    with connect() as db:
        row=db.execute('SELECT * FROM saomd.ranking_runs WHERE id=%s AND player_id=%s',(run_id,user)).fetchone()
        if not row:raise HTTPException(404,'Run not found')
        return row

@app.get('/v1/progress')
def progress(user:Player,limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    with connect() as db:return db.execute('SELECT * FROM saomd.quest_progress WHERE player_id=%s ORDER BY quest_id LIMIT %s OFFSET %s',(user,limit,offset)).fetchall()
