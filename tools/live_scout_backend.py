"""Authenticated host bridge. Tokens remain on the PC; draws require a client request."""
import json
import threading
from pathlib import Path
from urllib.request import Request, build_opener
from tools.check_scout_backend import BASE, ACCOUNT, NoRedirect
from tools.scout_draw_journal import DrawJournal
from tools.prepare_client555_result import prepare
from tools.reconcile_character_ids import plan

BANNER = 'personal-client555'

class LiveScoutBackend:
    def __init__(self, token, journal_path, device, request=None):
        if not 32 <= len(token) <= 256 or any(ord(c)<33 or ord(c)>126 for c in token):
            raise ValueError('Invalid backend token format')
        self.lock = threading.Lock()
        self.initialized = False
        self.token, self.device = token, device
        self.journal = DrawJournal(journal_path)
        self.opener = build_opener(NoRedirect())
        self.request = request or self.http
        self.pool = set(json.loads((Path(__file__).resolve().parents[1]/'client/client555_roster.json').read_text())['pool'])

    def http(self, path, body=None):
        data = None if body is None else json.dumps(body).encode()
        req = Request(BASE+path, data=data, headers={'Authorization':'Bearer '+self.token,
                      'Content-Type':'application/json'}, method='GET' if body is None else 'POST')
        with self.opener.open(req, timeout=20) as response:
            raw = response.read(4*1024*1024+1)
            if len(raw)>4*1024*1024: raise ValueError('Oversized response')
            return json.loads(raw)

    def validate_local(self, capture):
        if (capture.get('version')!=1 or capture.get('build')!=555 or capture.get('complete') is not True
            or capture.get('scope')!='client-character-identities-and-levels'
            or not capture.get('characters') or capture.get('count')!=len(capture['characters'])):
            raise ValueError('Incomplete runtime capture')
        local = {r['master_character_id'] for r in capture['characters']}
        if not self.pool <= local: raise ValueError('Client lacks a banner character')
        return local

    def snapshot(self):
        snapshot = self.request('/v1/player-state')
        if snapshot.get('player',{}).get('id')!=ACCOUNT: raise ValueError('Wrong backend account')
        return snapshot

    def merge_local(self, capture):
        payload={key:capture[key] for key in ('version','build','scope','complete','count','characters')}
        result=self.request('/v1/player-state/merge-local',payload)
        if (result.get('version')!=1 or result.get('scope')!='server-character-baseline-merge'
            or result.get('complete') is not True or result.get('capture_count')!=capture['count']):
            raise ValueError('Backend did not confirm the complete local character baseline')
        return result

    def validate_merged(self, capture, snapshot):
        rows=snapshot.get('inventory')
        if type(rows) is not list: raise ValueError('Invalid backend inventory snapshot')
        by_master={row.get('character_id'):row for row in rows if type(row) is dict}
        for local in capture['characters']:
            server=by_master.get(local['master_character_id'])
            if server is None: raise ValueError('Backend inventory is missing a local character')
            if type(server.get('level')) is not int or server['level']<local['level']:
                raise ValueError('Backend character level is behind the local baseline')

    def initialize(self, capture):
        self.validate_local(capture)
        merged=self.merge_local(capture)
        snapshot=self.snapshot(); self.validate_merged(capture,snapshot); plan(capture['characters'],snapshot)
        banners=self.request('/v1/banners')
        if not any(b['id']==BANNER and b['active'] is True and b['cost']==25 for b in banners):
            raise ValueError('Compatible banner is unavailable')
        rates=self.request('/v1/banners/'+BANNER+'/rates')
        rows=rates.get('items',[])
        if (rates.get('banner_id')!=BANNER or len(rows)!=len(self.pool)
            or {r['character_id'] for r in rows}!=self.pool
            or any(r['weight']!=1 or r['rarity'] not in (4,5,6) for r in rows)):
            raise ValueError('Compatible banner pool changed')
        self.initialized = True
        return {'balance':snapshot['player']['diamonds'],'poolCount':len(self.pool),
                'syncedCharacters':merged['capture_count'],'addedCharacters':merged['added'],
                'serverInventoryCount':merged['inventory_count']}

    def draw(self, capture, count):
        if not self.initialized: raise ValueError('Initialize the live backend before drawing')
        if type(count) is not int or count not in (1,11): raise ValueError('Unsupported draw count')
        self.validate_local(capture)
        key=self.journal.begin(ACCOUNT,self.device,BANNER,count)
        saved=self.journal.read(key,ACCOUNT,self.device)
        if saved['prepared'] is not None:
            current = self.snapshot()
            if current['player']['diamonds'] != saved['prepared']['native_response']['data']['remain_resource']:
                raise ValueError('Pending result conflicts with current server wallet; reconciliation required')
            return dict(saved['prepared'],requestKey=key,replayed=True)
        response=saved['response']
        if response is None:
            # The durable key exists before POST. A timeout leaves it pending.
            response=self.request('/v1/gacha/draw',{'banner_id':BANNER,'count':count,'request_key':key})
            self.journal.record(key,ACCOUNT,self.device,'response',response)
        if response.get('banner_id')!=BANNER or response.get('cost')!=25*count or len(response.get('results',[]))!=count:
            raise ValueError('Unexpected saved draw response')
        snapshot=self.snapshot()
        owned={r['character_id']:r for r in snapshot['inventory']}
        items=[]
        for result in response['results']:
            master=result['character_id']
            if master not in self.pool: raise ValueError('Unverified draw character')
            row=owned[master]
            items.append(dict(master_data_id=master,user_data_id=row['native_id'],
                id=row['native_id'],master_character_id=master,level=row['level'],
                character_replace_item_id=0,item_type=1,amount=1,total=1,
                animation_rarity=4,replace_item_amount=0,is_new=result['is_new'],is_evolution=False))
        prepared=prepare(capture,snapshot,{'data':{'items':items,'remain_resource':response['balance']}},ACCOUNT)
        prepared.update(drawId=response['draw_id'],cost=response['cost'])
        self.journal.record(key,ACCOUNT,self.device,'prepared',prepared)
        return dict(prepared,requestKey=key,replayed=False)

    def handle(self, payload):
        with self.lock:
            return self._handle(payload)

    def _handle(self, payload):
        if payload['action']=='init': return self.initialize(payload['capture'])
        if payload['action']=='draw': return self.draw(payload['capture'],payload['count'])
        if payload['action']=='ack':
            self.journal.acknowledge(payload['requestKey'],ACCOUNT,self.device)
            return {'acknowledged':True}
        raise ValueError('Unknown live Scout operation')
