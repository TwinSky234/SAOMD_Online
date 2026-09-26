from copy import deepcopy
import pytest
from tools.live_scout_backend import LiveScoutBackend, BANNER, ACCOUNT

CAPTURE={'version':1,'build':555,'complete':True,'scope':'client-character-identities-and-levels',
         'count':1,'characters':[{'id':7,'master_character_id':36011,'level':100}]}
class Server:
    def __init__(self):
        self.balance=10000;self.draws={};self.posts=[];self.timeout=False;self.wrong_account=False
        self.inventory={};self.next_native=1;self.merges=0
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
        if path=='/v1/banners':return [{'id':BANNER,'active':True,'cost':25}]
        if path.endswith('/rates'):return {'banner_id':BANNER,'items':[{'character_id':36011,'weight':1,'rarity':6}]}
        assert path=='/v1/gacha/draw'
        key=body['request_key'];self.posts.append(key)
        if key not in self.draws:
            self.balance-=25*body['count']
            owned=self.inventory[36011]
            results=[]
            for _ in range(body['count']):
                owned['copies']+=1
                results.append({'character_id':36011,'is_new':False})
            self.draws[key]={'banner_id':BANNER,'draw_id':'draw-'+key,'cost':25*body['count'],'balance':self.balance,
                             'results':results}
        if self.timeout:
            self.timeout=False;raise TimeoutError('lost response after server commit')
        return deepcopy(self.draws[key])

def bridge(path,server):
    b=LiveScoutBackend('x'*40,path,'test-device',server.request)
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
