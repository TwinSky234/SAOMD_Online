from copy import deepcopy
import json
from pathlib import Path
import pytest
from tools.live_scout_backend import LiveScoutBackend, BANNER, ACCOUNT

ROOT = Path(__file__).resolve().parents[1]

CAPTURE={'version':1,'build':555,'complete':True,'scope':'client-character-identities-and-levels',
         'count':1,'characters':[{'id':7,'master_character_id':36011,'level':100}]}
class Server:
    def __init__(self):
        self.balance=10000;self.draws={};self.posts=[];self.timeout=False;self.wrong_account=False
        self.inventory={};self.next_native=1;self.merges=0;self.historical=[];self.bodies=[]
        self.result_rarity=6;self.step_pilot=False;self.step_sequence=1
    def request(self,path,body=None):
        if path=='/v1/player-state/merge-local':
            self.merges+=1;before=len(self.inventory)
            for row in body['characters']:
                master=row['master_character_id']
                if master not in self.inventory:
                    self.inventory[master]={'native_id':self.next_native,'character_id':master,'level':row['level'],'copies':1}
                    self.next_native+=1
                else:self.inventory[master]['level']=max(self.inventory[master]['level'],row['level'])
            return {'version':1,'scope':'server-character-baseline-merge','complete':True,
                    'capture_count':body['count'],'added':len(self.inventory)-before,'inventory_count':len(self.inventory)}
        if path=='/v1/player-state':
            return {'version':1,'scope':'wallet-and-characters','complete':True,
                    'player':{'id':'other' if self.wrong_account else ACCOUNT,'diamonds':self.balance},
                    'inventory':[deepcopy(v) for v in sorted(self.inventory.values(),key=lambda r:r['native_id'])]}
        if path=='/v1/banners':
            rows=[{'id':BANNER,'active':True,'cost':25}]
            if self.step_pilot:
                rows.append({'id':'personal-stepup-pilot-21181-v2','active':True,'cost':125,
                             'step_rules':{'revision':7}})
            return rows
        if path=='/v1/historical-banners':return deepcopy(self.historical)
        if path=='/v1/banners/personal-stepup-pilot-21181-v2/step-up':
            costs=[125,250,200,250,250,250]
            step=min(self.step_sequence,6)
            return {'banner_id':'personal-stepup-pilot-21181-v2','available':True,'completed':False,
                    'revision':7,'sequence':self.step_sequence,'step':step,'cost':costs[step-1],
                    'count':11,'guaranteed_count':1 if step==5 else 0,
                    'side_options':[{'count':1,'cost':25}],
                    'normal_rates':[{'character_id':36011,'weight':1,'probability':1.0}],
                    'guaranteed_rates':[{'character_id':36011,'weight':1,'probability':1.0}]
                       if step==5 else []}
        if path.endswith('/rates'):return {'banner_id':BANNER,'items':[{'character_id':36011,'weight':1,'rarity':6}]}
        assert path=='/v1/gacha/draw'
        key=body['request_key'];self.posts.append(key);self.bodies.append(deepcopy(body))
        banner=body['banner_id'];cost=body.get('expected_cost',25*body['count'])
        if key not in self.draws:
            self.balance-=cost
            owned=self.inventory[36011]
            results=[]
            for _ in range(body['count']):
                owned['copies']+=1
                rarity=self.result_rarity
                reward={2:(2003,1),3:(2003,2),4:(2003,50),5:(2003,100),6:(2501,100)}.get(rarity,(0,0))
                results.append({'character_id':36011,'is_new':False,'rarity':rarity,'attribute':1,
                                'replace_item_id':reward[0],'replace_item_amount':reward[1]})
            self.draws[key]={'banner_id':banner,'draw_id':'draw-'+key,'cost':cost,'balance':self.balance,
                             'results':results}
            if banner=='personal-stepup-pilot-21181-v2' and body.get('expected_sequence') is not None:
                self.step_sequence+=1
        if self.timeout:
            self.timeout=False;raise TimeoutError('lost response after server commit')
        return deepcopy(self.draws[key])

def bridge(path,server):
    schedule=path.parent/'test-schedule.json'
    if not schedule.exists():
        schedule.write_text(json.dumps({'version':1,'banners':{str(i):{
            'starts_at':'2020-01-01T00:00:00Z','ends_at':'2037-01-01T00:00:00Z'
        } for i in (20011,20023,20033,21181)}}))
    b=LiveScoutBackend('x'*40,path,'test-device',server.request,schedule_path=schedule)
    b.pool={36011}
    return b

def test_draw_requires_authenticated_initialization(tmp_path):
    server=Server();b=bridge(tmp_path/'j.sqlite',server)
    with pytest.raises(ValueError):b.draw(CAPTURE,1)
    server.wrong_account=True
    with pytest.raises(ValueError):b.initialize(CAPTURE)
    assert not server.posts

def test_timeout_then_restart_reuses_key_and_preserves_local_character(tmp_path):
    path=tmp_path/'j.sqlite';server=Server();b=bridge(path,server)
    b.initialize(CAPTURE);server.timeout=True
    with pytest.raises(TimeoutError):b.draw(CAPTURE,1)
    b.journal.close();b=bridge(path,server);b.initialize(CAPTURE)
    result=b.draw(CAPTURE,1)
    assert server.posts[0]==server.posts[1]
    assert server.balance==9975 and len(server.draws)==1
    item=result['native_response']['data']['items'][0]
    assert item['id']==item['user_data_id']==7 and item['level']==100
    assert item['is_new'] is False
    replay=b.draw(CAPTURE,1)
    assert replay['replayed'] is True and len(server.posts)==2
    assert replay['native_response']==result['native_response']
    b.handle({'action':'ack','requestKey':result['requestKey']})
    b.draw(CAPTURE,1)
    assert server.balance==9950 and len(server.draws)==2

def test_eleven_draw_and_different_count_pending_conflict(tmp_path):
    server=Server();b=bridge(tmp_path/'j.sqlite',server);b.initialize(CAPTURE)
    result=b.draw(CAPTURE,11)
    assert len(result['native_response']['data']['items'])==11
    assert result['cost']==275 and server.balance==9725
    with pytest.raises(ValueError):b.draw(CAPTURE,1)
    server.balance+=100
    with pytest.raises(ValueError):b.draw(CAPTURE,11)
    assert len(server.draws)==1

def test_missing_local_master_rejected_before_charge(tmp_path):
    server=Server();b=bridge(tmp_path/'j.sqlite',server);b.initialize(CAPTURE)
    bad=deepcopy(CAPTURE);bad['characters'][0]['master_character_id']=100
    with pytest.raises(ValueError):b.draw(bad,1)
    assert not server.posts


def test_initialize_merges_complete_local_baseline_before_live_draws(tmp_path):
    server=Server();b=bridge(tmp_path/'j.sqlite',server)
    result=b.initialize(CAPTURE)
    assert server.merges==1
    assert result['syncedCharacters']==1 and result['addedCharacters']==1
    assert result['serverInventoryCount']==1
    snapshot=server.request('/v1/player-state')
    assert snapshot['inventory'][0]['character_id']==36011
    assert snapshot['inventory'][0]['level']==100


def test_verified_historical_capability_requires_exact_gallery_identity(tmp_path):
    server=Server()
    server.result_rarity=2
    server.historical=[{'id':'hist-20011-v1','name':'Verified pilot','source_target_id':20011,
        'art_file':'20011_scout_top.png','mode':'normal','client_playable':True,'revision':3,
        'options':[{'count':1,'cost':17},{'count':11,'cost':123}],
        'pool_character_ids':[36011]}]
    b=bridge(tmp_path/'hist.sqlite',server)
    gallery=[{'clientId':600000,'sourceTargetId':20011,'artFile':'20011_scout_top.png'}]
    init=b.initialize(CAPTURE,gallery)
    cap=init['historicalCapabilities'][0]
    assert cap['clientId']==600000 and cap['poolCount']==1
    request={'clientId':600000,'backendBannerId':'hist-20011-v1','sourceTargetId':20011,
             'artFile':'20011_scout_top.png','revision':3,'cost':17}
    result=b.draw(CAPTURE,1,request)
    assert result['backendBannerId']=='hist-20011-v1'
    item=result['native_response']['data']['items'][0]
    assert item['animation_rarity']==2
    assert item['character_replace_item_id']==2003 and item['replace_item_amount']==1
    assert item['is_new'] is False
    assert server.bodies[-1]['rules_revision']==3 and server.bodies[-1]['expected_cost']==17
    assert server.balance==9983
    b.handle({'action':'ack','requestKey':result['requestKey']})
    with pytest.raises(ValueError):
        b.draw(CAPTURE,1,dict(request,artFile='20012_scout_top.png'))


def test_unverified_historical_gallery_stays_disabled(tmp_path):
    server=Server();b=bridge(tmp_path/'unverified.sqlite',server)
    init=b.initialize(CAPTURE,[{'clientId':600000,'sourceTargetId':20011,'artFile':'20011_scout_top.png'}])
    assert init['historicalCapabilities']==[]
    with pytest.raises(ValueError):
        b.draw(CAPTURE,1,{'clientId':600000,'backendBannerId':'forged','sourceTargetId':20011,
                          'artFile':'20011_scout_top.png','revision':1,'cost':0})
    assert not server.posts


def test_alo_20023_capability_matches_full_build555_roster(tmp_path):
    research=json.loads((ROOT/'catalog/historical_research/alo_reborn_variants.json').read_text())
    variant=next(v for v in research['variants'] if v['source_target_id']==20023)
    pool=variant['pool']['character_ids']
    roster=json.loads((ROOT/'client/client555_roster.json').read_text())
    masters=roster['masters']
    assert len(pool)==69 and len(set(pool))==69
    assert set(pool)<=set(masters)

    capture={'version':1,'build':555,'complete':True,
             'scope':'client-character-identities-and-levels','count':len(masters),
             'characters':[{'id':i+1,'master_character_id':master,'level':100}
                           for i,master in enumerate(masters)]}
    server=Server()
    server.historical=[{
        'id':variant['backend_banner_id'],
        'name':variant['title'],
        'source_target_id':20023,
        'art_file':'20023_scout_top.png',
        'mode':'normal',
        'client_playable':True,
        'mode':'normal',
        'revision':1,
        'options':[{'count':1,'cost':25},{'count':11,'cost':250}],
        'pool_character_ids':pool,
    }]
    b=bridge(tmp_path/'alo20023.sqlite',server)
    gallery=[{'clientId':600006,'sourceTargetId':20023,'artFile':'20023_scout_top.png'}]
    init=b.initialize(capture,gallery)
    assert init['historicalCapabilities']==[{
        'clientId':600006,
        'backendBannerId':'historical-alo-reborn-20023-v1',
        'sourceTargetId':20023,
        'artFile':'20023_scout_top.png',
        'mode':'normal',
        'revision':1,
        'options':[{'count':1,'cost':25},{'count':11,'cost':250}],
        'poolCount':69,
        'releaseWindow':{'startsAt':1577836800.0,'endsAt':2114380800.0},
    }]


def test_refreshing_wind_20033_capability_matches_full_build555_roster(tmp_path):
    research=json.loads((ROOT/'catalog/historical_research/refreshing_wind_variants.json').read_text())
    variant=next(v for v in research['variants'] if v['source_target_id']==20033)
    pool=variant['pool']['character_ids']
    roster=json.loads((ROOT/'client/client555_roster.json').read_text())
    masters=roster['masters']
    assert len(pool)==74 and len(set(pool))==74
    assert set(pool)<=set(masters)

    capture={'version':1,'build':555,'complete':True,
             'scope':'client-character-identities-and-levels','count':len(masters),
             'characters':[{'id':i+1,'master_character_id':master,'level':100}
                           for i,master in enumerate(masters)]}
    server=Server()
    server.historical=[{
        'id':variant['backend_banner_id'],
        'name':variant['title'],
        'source_target_id':20033,
        'art_file':'20033_scout_top.png',
        'mode':'normal',
        'client_playable':True,
        'revision':1,
        'options':[{'count':1,'cost':25},{'count':11,'cost':250}],
        'pool_character_ids':pool,
    }]
    b=bridge(tmp_path/'wind20033.sqlite',server)
    gallery=[{'clientId':600010,'sourceTargetId':20033,'artFile':'20033_scout_top.png'}]
    init=b.initialize(capture,gallery)
    assert init['historicalCapabilities']==[{
        'clientId':600010,
        'backendBannerId':'historical-refreshing-wind-20033-v1',
        'sourceTargetId':20033,
        'artFile':'20033_scout_top.png',
        'mode':'normal',
        'revision':1,
        'options':[{'count':1,'cost':25},{'count':11,'cost':250}],
        'poolCount':74,
        'releaseWindow':{'startsAt':1577836800.0,'endsAt':2114380800.0},
    }]


def test_step_up_pilot_quote_is_bound_and_advances_after_draw(tmp_path):
    server=Server();server.step_pilot=True
    b=bridge(tmp_path/'step-pilot.sqlite',server)
    gallery=[{'clientId':600253,'sourceTargetId':21181,'artFile':'21181_scout_top_s.png'}]
    init=b.initialize(CAPTURE,gallery)
    assert len(init['historicalCapabilities'])==1
    cap=init['historicalCapabilities'][0]
    assert cap['mode']=='step_up'
    assert cap['clientId']==600253
    assert cap['backendBannerId']=='personal-stepup-pilot-21181-v2'
    assert cap['stepUp']=={
        'available':True,'completed':False,'sequence':1,'step':1,
        'cost':125,'count':11,'guaranteedCount':0,
        'sideOptions':[{'count':1,'cost':25}],
    }
    request={'clientId':600253,'backendBannerId':'personal-stepup-pilot-21181-v2',
             'sourceTargetId':21181,'artFile':'21181_scout_top_s.png',
             'revision':7,'cost':125,'sequence':1,'step':1}
    result=b.draw(CAPTURE,11,request)
    assert result['backendBannerId']=='personal-stepup-pilot-21181-v2'
    assert result['cost']==125
    assert len(result['native_response']['data']['items'])==11
    assert all(x['animation_rarity']==6 for x in result['native_response']['data']['items'])
    assert all(x['character_replace_item_id']==2501 for x in result['native_response']['data']['items'])
    assert all(x['replace_item_amount']==100 for x in result['native_response']['data']['items'])
    assert server.bodies[-1]['expected_sequence']==1
    assert server.bodies[-1]['rules_revision']==7
    assert server.bodies[-1]['expected_cost']==125
    assert result['nextStepUp']['sequence']==2
    assert result['nextStepUp']['step']==2
    assert result['nextStepUp']['cost']==250
    assert server.balance==9875


def test_step_up_pilot_requires_exact_art_identity(tmp_path):
    server=Server();server.step_pilot=True
    b=bridge(tmp_path/'step-wrong-art.sqlite',server)
    init=b.initialize(CAPTURE,[{'clientId':600253,'sourceTargetId':21181,
                               'artFile':'21181_scout_top.png'}])
    assert init['historicalCapabilities']==[]


def test_step_up_timeout_restart_retries_original_sequence(tmp_path):
    path=tmp_path/'step-retry.sqlite'
    server=Server();server.step_pilot=True
    gallery=[{'clientId':600253,'sourceTargetId':21181,'artFile':'21181_scout_top_s.png'}]
    first={'clientId':600253,'backendBannerId':'personal-stepup-pilot-21181-v2',
           'sourceTargetId':21181,'artFile':'21181_scout_top_s.png',
           'revision':7,'cost':125,'sequence':1,'step':1}
    b=bridge(path,server);b.initialize(CAPTURE,gallery)
    server.timeout=True
    with pytest.raises(TimeoutError):
        b.draw(CAPTURE,11,first)
    assert server.balance==9875 and server.step_sequence==2
    b.journal.close()

    b=bridge(path,server)
    init=b.initialize(CAPTURE,gallery)
    cap=init['historicalCapabilities'][0]
    assert cap['stepUp']['sequence']==2 and cap['stepUp']['cost']==250
    current={'clientId':600253,'backendBannerId':'personal-stepup-pilot-21181-v2',
             'sourceTargetId':21181,'artFile':'21181_scout_top_s.png',
             'revision':7,'cost':250,'sequence':2,'step':2}
    result=b.draw(CAPTURE,11,current)
    assert server.bodies[-1]['expected_sequence']==1
    assert server.bodies[-1]['expected_cost']==125
    assert result['cost']==125 and result['native_response']['data']['remain_resource']==9875
    assert result['nextStepUp']['sequence']==2 and result['nextStepUp']['cost']==250
    assert server.balance==9875


def test_step_up_single_side_option_does_not_advance_sequence(tmp_path):
    server=Server();server.step_pilot=True
    b=bridge(tmp_path/'step-side.sqlite',server)
    gallery=[{'clientId':600253,'sourceTargetId':21181,'artFile':'21181_scout_top_s.png'}]
    init=b.initialize(CAPTURE,gallery)
    cap=init['historicalCapabilities'][0]
    assert cap['stepUp']['sequence']==1
    request={'clientId':600253,'backendBannerId':'personal-stepup-pilot-21181-v2',
             'sourceTargetId':21181,'artFile':'21181_scout_top_s.png',
             'revision':7,'cost':25,'sequence':None,'step':None}
    result=b.draw(CAPTURE,1,request)
    assert result['cost']==25
    assert server.bodies[-1].get('expected_sequence') is None
    assert server.bodies[-1]['rules_revision']==7
    assert server.bodies[-1]['expected_cost']==25
    assert server.step_sequence==1
    assert result['nextStepUp']['sequence']==1
    assert result['nextStepUp']['step']==1
    assert result['stepAdvanced'] is False
    item=result['native_response']['data']['items'][0]
    assert item['character_replace_item_id']==2501
    assert item['replace_item_amount']==100


def test_unscheduled_step_up_is_filtered_before_any_quote_request(tmp_path):
    server=Server();server.step_pilot=True
    b=bridge(tmp_path/'j.sqlite',server)
    b.schedule_path.write_text(json.dumps({'version':1,'banners':{}}))
    old=b.request
    def request(path,body=None):
        assert not path.endswith('/step-up')
        return old(path,body)
    b.request=request
    result=b.initialize(CAPTURE,[{'clientId':600253,'sourceTargetId':21181,'artFile':'21181_scout_top_s.png'}])
    assert result['historicalCapabilities']==[]
    assert b.draw(CAPTURE,1)['cost']==25


def test_expired_schedule_blocks_charge_and_preserves_existing_journal(tmp_path):
    server=Server();server.step_pilot=True
    b=bridge(tmp_path/'j.sqlite',server)
    gallery=[{'clientId':600253,'sourceTargetId':21181,'artFile':'21181_scout_top_s.png'}]
    b.initialize(CAPTURE,gallery)
    request={'clientId':600253,'backendBannerId':'personal-stepup-pilot-21181-v2',
        'sourceTargetId':21181,'artFile':'21181_scout_top_s.png','revision':7,
        'cost':125,'sequence':1,'step':1}
    result=b.draw(CAPTURE,11,request)
    b.schedule_path.write_text(json.dumps({'version':1,'banners':{}}))
    with pytest.raises(ValueError,match='window has ended'):b.draw(CAPTURE,11,request)
    assert len(server.draws)==1
    assert b.journal.read(result['requestKey'],ACCOUNT,'test-device')['prepared'] is not None
    # Restoring the window permits the same durable result to be delivered.
    b.schedule_path.unlink()
    restored=bridge(tmp_path/'j.sqlite',server)
    restored.initialize(CAPTURE,gallery)
    request.update(cost=250,sequence=2,step=2)
    replay=restored.draw(CAPTURE,11,request)
    assert replay['replayed'] is True and len(server.draws)==1
