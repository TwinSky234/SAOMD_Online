"""Authenticated host bridge. Tokens remain on the PC; draws require a client request."""
import json
import re
import threading
from pathlib import Path
from urllib.request import Request, build_opener
from tools.check_scout_backend import BASE, ACCOUNT, NoRedirect
from tools.scout_draw_journal import DrawJournal
from tools.prepare_client555_result import prepare
from tools.reconcile_character_ids import plan

BANNER = 'personal-client555'
_ART = re.compile(r'^\d+_scout_top(?:_s)?\.png$')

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
        self.historical = {}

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
        if not self.pool <= local: raise ValueError('Client lacks a personal-banner character')
        return local

    def validate_gallery(self, gallery):
        if gallery is None: return []
        if type(gallery) is not list or len(gallery)>16:
            raise ValueError('Invalid historical gallery metadata')
        result=[]; ids=set()
        for row in gallery:
            if type(row) is not dict or set(row)!= {'clientId','sourceTargetId','artFile'}:
                raise ValueError('Invalid historical gallery entry')
            client=row['clientId']; source=row['sourceTargetId']; art=row['artFile']
            if (type(client) is not int or not 600000<=client<=700000 or client in ids
                or type(source) is not int or source<=0 or source>2_147_483_647
                or type(art) is not str or len(art)>255 or not _ART.fullmatch(art)):
                raise ValueError('Invalid historical gallery identity')
            ids.add(client)
            result.append(dict(clientId=client,sourceTargetId=source,artFile=art))
        return result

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

    def historical_capabilities(self, gallery, local):
        rows=self.request('/v1/historical-banners')
        if type(rows) is not list: raise ValueError('Invalid historical capability list')
        by_identity={}
        for row in rows:
            if type(row) is not dict: raise ValueError('Invalid historical capability')
            source=row.get('source_target_id'); art=row.get('art_file')
            if type(source) is int and type(art) is str:
                identity=(source,art)
                if identity in by_identity: raise ValueError('Duplicate historical capability identity')
                by_identity[identity]=row
        capabilities=[]
        self.historical={}
        for entry in gallery:
            row=by_identity.get((entry['sourceTargetId'],entry['artFile']))
            if not row or row.get('client_playable') is not True or row.get('mode')!='normal':
                continue
            revision=row.get('revision'); options=row.get('options'); pool=row.get('pool_character_ids')
            if type(revision) is not int or revision<=0 or type(options) is not list or type(pool) is not list:
                raise ValueError('Invalid playable historical capability')
            parsed_options=[]
            for option in options:
                if (type(option) is not dict or type(option.get('count')) is not int
                    or option['count'] not in (1,11) or type(option.get('cost')) is not int
                    or option['cost']<0 or option['cost']>2_147_483_647):
                    continue
                parsed_options.append({'count':option['count'],'cost':option['cost']})
            pool_ids=set(pool)
            if (not parsed_options or len({o['count'] for o in parsed_options})!=len(parsed_options)
                or not pool_ids or any(type(x) is not int or x<=0 for x in pool_ids)
                or not pool_ids <= local):
                continue
            backend_id=row.get('id')
            if type(backend_id) is not str or not backend_id:
                raise ValueError('Invalid historical backend banner ID')
            cap=dict(clientId=entry['clientId'],backendBannerId=backend_id,
                     sourceTargetId=entry['sourceTargetId'],artFile=entry['artFile'],
                     revision=revision,options=parsed_options,poolCharacterIds=pool_ids)
            self.historical[entry['clientId']]=cap
            capabilities.append(dict(clientId=cap['clientId'],backendBannerId=cap['backendBannerId'],
                sourceTargetId=cap['sourceTargetId'],artFile=cap['artFile'],revision=cap['revision'],
                options=cap['options'],poolCount=len(pool_ids)))
        return capabilities

    def initialize(self, capture, gallery=None):
        local=self.validate_local(capture)
        gallery=self.validate_gallery(gallery)
        merged=self.merge_local(capture)
        snapshot=self.snapshot()
        self.validate_merged(capture,snapshot)
        plan(capture['characters'],snapshot)
        banners=self.request('/v1/banners')
        if not any(b['id']==BANNER and b['active'] is True and b['cost']==25 for b in banners):
            raise ValueError('Compatible banner is unavailable')
        rates=self.request('/v1/banners/'+BANNER+'/rates')
        rows=rates.get('items',[])
        if (rates.get('banner_id')!=BANNER or len(rows)!=len(self.pool)
            or {r['character_id'] for r in rows}!=self.pool
            or any(r['weight']!=1 or r['rarity'] not in (4,5,6) for r in rows)):
            raise ValueError('Compatible banner pool changed')
        capabilities=self.historical_capabilities(gallery,local)
        self.initialized = True
        return {'balance':snapshot['player']['diamonds'],'poolCount':len(self.pool),
                'syncedCharacters':merged['capture_count'],'addedCharacters':merged['added'],
                'serverInventoryCount':merged['inventory_count'],
                'historicalCapabilities':capabilities}

    def draw(self, capture, count, historical=None):
        if not self.initialized: raise ValueError('Initialize the live backend before drawing')
        if type(count) is not int or count not in (1,11): raise ValueError('Unsupported draw count')
        self.validate_local(capture)
        backend_banner=BANNER; expected_cost=25*count; pool=self.pool; extra={}
        client_banner=555001
        if historical is not None:
            if type(historical) is not dict or set(historical)!= {
                'clientId','backendBannerId','sourceTargetId','artFile','revision','cost'}:
                raise ValueError('Invalid historical draw identity')
            cap=self.historical.get(historical['clientId'])
            if not cap: raise ValueError('Historical banner is not enabled for this gallery')
            for key in ('backendBannerId','sourceTargetId','artFile','revision'):
                if historical[key]!=cap[key]: raise ValueError('Historical banner identity changed')
            option=next((o for o in cap['options'] if o['count']==count),None)
            if option is None or historical['cost']!=option['cost']:
                raise ValueError('Historical draw option changed')
            backend_banner=cap['backendBannerId']; expected_cost=option['cost']
            pool=cap['poolCharacterIds']; client_banner=cap['clientId']
            extra={'rules_revision':cap['revision'],'expected_cost':expected_cost}
        key=self.journal.begin(ACCOUNT,self.device,backend_banner,count)
        saved=self.journal.read(key,ACCOUNT,self.device)
        if saved['prepared'] is not None:
            current = self.snapshot()
            if current['player']['diamonds'] != saved['prepared']['native_response']['data']['remain_resource']:
                raise ValueError('Pending result conflicts with current server wallet; reconciliation required')
            return dict(saved['prepared'],requestKey=key,replayed=True)
        response=saved['response']
        if response is None:
            response=self.request('/v1/gacha/draw',
                {'banner_id':backend_banner,'count':count,'request_key':key,**extra})
            self.journal.record(key,ACCOUNT,self.device,'response',response)
        if (response.get('banner_id')!=backend_banner or response.get('cost')!=expected_cost
            or len(response.get('results',[]))!=count):
            raise ValueError('Unexpected saved draw response')
        snapshot=self.snapshot()
        owned={r['character_id']:r for r in snapshot['inventory']}
        items=[]
        for result in response['results']:
            master=result['character_id']
            if master not in pool: raise ValueError('Unverified draw character')
            row=owned[master]
            rarity=result.get('rarity')
            if type(rarity) is not int or rarity not in (2,3,4,5,6):
                raise ValueError('Invalid draw rarity')
            replace_item_id=0;replace_amount=0
            # Launch-era character duplicates are presented by the native Scout UI
            # as Holy Hacking Crystal conversions, not as a second character card.
            # Keep this scoped to verified historical 2-4 star results until later
            # eras' replacement-item contracts are independently recovered.
            if historical is not None and result.get('is_new') is False and rarity in (2,3,4):
                replace_item_id=2003
                replace_amount={2:1,3:2,4:50}[rarity]
            items.append(dict(master_data_id=master,user_data_id=row['native_id'],
                id=row['native_id'],master_character_id=master,level=row['level'],
                character_replace_item_id=replace_item_id,item_type=1,amount=1,total=1,
                animation_rarity=rarity,replace_item_amount=replace_amount,
                is_new=result['is_new'],is_evolution=False))
        prepared=prepare(capture,snapshot,{'data':{'items':items,'remain_resource':response['balance']}},ACCOUNT)
        prepared.update(drawId=response['draw_id'],cost=response['cost'],
                        clientBannerId=client_banner,backendBannerId=backend_banner)
        self.journal.record(key,ACCOUNT,self.device,'prepared',prepared)
        return dict(prepared,requestKey=key,replayed=False)

    def handle(self, payload):
        with self.lock:
            return self._handle(payload)

    def _handle(self, payload):
        if payload['action']=='init':
            return self.initialize(payload['capture'],payload.get('historical'))
        if payload['action']=='draw':
            return self.draw(payload['capture'],payload['count'],payload.get('historical'))
        if payload['action']=='ack':
            self.journal.acknowledge(payload['requestKey'],ACCOUNT,self.device)
            return {'acknowledged':True}
        raise ValueError('Unknown live Scout operation')
