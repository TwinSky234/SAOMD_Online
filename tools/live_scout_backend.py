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
from tools.scout_release_schedule import DEFAULT_PATH, load_schedule, is_released

BANNER = 'personal-client555'
STEP_UP_PILOT = {
    'backendBannerId': 'personal-stepup-pilot-21181-v2',
    'sourceTargetId': 21181,
    'artFile': '21181_scout_top_s.png',
}
_ART = re.compile(r'^\d+_scout_top(?:_s)?\.png$')

class LiveScoutBackend:
    def __init__(self, token, journal_path, device, request=None, schedule_path=DEFAULT_PATH):
        if not 32 <= len(token) <= 256 or any(ord(c)<33 or ord(c)>126 for c in token):
            raise ValueError('Invalid backend token format')
        self.lock = threading.Lock()
        self.initialized = False
        self.token, self.device = token, device
        self.journal = DrawJournal(journal_path)
        self.opener = build_opener(NoRedirect())
        self.request = request or self.http
        self.pool = set(json.loads((Path(__file__).resolve().parents[1]/'client/client555_roster.json').read_text(encoding='utf-8'))['pool'])
        self.historical = {}
        self.schedule_path = schedule_path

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
        if type(gallery) is not list or len(gallery)>1024:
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

    def _step_quote(self, backend_id, revision, local):
        quote=self.request('/v1/banners/'+backend_id+'/step-up')
        if type(quote) is not dict or quote.get('banner_id')!=backend_id:
            raise ValueError('Invalid step-up quote')
        if quote.get('available') is not True:
            if quote.get('completed') is True:
                return {'available':False,'completed':True}
            raise ValueError('Step-up quote unavailable')
        if (quote.get('revision')!=revision or type(quote.get('sequence')) is not int
            or quote['sequence']<=0 or type(quote.get('step')) is not int or quote['step']<=0
            or type(quote.get('cost')) is not int or quote['cost']<0
            or quote.get('count') not in (1,11)
            or type(quote.get('guaranteed_count')) is not int or quote['guaranteed_count']<0):
            raise ValueError('Invalid step-up quote fields')
        rates=quote.get('normal_rates')
        if type(rates) is not list or not rates:
            raise ValueError('Step-up quote has no normal pool')
        pool=set()
        for row in rates:
            if (type(row) is not dict or type(row.get('character_id')) is not int
                or row['character_id']<=0 or type(row.get('weight')) is not int
                or row['weight']<=0):
                raise ValueError('Invalid step-up rate row')
            pool.add(row['character_id'])
        if not pool<=local:
            raise ValueError('Client lacks a step-up character')
        raw_sides=quote.get('side_options',[])
        if type(raw_sides) is not list or len(raw_sides)>3:
            raise ValueError('Invalid Step-Up side options')
        sides=[];seen=set()
        for option in raw_sides:
            if (type(option) is not dict or set(option)!= {'count','cost'}
                or type(option.get('count')) is not int or option['count'] not in (1,11)
                or option['count'] in seen or type(option.get('cost')) is not int
                or option['cost']<0 or option['cost']>2_147_483_647):
                raise ValueError('Invalid Step-Up side option')
            seen.add(option['count']);sides.append({'count':option['count'],'cost':option['cost']})
        return {'available':True,'completed':False,'sequence':quote['sequence'],
                'step':quote['step'],'cost':quote['cost'],'count':quote['count'],
                'guaranteedCount':quote['guaranteed_count'],'sideOptions':sides,
                'poolCharacterIds':pool}

    def historical_capabilities(self, gallery, local, banners):
        windows=load_schedule(self.schedule_path)
        gallery=[entry for entry in gallery if is_released(windows, entry['sourceTargetId'])]
        if not gallery:
            self.historical={}
            return []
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
        pilot_banner=next((b for b in banners if type(b) is dict
            and b.get('id')==STEP_UP_PILOT['backendBannerId'] and b.get('active') is True
            and type(b.get('step_rules')) is dict),None)
        capabilities=[]
        self.historical={}
        for entry in gallery:
            identity=(entry['sourceTargetId'],entry['artFile'])
            row=by_identity.get(identity)
            pilot=(identity==(STEP_UP_PILOT['sourceTargetId'],STEP_UP_PILOT['artFile'])
                   and pilot_banner is not None)
            if pilot:
                row={'id':STEP_UP_PILOT['backendBannerId'],'mode':'step_up',
                     'client_playable':True,
                     'revision':pilot_banner['step_rules'].get('revision')}
            if not row or row.get('client_playable') is not True:
                continue
            backend_id=row.get('id');revision=row.get('revision');mode=row.get('mode')
            if type(backend_id) is not str or not backend_id or type(revision) is not int or revision<=0:
                raise ValueError('Invalid historical backend capability identity')
            if mode=='normal':
                options=row.get('options');pool=row.get('pool_character_ids')
                if type(options) is not list or type(pool) is not list:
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
                    or not pool_ids<=local):
                    continue
                cap=dict(mode='normal',clientId=entry['clientId'],backendBannerId=backend_id,
                         sourceTargetId=entry['sourceTargetId'],artFile=entry['artFile'],
                         revision=revision,options=parsed_options,poolCharacterIds=pool_ids)
                public=dict(clientId=cap['clientId'],backendBannerId=cap['backendBannerId'],
                    sourceTargetId=cap['sourceTargetId'],artFile=cap['artFile'],
                    mode='normal',revision=cap['revision'],options=cap['options'],
                    poolCount=len(pool_ids))
            elif mode=='step_up':
                quote=self._step_quote(backend_id,revision,local)
                cap=dict(mode='step_up',clientId=entry['clientId'],backendBannerId=backend_id,
                         sourceTargetId=entry['sourceTargetId'],artFile=entry['artFile'],
                         revision=revision,quote=quote,
                         poolCharacterIds=set(quote.get('poolCharacterIds',set())))
                public=dict(clientId=cap['clientId'],backendBannerId=cap['backendBannerId'],
                    sourceTargetId=cap['sourceTargetId'],artFile=cap['artFile'],
                    mode='step_up',revision=cap['revision'],stepUp={
                        k:v for k,v in quote.items() if k!='poolCharacterIds'
                    },poolCount=len(cap['poolCharacterIds']))
            else:
                continue
            start, end = windows[entry['sourceTargetId']]
            public['releaseWindow'] = {'startsAt':start, 'endsAt':end}
            self.historical[entry['clientId']]=cap
            capabilities.append(public)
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
        capabilities=self.historical_capabilities(gallery,local,banners)
        self.initialized = True
        return {'balance':snapshot['player']['diamonds'],'poolCount':len(self.pool),
                'syncedCharacters':merged['capture_count'],'addedCharacters':merged['added'],
                'serverInventoryCount':merged['inventory_count'],
                'historicalCapabilities':capabilities}

    def draw(self, capture, count, historical=None):
        if not self.initialized: raise ValueError('Initialize the live backend before drawing')
        if type(count) is not int or count not in (1,11): raise ValueError('Unsupported draw count')
        local=self.validate_local(capture)
        backend_banner=BANNER; expected_cost=25*count; pool=self.pool; extra={}
        client_banner=555001;step_mode=False
        if historical is not None:
            if type(historical) is not dict:
                raise ValueError('Invalid historical draw identity')
            client_id=historical.get('clientId')
            cap=self.historical.get(client_id)
            if not cap: raise ValueError('Historical banner is not enabled for this gallery')
            if not is_released(load_schedule(self.schedule_path), cap['sourceTargetId']):
                raise ValueError('Scout release window has ended; pending journal data is preserved')
            common={'clientId','backendBannerId','sourceTargetId','artFile','revision','cost'}
            expected_keys=common|({'sequence','step'} if cap['mode']=='step_up' else set())
            if set(historical)!=expected_keys:
                raise ValueError('Invalid historical draw identity')
            for key in ('backendBannerId','sourceTargetId','artFile','revision'):
                if historical[key]!=cap[key]: raise ValueError('Historical banner identity changed')
            backend_banner=cap['backendBannerId'];client_banner=cap['clientId']
            if cap['mode']=='normal':
                option=next((o for o in cap['options'] if o['count']==count),None)
                if option is None or historical['cost']!=option['cost']:
                    raise ValueError('Historical draw option changed')
                expected_cost=option['cost'];pool=cap['poolCharacterIds']
                extra={'rules_revision':cap['revision'],'expected_cost':expected_cost}
            else:
                quote=cap['quote'];step_mode=True;pool=cap['poolCharacterIds']
                if quote.get('available') is not True:
                    raise ValueError('Step-up quote changed')
                if count==quote['count']:
                    if (historical['sequence']!=quote['sequence'] or historical['step']!=quote['step']
                        or historical['cost']!=quote['cost']):
                        raise ValueError('Step-up quote changed')
                    expected_cost=quote['cost']
                    extra={'expected_sequence':quote['sequence'],'rules_revision':cap['revision'],
                           'expected_cost':expected_cost}
                else:
                    side=next((o for o in quote.get('sideOptions',[]) if o['count']==count),None)
                    if (side is None or historical['sequence'] is not None or historical['step'] is not None
                        or historical['cost']!=side['cost']):
                        raise ValueError('Step-up side option changed')
                    expected_cost=side['cost']
                    extra={'rules_revision':cap['revision'],'expected_cost':expected_cost}
        key=self.journal.begin(ACCOUNT,self.device,backend_banner,count,historical)
        saved=self.journal.read(key,ACCOUNT,self.device)
        if saved['prepared'] is not None:
            current=self.snapshot()
            if current['player']['diamonds']!=saved['prepared']['native_response']['data']['remain_resource']:
                raise ValueError('Pending result conflicts with current server wallet; reconciliation required')
            return dict(saved['prepared'],requestKey=key,replayed=True)
        pending=saved.get('request')
        if pending is not None and pending!=historical:
            # A prior Step-Up request may already have committed server-side while
            # the host lost its response. The server quote has then advanced.
            # Retry the durable old request key with the exact old quote instead
            # of accidentally charging the next step.
            if historical is None or type(pending) is not dict:
                raise ValueError('Pending draw request context changed')
            for field in ('clientId','backendBannerId','sourceTargetId','artFile','revision'):
                if pending.get(field)!=historical.get(field):
                    raise ValueError('Pending draw identity changed')
            if step_mode:
                if (set(pending)!={'clientId','backendBannerId','sourceTargetId','artFile',
                                   'revision','cost','sequence','step'}
                    or type(pending.get('cost')) is not int or pending['cost']<0):
                    raise ValueError('Invalid pending Step-Up request')
                expected_cost=pending['cost']
                if pending.get('sequence') is None and pending.get('step') is None:
                    extra={'rules_revision':pending['revision'],'expected_cost':expected_cost}
                elif (type(pending.get('sequence')) is int and pending['sequence']>0
                      and type(pending.get('step')) is int and pending['step']>0):
                    extra={'expected_sequence':pending['sequence'],
                           'rules_revision':pending['revision'],
                           'expected_cost':expected_cost}
                else:
                    raise ValueError('Invalid pending Step-Up request')
            else:
                if (set(pending)!={'clientId','backendBannerId','sourceTargetId','artFile',
                                   'revision','cost'}
                    or type(pending.get('cost')) is not int or pending['cost']<0):
                    raise ValueError('Invalid pending historical request')
                expected_cost=pending['cost']
                extra={'rules_revision':pending['revision'],'expected_cost':expected_cost}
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
            replace_item_id=result.get('replace_item_id',0)
            replace_amount=result.get('replace_item_amount',0)
            if (type(replace_item_id) is not int or replace_item_id<0
                or type(replace_amount) is not int or replace_amount<0):
                raise ValueError('Invalid duplicate replacement reward')
            if result.get('is_new') is True and (replace_item_id or replace_amount):
                raise ValueError('New character cannot have duplicate replacement reward')
            if result.get('is_new') is False:
                attribute=result.get('attribute')
                expected=(0,0)
                if rarity==2: expected=(2003,1)
                elif rarity==3: expected=(2003,2)
                elif rarity==4: expected=(2003,50)
                elif rarity==5: expected=(2003,100)
                elif rarity==6 and type(attribute) is int and 1<=attribute<=7:
                    expected=(2500+attribute,100)
                if (replace_item_id,replace_amount)!=(0,0) and (replace_item_id,replace_amount)!=expected:
                    raise ValueError('Unexpected duplicate replacement reward')
                if (replace_item_id,replace_amount)==(0,0) and historical is not None and rarity in (2,3,4):
                    # Backward compatibility for an already-journaled early historical
                    # response created before the hosted API emitted replacement fields.
                    replace_item_id,replace_amount=expected
            items.append(dict(master_data_id=master,user_data_id=row['native_id'],
                id=row['native_id'],master_character_id=master,level=row['level'],
                character_replace_item_id=replace_item_id,item_type=1,amount=1,total=1,
                animation_rarity=rarity,replace_item_amount=replace_amount,
                is_new=result['is_new'],is_evolution=False))
        prepared=prepare(capture,snapshot,{'data':{'items':items,'remain_resource':response['balance']}},ACCOUNT)
        prepared.update(drawId=response['draw_id'],cost=response['cost'],
                        clientBannerId=client_banner,backendBannerId=backend_banner)
        if step_mode:
            cap=self.historical[client_banner]
            next_quote=self._step_quote(backend_banner,cap['revision'],local)
            cap['quote']=next_quote
            cap['poolCharacterIds']=set(next_quote.get('poolCharacterIds',set()))
            prepared['nextStepUp']={k:v for k,v in next_quote.items() if k!='poolCharacterIds'}
            prepared['stepAdvanced']='step_up' in response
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
