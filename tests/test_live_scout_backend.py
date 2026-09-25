from copy import deepcopy
import pytest
from tools.live_scout_backend import LiveScoutBackend, BANNER, ACCOUNT

CAPTURE={'version':1,'build':555,'complete':True,'scope':'client-character-identities-and-levels',
         'count':1,'characters':[{'id':7,'master_character_id':36011,'level':100}]}
class Server:
    def __init__(self):
        self.balance=10000;self.draws={};self.posts=[];self.timeout=False;self.wrong_account=False
    def request(self,path,body=None):
        if path=='/v1/player-state':
            return {'version':1,'scope':'wallet-and-characters','complete':True,
                    'player':{'id':'other' if self.wrong_account else ACCOUNT,'diamonds':self.balance},
                    'inventory':[{'native_id':1,'character_id':36011,'level':1}] if self.draws else []}
        if path=='/v1/banners':return [{'id':BANNER,'active':True,'cost':25}]
        if path.endswith('/rates'):return {'banner_id':BANNER,'items':[{'character_id':36011,'weight':1,'rarity':6}]}
        assert path=='/v1/gacha/draw'
        key=body['request_key'];self.posts.append(key)
        if key not in self.draws:
            self.balance-=25*body['count']
            self.draws[key]={'banner_id':BANNER,'draw_id':'draw-'+key,'cost':25*body['count'],'balance':self.balance,
                             'results':[{'character_id':36011,'is_new':i==0} for i in range(body['count'])]}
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
