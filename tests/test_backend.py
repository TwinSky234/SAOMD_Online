import concurrent.futures
import json
import os
from pathlib import Path
import uuid
import pytest
from fastapi.testclient import TestClient
import httpx
from psycopg.types.json import Jsonb
from backend.app import app
from backend.db import connect
from backend.manage import create_player,credit,init_db,import_assets


def make_client(token=None):
    headers={'Authorization':'Bearer '+token} if token else {}
    if os.environ.get('EDGE_BASE_URL'):
        return httpx.Client(base_url=os.environ['EDGE_BASE_URL'],headers=headers,timeout=30)
    return TestClient(app,headers=headers)

@pytest.fixture()
def setup(monkeypatch):
    url=os.environ.get('TEST_DATABASE_URL')
    if not url:pytest.skip('Set TEST_DATABASE_URL to a disposable PostgreSQL database')
    if os.environ.get('ALLOW_TEST_DB_RESET')!='1':pytest.fail('Tests reset the saomd schema: set ALLOW_TEST_DB_RESET=1 for a disposable DB only')
    monkeypatch.setenv('DATABASE_URL',url)
    init_db()
    with connect() as db:
        db.execute('TRUNCATE saomd.asset_sources,saomd.players,saomd.banners,saomd.ranking_events CASCADE')
        db.execute("INSERT INTO saomd.asset_sources VALUES('test','a','b','c','{}',now())")
        db.execute("INSERT INTO saomd.characters(id,name,rarity,source_name) VALUES(1,'Kirito',4,'test'),(2,'Asuna',4,'test')")
        db.execute("INSERT INTO saomd.quests(id,name,source_name,payload) VALUES(1,'Test quest','test','{}')")
        db.execute("INSERT INTO saomd.banners(id,name,cost,rules_note) VALUES('test','Test scout',25,'Test only')")
        db.execute("INSERT INTO saomd.banner_pool VALUES('test',1,1),('test',2,1)")
        db.execute("INSERT INTO saomd.ranking_events(id,name,score_cap,max_duration_ms,rules_note) VALUES('solo','Test event',1000,100000,'Test only')")
    p=create_player('Tester',500)
    client=make_client(p['token'])
    return client,p

def request(count=10,key='draw-00001'):
    return {'banner_id':'test','count':count,'request_key':key}

def test_auth_and_input_validation(setup):
    c,p=setup
    assert make_client().get('/v1/me').status_code==401
    assert c.get('/v1/me',headers={'Authorization':'Bearer wrong'}).status_code==401
    assert c.post('/v1/gacha/draw',json=request(count=9)).status_code==422
    assert c.post('/v1/gacha/draw',json=dict(request(),cost=0)).status_code==422
    assert c.get('/v1/catalog/characters?limit=10000').status_code==422

@pytest.mark.skipif(not bool(os.environ.get('EDGE_BASE_URL')),
    reason='Default-first Scout catalogue is served by the hosted Edge API')
def test_registered_default_scout_updates_inside_game_and_stale_menu_never_charges(setup):
    client,player=setup
    # Disposable PostgreSQL only. The simple backend/schema.sql lacks the
    # separate hosted registration trigger; set its code explicitly for the
    # Edge auth gate and create a manual original starter as test fixture.
    with connect() as db:
        db.execute("""INSERT INTO saomd.characters(id,name,rarity,source_name)
                    VALUES(11001,'Starter Kirito',1,'test'),
                          (12001,'Example pull',4,'test')""")
        db.execute("""UPDATE saomd.players SET player_code=%s WHERE id=%s""",
                   ('SAO-'+'A'*20,player['player_id']))
        db.execute("""INSERT INTO saomd.inventory(player_id,character_id,copies,level)
                    VALUES(%s,11001,1,1)""",(player['player_id'],))
        db.execute("""INSERT INTO saomd.banners(id,name,cost,rules_note,provenance)
                    VALUES('personal-client555','Default Character Scout',25,'Default test','personal')""")
        db.execute("""INSERT INTO saomd.banner_pool(banner_id,character_id,weight)
                    VALUES('personal-client555',12001,1)""")
        db.execute("""INSERT INTO saomd.registered_scout_rollout(player_id,enabled,max_count)
                    VALUES(%s,false,1)""",(player['player_id'],))
    first=client.get('/v1/scout/catalog')
    assert first.status_code==200,first.text
    catalog=first.json()
    assert catalog['scope']=='registered-live-scout-catalog'
    assert catalog['refresh']=='on-every-scout-open'
    assert catalog['defaultBannerId']=='personal-client555'
    assert catalog['banners'][0]['clientId']==555001
    assert catalog['banners'][0]['displayOrder']==0
    assert catalog['drawsEnabled'] is False
    assert catalog['banners'][0]['drawsEnabled'] is False
    assert catalog['banners'][0]['prices']==[{'count':1,'cost':25},{'count':11,'cost':275}]
    digest=catalog['catalogDigest']
    assert len(digest)==64
    assert client.get('/v1/me').json()['diamonds']==500
    assert client.get('/v1/gacha/history').json()==[]
    # Before the first Android read-only preview is signed off, even an
    # explicit native-looking POST with a VALID catalogue quote cannot debit.
    preview_only=client.post('/v1/gacha/draw',json={
      'banner_id':'personal-client555','count':1,
      'request_key':'scout-preview-only-001',
      'expected_catalog_digest':digest
    })
    assert preview_only.status_code==409,preview_only.text
    assert client.get('/v1/me').json()['diamonds']==500
    assert client.get('/v1/gacha/history').json()==[]
    # Admin changes banner data in Supabase: NEXT in-game Scout open observes
    # it automatically without an APK or native-data/save change.
    with connect() as db:
        db.execute("""UPDATE saomd.banners
                    SET name='Updated Default Scout',cost=20,
                        registered_live_draw_enabled=true
                    WHERE id='personal-client555'""")
        db.execute("""UPDATE saomd.registered_scout_rollout
                    SET enabled=true,max_count=1,updated_at=now()
                    WHERE player_id=%s""",(player['player_id'],))
        db.execute("""UPDATE saomd.banner_pool SET weight=5
                    WHERE banner_id='personal-client555' AND character_id=12001""")
    refreshed=client.get('/v1/scout/catalog')
    assert refreshed.status_code==200,refreshed.text
    latest=refreshed.json()
    assert latest['catalogDigest']!=digest
    assert latest['drawsEnabled'] is True
    assert latest['pilotMaxCount']==1
    assert latest['banners'][0]['drawsEnabled'] is True
    assert latest['banners'][0]['name']=='Updated Default Scout'
    assert latest['banners'][0]['prices']==[{'count':1,'cost':20},{'count':11,'cost':220}]
    assert latest['pool']==[{'characterId':12001,'weight':5,'rarity':4}]
    # A confirmed but stale Scout is rejected INSIDE the draw transaction,
    # before any debit, draw history or new owner.
    body={'banner_id':'personal-client555','count':1,
          'request_key':'scout-stale-quote-001',
          'expected_catalog_digest':digest}
    failed=client.post('/v1/gacha/draw',json=body)
    assert failed.status_code==409,failed.text
    assert client.get('/v1/me').json()['diamonds']==500
    assert client.get('/v1/gacha/history').json()==[]
    assert len(client.get('/v1/inventory').json())==1
    # First live rollout is single-only even though the original 11x button
    # remains visible for later M8-R6 validation. Server rejects it pre-write.
    eleven=dict(body,count=11,request_key='scout-pilot-eleven-blocked',
                expected_catalog_digest=latest['catalogDigest'])
    blocked=client.post('/v1/gacha/draw',json=eleven)
    assert blocked.status_code==409,blocked.text
    assert client.get('/v1/me').json()['diamonds']==500
    assert client.get('/v1/gacha/history').json()==[]
    # Explicitly confirmed current quote commits ONCE, returns exact receipt.
    current=dict(body,request_key='scout-new-quote-001',
                 expected_catalog_digest=latest['catalogDigest'])
    accepted=client.post('/v1/gacha/draw',json=current)
    assert accepted.status_code==200,accepted.text
    result=accepted.json()
    assert result['cost']==20 and result['balance']==480
    assert result['expected_catalog_digest']==latest['catalogDigest']
    assert result['results'][0]['character_id']==12001
    assert len(client.get('/v1/inventory').json())==2
    assert client.post('/v1/gacha/draw',json=current).json()==result
    # A different revision under the SAME key can never silently debit again.
    assert client.post('/v1/gacha/draw',json=dict(current,
                 expected_catalog_digest=digest)).status_code==409
    assert len(client.get('/v1/gacha/history').json())==1
    assert client.get('/v1/me').json()['diamonds']==480


def test_draw_persistence_and_idempotency(setup):
    c,p=setup
    first=c.post('/v1/gacha/draw',json=request());assert first.status_code==200,first.text
    response=first.json();assert len(response['results'])==10 and response['balance']==250
    assert c.post('/v1/gacha/draw',json=request()).json()==response
    assert c.post('/v1/gacha/draw',json=request(count=1)).status_code==409
    assert sum(r['copies'] for r in c.get('/v1/inventory').json())==10
    assert len(c.get('/v1/gacha/history').json())==1
    assert c.get('/v1/gacha/history/'+response['draw_id']).json()['response']==response
    assert len(c.get('/v1/wallet/ledger').json())==2
    with make_client(p['token']) as reopened:
        assert reopened.get('/v1/me').json()['diamonds']==250

def test_no_overspend_and_rollback(setup):
    c,p=setup
    for i in range(2):assert c.post('/v1/gacha/draw',json=request(key=f'draw-{i:05d}')).status_code==200
    assert c.post('/v1/gacha/draw',json=request(key='draw-00003')).status_code==409
    assert c.get('/v1/me').json()['diamonds']==0
    assert sum(r['copies'] for r in c.get('/v1/inventory').json())==20
    assert len(c.get('/v1/gacha/history').json())==2

@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Python failure injection is covered by the Python API suite')
def test_transaction_rolls_back_on_internal_failure(setup,monkeypatch):
    c,p=setup
    import backend.app as api
    original=api.choose
    calls=0
    def failing(pool):
        nonlocal calls
        calls+=1
        if calls==2:raise RuntimeError('Simulated failure after inventory write')
        return original(pool)
    monkeypatch.setattr(api,'choose',failing)
    with pytest.raises(RuntimeError):c.post('/v1/gacha/draw',json=request())
    assert c.get('/v1/inventory').json()==[]
    assert c.get('/v1/me').json()['diamonds']==500
    assert c.get('/v1/gacha/history').json()==[]

@pytest.mark.skipif(os.environ.get('TEST_PGLITE')=='1',reason='PGlite has one PostgreSQL connection; concurrency requires native PostgreSQL in CI')
def test_concurrent_retry_charged_once(setup):
    c,p=setup
    def call(_):
        with make_client(p['token']) as other:
            response=other.post('/v1/gacha/draw',json=request());assert response.status_code==200,response.text
            return response.json()
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:results=list(pool.map(call,range(4)))
    assert all(r==results[0] for r in results)
    assert c.get('/v1/me').json()['diamonds']==250
    assert sum(r['copies'] for r in c.get('/v1/inventory').json())==10

@pytest.mark.skipif(os.environ.get('TEST_PGLITE')=='1',reason='PGlite has one PostgreSQL connection; concurrency requires native PostgreSQL in CI')
def test_concurrent_different_draws_no_overspend(setup):
    c,p=setup
    def call(i):
        with make_client(p['token']) as other:
            return other.post('/v1/gacha/draw',json=request(key=f'unique-{i:05d}')).status_code
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:results=list(pool.map(call,range(4)))
    assert sorted(results)==[200,200,409,409]
    assert c.get('/v1/me').json()['diamonds']==0

def test_disabled_banner_and_empty_pool(setup):
    c,p=setup
    with connect() as db:db.execute("UPDATE saomd.banners SET active=false WHERE id='test'")
    assert c.post('/v1/gacha/draw',json=request()).status_code==404
    with connect() as db:
        db.execute("UPDATE saomd.banners SET active=true WHERE id='test'")
        db.execute('DELETE FROM saomd.banner_pool')
    assert c.post('/v1/gacha/draw',json=request()).status_code==409
    assert c.get('/v1/me').json()['diamonds']==500

def test_ranking_history_best_and_quest_progress(setup):
    c,p=setup
    run={'event_id':'solo','request_key':'run-00001','score':500,'duration_ms':5000,'quest_id':1}
    first=c.post('/v1/ranking/runs',json=run);assert first.status_code==200,first.text
    assert c.post('/v1/ranking/runs',json=run).json()==first.json()
    assert c.post('/v1/ranking/runs',json=dict(run,score=400)).status_code==409
    second=c.post('/v1/ranking/runs',json=dict(run,request_key='run-00002',duration_ms=4000)).json()
    c.post('/v1/ranking/runs',json=dict(run,request_key='run-00003',score=100,duration_ms=1000))
    assert c.get('/v1/ranking/solo/leaderboard').json()[0]['id']==second['id']
    assert len(c.get('/v1/ranking/runs').json())==3
    progress=c.get('/v1/progress').json()[0]
    assert progress['clear_count']==3 and progress['best_duration_ms']==1000
    assert c.get('/v1/ranking/runs/'+first.json()['id']).status_code==200
    assert c.post('/v1/ranking/runs',json=dict(run,request_key='run-00004',score=1001)).status_code==422
    assert c.post('/v1/ranking/runs',json=dict(run,request_key='run-00005',quest_id=9999)).status_code==422

def test_other_player_cannot_access_history(setup):
    c,p=setup
    draw=c.post('/v1/gacha/draw',json=request()).json()
    run=c.post('/v1/ranking/runs',json={'event_id':'solo','request_key':'run-00001','score':1,'duration_ms':100}).json()
    other=create_player('Other',1)
    with make_client(other['token']) as second:
        assert second.get('/v1/gacha/history/'+draw['draw_id']).status_code==404
        assert second.get('/v1/ranking/runs/'+run['id']).status_code==404
        assert second.get('/v1/ranking/solo/leaderboard').json()==[]
        assert second.get('/v1/inventory').json()==[]

def test_credit_idempotency(setup):
    c,p=setup
    assert credit(p['player_id'],100,'credit-001')==600
    assert credit(p['player_id'],100,'credit-001')==600
    with pytest.raises(ValueError):credit(p['player_id'],200,'credit-001')
    assert c.get('/v1/me').json()['diamonds']==600

def test_schema_private_and_rls(setup):
    with connect() as db:
        rows=db.execute("SELECT relname,relrowsecurity FROM pg_class JOIN pg_namespace n ON n.oid=relnamespace WHERE n.nspname='saomd' AND relkind='r'").fetchall()
        assert len(rows)>=10 and all(r['relrowsecurity'] for r in rows)
        db.execute('CREATE ROLE saomd_test_anon NOLOGIN') if not db.execute("SELECT 1 FROM pg_roles WHERE rolname='saomd_test_anon'").fetchone() else None
        assert db.execute("SELECT has_schema_privilege('saomd_test_anon','saomd','USAGE') AS allowed").fetchone()['allowed'] is False

def test_import_hash_and_idempotency(setup,tmp_path):
    import hashlib
    root=Path(__file__).resolve().parents[1]
    payload={'items':[{'id':7,'rarity':4,'name':'Imported'}]}
    raw=json.dumps(payload).encode();(tmp_path/'character.json').write_bytes(raw)
    entry={'source':'character.bin','schema':'character.schema','sha256':'a'*64,'json_sha256':hashlib.sha256(raw).hexdigest(),'output':'character.json','status':'decoded'}
    (tmp_path/'manifest.json').write_text(json.dumps([entry]))
    assert import_assets(tmp_path)['imported']==1
    assert import_assets(tmp_path)['unchanged']==1
    with connect() as db:assert db.execute('SELECT name FROM saomd.characters WHERE id=7').fetchone()['name']=='Imported'
    (tmp_path/'character.json').write_text('{}')
    with pytest.raises(ValueError,match='hash mismatch'):import_assets(tmp_path)

def test_incomplete_import_requires_explicit_flag(setup,tmp_path):
    (tmp_path/'manifest.json').write_text('[{"status":"missing_schema","source":"unknown.bin"}]')
    with pytest.raises(ValueError,match='not decoded'):import_assets(tmp_path)
    assert len(import_assets(tmp_path,True)['not_imported'])==1


def native_mapping():
    from backend.client555 import BannerMapping,DrawOption
    # Synthetic enum values: not an original-game profile.
    return BannerMapping(123,'test',(DrawOption(82,10,0),DrawOption(82,10,1)))


def native_request(step=0):
    return {'master_lottery_id':123,'count_type':82,'step':step,'numbers':[]}


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Internal Python adapter is not exposed by Edge')
@pytest.mark.parametrize('failure',['exception','nan','nonobject'])
def test_native_renderer_failure_rolls_back_entire_draw(setup,failure):
    from backend.app import draw_native555
    c,p=setup
    def renderer(db,user,result):
        # Prove invocation happens after provisional wallet/inventory writes.
        assert db.execute('SELECT diamonds FROM saomd.players WHERE id=%s',(user,)).fetchone()['diamonds']==250
        assert db.execute('SELECT sum(copies) AS n FROM saomd.inventory WHERE player_id=%s',(user,)).fetchone()['n']==10
        db.execute("UPDATE saomd.players SET display_name='must roll back' WHERE id=%s",(user,))
        if failure=='exception':raise RuntimeError('Conversion failed')
        return {'bad':float('nan')} if failure=='nan' else []
    with pytest.raises((RuntimeError,ValueError)):
        draw_native555(native_request(),uuid.UUID(p['player_id']),native_mapping(),'native-key-001',renderer)
    assert c.get('/v1/me').json()['diamonds']==500
    assert c.get('/v1/me').json()['display_name']=='Tester'
    assert c.get('/v1/inventory').json()==[]
    assert c.get('/v1/gacha/history').json()==[]
    assert len(c.get('/v1/wallet/ledger').json())==1


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Internal Python adapter is not exposed by Edge')
def test_native_retry_uses_saved_response_and_rejects_changed_step(setup):
    from fastapi import HTTPException
    from backend.app import draw_native555
    c,p=setup;user=uuid.UUID(p['player_id'])
    calls=[]
    def renderer(db,user,result):
        calls.append(1)
        return {'data':{'synthetic_test':True,'remain_resource':result['balance']}}
    result=draw_native555(native_request(),user,native_mapping(),'native-key-002',renderer)
    def must_not_render(*args):raise AssertionError('Retry must not re-render')
    assert draw_native555(native_request(),user,native_mapping(),'native-key-002',must_not_render)==result
    assert len(calls)==1
    with pytest.raises(HTTPException) as caught:
        draw_native555(native_request(step=1),user,native_mapping(),'native-key-002',must_not_render)
    assert caught.value.status_code==409
    assert c.get('/v1/me').json()['diamonds']==250
    history=c.get('/v1/gacha/history').json()
    assert len(history)==1
    assert history[0]['response']['native_build555']['response']==result
    # Identical user key in custom-v1 belongs to a separate protocol namespace.
    custom=c.post('/v1/gacha/draw',json=request(count=1,key='native-key-002'))
    assert custom.status_code==200 and custom.json()['balance']==225
    assert 'native_build555' not in custom.json()


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Internal Python adapter is not exposed by Edge')
def test_concurrent_native_retry_commits_once(setup):
    from backend.app import draw_native555
    c,p=setup;user=uuid.UUID(p['player_id'])
    def renderer(db,user,result):return {'data':{'synthetic_test':True,'balance':result['balance']}}
    def perform(_):return draw_native555(native_request(),user,native_mapping(),'native-key-003',renderer)
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        a,b=list(pool.map(perform,range(2)))
    assert a==b
    assert c.get('/v1/me').json()['diamonds']==250
    assert sum(r['copies'] for r in c.get('/v1/inventory').json())==10
    assert len(c.get('/v1/gacha/history').json())==1


def synthetic_character_metadata(result):
    # Test policy only; these enum values and duplicate rules are not verified.
    return {'item_type':99,'animation_rarity':99,'character_replace_item_id':0,
            'replace_item_amount':0,'amount':1,'total':result['copies'],'is_evolution':False}


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Internal Python native renderer')
def test_native_owned_ids_stable_across_duplicates_retries_and_players(setup,monkeypatch):
    import backend.app as api
    from backend.client555 import BannerMapping,DrawOption
    from backend.native_inventory import character_renderer
    c,p=setup;user=uuid.UUID(p['player_id'])
    monkeypatch.setattr(api,'choose',lambda pool:pool[0])
    mapping=BannerMapping(123,'test',(DrawOption(71,1,0),))
    body={'master_lottery_id':123,'count_type':71,'step':0,'numbers':[]}
    render=character_renderer(synthetic_character_metadata)
    a=api.draw_native555(body,user,mapping,'owned-id-001',render)
    with connect() as db:
        db.execute('UPDATE saomd.inventory SET level=7 WHERE player_id=%s',(user,))
    b=api.draw_native555(body,user,mapping,'owned-id-002',render)
    first=a['data']['items'][0];second=b['data']['items'][0]
    assert first['user_data_id']==second['user_data_id']
    assert 0<first['user_data_id']<2**31
    assert first['is_new'] is True and second['is_new'] is False
    assert second['total']==2
    assert first['level']==1 and second['level']==7
    for item in (first,second):
        assert item['id']==item['user_data_id']
        assert item['master_character_id']==item['master_data_id']
        assert 'user_id' not in item
    assert api.draw_native555(body,user,mapping,'owned-id-001',render)==a
    assert api.draw_native555(body,user,mapping,'owned-id-002',render)==b
    other=create_player('Other owner',500)
    third=api.draw_native555(body,uuid.UUID(other['player_id']),mapping,'owned-id-001',render)
    assert third['data']['items'][0]['master_data_id']==first['master_data_id']
    assert third['data']['items'][0]['user_data_id']!=first['user_data_id']
    assert c.get('/v1/me').json()['diamonds']==450
    assert sum(r['copies'] for r in c.get('/v1/inventory').json())==2


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Internal Python native renderer')
def test_native_renderer_cannot_use_another_players_inventory(setup):
    from backend.native_inventory import character_renderer
    from backend.client555 import ContractError
    c,p=setup
    c.post('/v1/gacha/draw',json=request(count=1))
    character=c.get('/v1/inventory').json()[0]['character_id']
    other=create_player('No inventory',500)
    forged={'balance':475,'results':[{'character_id':character,'is_new':False,'copies':1}]}
    with connect() as db,pytest.raises(ContractError,match='not owned'):
        character_renderer(synthetic_character_metadata)(db,uuid.UUID(other['player_id']),forged)


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Internal Python native renderer')
@pytest.mark.parametrize('field',['user_data_id','master_data_id','id','master_character_id','user_id','level','is_new'])
def test_native_metadata_identity_override_rolls_back(setup,field):
    from backend.app import draw_native555
    from backend.native_inventory import character_renderer
    from backend.client555 import ContractError
    c,p=setup
    def bad_metadata(result):return dict(synthetic_character_metadata(result),**{field:12345})
    with pytest.raises(ContractError,match='override'):
        draw_native555(native_request(),uuid.UUID(p['player_id']),native_mapping(),
                       'owned-id-bad',character_renderer(bad_metadata))
    assert c.get('/v1/me').json()['diamonds']==500
    assert c.get('/v1/inventory').json()==[]
    assert c.get('/v1/gacha/history').json()==[]


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Disposable database migration test')
def test_native_id_migration_backfills_and_is_repeatable(setup):
    c,p=setup
    root=Path(__file__).resolve().parents[1]
    migration=next((root/'supabase/migrations').glob('*_native_inventory_ids.sql')).read_text()
    with connect() as db:
        db.execute('INSERT INTO saomd.inventory(player_id,character_id,copies) VALUES(%s,1,3),(%s,2,4)',(p['player_id'],p['player_id']))
        # Simulate the pre-migration shape in this disposable test database only.
        db.execute('ALTER TABLE saomd.inventory DROP COLUMN native_id')
        db.execute(migration)
        before=db.execute('SELECT character_id,copies,native_id FROM saomd.inventory ORDER BY character_id').fetchall()
        assert [r['copies'] for r in before]==[3,4]
        assert len({r['native_id'] for r in before})==2
        assert all(0<r['native_id']<2**31 for r in before)
        db.execute(migration)
        after=db.execute('SELECT character_id,copies,native_id FROM saomd.inventory ORDER BY character_id').fetchall()
        assert before==after
        identity=db.execute("SELECT identity_generation FROM information_schema.columns WHERE table_schema='saomd' AND table_name='inventory' AND column_name='native_id'").fetchone()
        assert identity['identity_generation']=='ALWAYS'


def test_eleven_draw_persistence_retry_and_insufficient_balance(setup):
    c,p=setup
    first=c.post('/v1/gacha/draw',json=request(count=11,key='eleven-0001'))
    assert first.status_code==200,first.text
    result=first.json()
    assert len(result['results'])==11
    assert result['cost']==275 and result['balance']==225
    assert c.post('/v1/gacha/draw',json=request(count=11,key='eleven-0001')).json()==result
    assert c.post('/v1/gacha/draw',json=request(count=10,key='eleven-0001')).status_code==409
    assert c.post('/v1/gacha/draw',json=request(count=11,key='eleven-0002')).status_code==409
    assert sum(i['copies'] for i in c.get('/v1/inventory').json())==11
    assert c.get('/v1/me').json()['diamonds']==225
    assert len(c.get('/v1/gacha/history').json())==1
    with connect() as db:
        saved=db.execute('SELECT pull_count,cost FROM saomd.draws WHERE player_id=%s',(p['player_id'],)).fetchone()
        assert saved=={'pull_count':11,'cost':275}


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Internal Python native adapter')
def test_eleven_native_draw_renders_all_items(setup):
    from backend.app import draw_native555
    from backend.client555 import BannerMapping,DrawOption
    from backend.native_inventory import character_renderer
    c,p=setup
    # Explicit synthetic profile: no live banner or official duplicate policy.
    mapping=BannerMapping(123,'test',(DrawOption(82,11,0),))
    result=draw_native555(native_request(),uuid.UUID(p['player_id']),mapping,
                         'native-eleven-001',character_renderer(synthetic_character_metadata))
    assert len(result['data']['items'])==11
    assert result['data']['remain_resource']==225
    assert all(i['user_data_id']>0 for i in result['data']['items'])
    assert sum(i['copies'] for i in c.get('/v1/inventory').json())==11


@pytest.mark.skipif(bool(os.environ.get('EDGE_BASE_URL')),reason='Disposable database migration test')
def test_eleven_migration_preserves_previous_draws(setup):
    c,p=setup
    previous=c.post('/v1/gacha/draw',json=request(count=10)).json()
    root=Path(__file__).resolve().parents[1]
    migration=next((root/'supabase/migrations').glob('*_eleven_pull_scout.sql')).read_text()
    with connect() as db:
        db.execute('ALTER TABLE saomd.draws DROP CONSTRAINT draws_pull_count_check')
        db.execute('ALTER TABLE saomd.draws ADD CONSTRAINT draws_pull_count_check CHECK(pull_count IN (1,10))')
        db.execute(migration)
        db.execute(migration)
    assert c.post('/v1/gacha/draw',json=request(count=10)).json()==previous
    credit(p['player_id'],500,'eleven-credit')
    assert c.post('/v1/gacha/draw',json=request(count=11,key='migrated-eleven')).status_code==200
    with connect() as db:
        from psycopg.errors import CheckViolation
        with pytest.raises(CheckViolation),db.transaction():
            db.execute('UPDATE saomd.draws SET pull_count=12 WHERE player_id=%s',(p['player_id'],))


def test_player_state_reconnect_and_isolation(setup):
    c,p=setup
    assert make_client().get('/v1/player-state').status_code==401
    empty=c.get('/v1/player-state')
    assert empty.status_code==200 and empty.headers['cache-control']=='no-store'
    assert empty.json()=={'version':1,'scope':'wallet-and-characters','complete':True,
                          'player':{'id':p['player_id'],'display_name':'Tester','diamonds':500},'inventory':[]}
    draw=c.post('/v1/gacha/draw',json=request(count=11)).json()
    before=c.get('/v1/player-state').json()
    with make_client(p['token']) as reopened:
        assert reopened.get('/v1/player-state').json()==before
    assert before['player']['diamonds']==draw['balance']==225
    assert sum(i['copies'] for i in before['inventory'])==11
    assert all(set(i)=={'character_id','native_id','copies','level'} for i in before['inventory'])
    assert all(i['native_id']>0 for i in before['inventory'])
    other=create_player('Other snapshot owner',7)
    with make_client(other['token']) as second:
        isolated=second.get('/v1/player-state',params={'player_id':p['player_id']}).json()
        assert isolated['inventory']==[] and isolated['player']['id']==other['player_id']
        assert isolated['player']['diamonds']==7
    # Repeated snapshots neither debit nor duplicate anything.
    assert c.get('/v1/player-state').json()==before
    assert len(c.get('/v1/gacha/history').json())==1
    assert len(c.get('/v1/wallet/ledger').json())==2


def test_player_state_does_not_truncate_inventory(setup):
    c,p=setup
    with connect() as db:
        db.execute("INSERT INTO saomd.characters(id,name,rarity,source_name) SELECT n,'Snapshot test',4,'test' FROM generate_series(3,203) n")
        db.execute('INSERT INTO saomd.inventory(player_id,character_id,copies,level) SELECT %s,n,2,5 FROM generate_series(3,203) n',(p['player_id'],))
    state=c.get('/v1/player-state').json()
    assert state['complete'] is True and len(state['inventory'])==201
    assert {i['character_id'] for i in state['inventory']}==set(range(3,204))
    assert [i['native_id'] for i in state['inventory']]==sorted(i['native_id'] for i in state['inventory'])
    assert all(i['copies']==2 and i['level']==5 for i in state['inventory'])
    assert c.get('/v1/player-state').json()==state


@pytest.mark.parametrize('commit',[True,False])
def test_player_state_sees_only_committed_wallet_and_inventory(setup,commit):
    c,p=setup
    before=c.get('/v1/player-state').json()
    with connect() as db:
        # Hold provisional changes on a different connection during the GET.
        db.execute('UPDATE saomd.players SET diamonds=475 WHERE id=%s',(p['player_id'],))
        db.execute('INSERT INTO saomd.inventory(player_id,character_id,copies) VALUES(%s,1,1)',(p['player_id'],))
        assert c.get('/v1/player-state').json()==before
        if not commit:db.rollback()
    after=c.get('/v1/player-state').json()
    if commit:
        assert after['player']['diamonds']==475
        assert len(after['inventory'])==1 and after['inventory'][0]['copies']==1
    else:assert after==before


def local_merge(*rows):
    return {'version':1,'build':555,'scope':'client-character-identities-and-levels',
            'complete':True,'count':len(rows),'characters':[
                {'id':local_id,'master_character_id':master,'level':level}
                for local_id,master,level in rows]}


def test_local_inventory_merge_is_idempotent_and_preserves_draw_bookkeeping(setup):
    c,p=setup
    baseline=local_merge((7,1,100),(8,2,80))
    first=c.post('/v1/player-state/merge-local',json=baseline)
    assert first.status_code==200,first.text
    assert first.json()['added']==2 and first.json()['inventory_count']==2
    state=c.get('/v1/player-state').json()
    assert {r['character_id']:r['level'] for r in state['inventory']}=={1:100,2:80}
    draw=c.post('/v1/gacha/draw',json=request(count=1,key='after-sync-001'))
    assert draw.status_code==200,draw.text
    assert draw.json()['results'][0]['is_new'] is False
    copies_before={r['character_id']:r['copies'] for r in c.get('/v1/player-state').json()['inventory']}
    repeat=c.post('/v1/player-state/merge-local',json=baseline)
    assert repeat.status_code==200 and repeat.json()['added']==0
    copies_after={r['character_id']:r['copies'] for r in c.get('/v1/player-state').json()['inventory']}
    assert copies_after==copies_before
    lower=c.post('/v1/player-state/merge-local',json=local_merge((7,1,1),(8,2,1)))
    assert lower.status_code==200
    assert {r['character_id']:r['level'] for r in c.get('/v1/player-state').json()['inventory']}=={1:100,2:80}
    bad=local_merge((7,999999,100))
    assert c.post('/v1/player-state/merge-local',json=bad).status_code==422
    duplicate=local_merge((7,1,100),(7,2,80))
    assert c.post('/v1/player-state/merge-local',json=duplicate).status_code==422


@pytest.mark.skipif(not bool(os.environ.get('EDGE_BASE_URL')),reason='Hosted historical quote contract')
def test_hosted_historical_normal_quote_and_exact_cost(setup):
    c,p=setup
    rules={'revision':7,'provenance':'historical_verified','sources':['synthetic hosted test only'],
           'options':[{'count':1,'cost':17},{'count':11,'cost':123}]}
    with connect() as db:
        db.execute('''INSERT INTO saomd.banners
          (id,name,cost,rules_note,provenance,historical_source_id,historical_art_file,draw_options)
          VALUES('hist-test','Historical test',0,'synthetic','historical_verified',20011,
                 '20011_scout_top.png',%s)''',(Jsonb(rules),))
        db.execute("INSERT INTO saomd.banner_pool VALUES('hist-test',1,9),('hist-test',2,1)")
    capabilities=c.get('/v1/historical-banners')
    assert capabilities.status_code==200,capabilities.text
    assert capabilities.json()==[]
    draw={'banner_id':'hist-test','count':11,'request_key':'hist-draw-001',
          'rules_revision':7,'expected_cost':123}
    assert c.post('/v1/gacha/draw',json=draw).status_code==404
    with connect() as db:
        db.execute("""update saomd.banners
          set starts_at=now()-interval '1 hour',ends_at=now()+interval '1 hour'
          where id='hist-test'""")
    capabilities=c.get('/v1/historical-banners')
    assert capabilities.status_code==200,capabilities.text
    cap=capabilities.json()[0]
    assert cap['id']=='hist-test' and cap['client_playable'] is True
    assert cap['source_target_id']==20011 and cap['art_file']=='20011_scout_top.png'
    assert cap['revision']==7 and cap['options']==rules['options']
    assert cap['release_window']['starts_at']<cap['release_window']['ends_at']
    first=c.post('/v1/gacha/draw',json=draw)
    assert first.status_code==200,first.text
    result=first.json()
    assert result['cost']==123 and result['balance']==377 and len(result['results'])==11
    assert result['historical_normal']['request']=={'sequence':None,'revision':7,'cost':123}
    stale=dict(draw,request_key='hist-stale-01',expected_cost=122)
    assert c.post('/v1/gacha/draw',json=stale).status_code==409
    sequence=dict(draw,request_key='hist-sequence',expected_sequence=1)
    assert c.post('/v1/gacha/draw',json=sequence).status_code==409
    with connect() as db:
        db.execute("""update saomd.banners
          set starts_at=now()-interval '2 hours',ends_at=now()-interval '1 hour'
          where id='hist-test'""")
    assert c.get('/v1/historical-banners').json()==[]
    expired=dict(draw,request_key='hist-expired-01')
    assert c.post('/v1/gacha/draw',json=expired).status_code==404
    assert c.post('/v1/gacha/draw',json=draw).json()==result
