"""Loopback-only account-bound adapter for the user's P4.48.23 room service.

Not Photon wire compatible. No browser UI, native callbacks, database writes,
gameplay events, reward operations or APK installation are implemented here.
"""
from __future__ import annotations
import argparse
from dataclasses import dataclass, field
import json
import threading
import time
from urllib.error import HTTPError, URLError
from urllib.request import Request, build_opener, HTTPRedirectHandler, ProxyHandler
from uuid import UUID
from .prototype import ApiError, RoomService, TownHandler, ThreadingHTTPServer

BACKEND = 'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api'
AUTH_LEASE = 300
MAX_ROOMS = 64

class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

class AccountAuthority:
    """Reads only the existing authenticated player-state endpoint."""
    def __init__(self, request=None):
        self.opener=build_opener(ProxyHandler({}),NoRedirect())
        self.request=request or self._read

    def _read(self, token):
        req=Request(BACKEND+'/v1/player-state',headers={'Authorization':'Bearer '+token})
        try:
            with self.opener.open(req,timeout=8) as response:
                raw=response.read(1024*1024+1)
                if len(raw)>1024*1024:raise ApiError(502,'Account response exceeds limit')
                return json.loads(raw)
        except HTTPError as error:
            if error.code in (401,403):raise ApiError(401,'Account authentication rejected') from None
            raise ApiError(502,'Account service unavailable') from None
        except (URLError,ValueError,TimeoutError):
            raise ApiError(502,'Account service unavailable') from None

    def verify(self, bearer, character_id):
        if (type(bearer) is not str or not 32<=len(bearer)<=256
            or any(ord(c)<33 or ord(c)>126 for c in bearer)):
            raise ApiError(401,'Valid account credential required')
        if type(character_id) is not int or not 1<=character_id<=0xffffffff:
            raise ApiError(400,'Valid owned character ID required')
        state=self.request(bearer)
        if (type(state) is not dict or state.get('version')!=1
            or state.get('scope')!='wallet-and-characters' or state.get('complete') is not True
            or type(state.get('player')) is not dict or type(state.get('inventory')) is not list
            or len(state['inventory'])>4096):
            raise ApiError(502,'Incomplete account snapshot')
        account=state['player'].get('id');name=state['player'].get('display_name')
        try:
            if type(account) is not str or str(UUID(account))!=account:raise ValueError()
        except (ValueError,TypeError,AttributeError):raise ApiError(502,'Invalid account identity') from None
        if type(name) is not str or not name.strip() or any(ord(c)<32 for c in name):
            raise ApiError(502,'Invalid account display name')
        matching=[r for r in state['inventory'] if type(r) is dict and r.get('character_id')==character_id]
        if not matching:raise ApiError(403,'Character is not owned by this account')
        if len(matching)!=1:raise ApiError(502,'Ambiguous owned character')
        level=matching[0].get('level')
        if type(level) is not int or not 1<=level<=1000:raise ApiError(502,'Invalid character level')
        return account,' '.join(name.split())[:22],level

@dataclass(frozen=True)
class Binding:
    account: str
    character: int
    level: int
    room: str
    token: str = field(repr=False)
    expires: float

class AccountRoomBridge:
    def __init__(self, authority=None, clock=time.monotonic):
        self.authority=authority or AccountAuthority()
        self.clock=clock
        self.service=RoomService()
        self.bindings={}
        self.lock=threading.RLock()

    def _prune(self):
        # Caller holds self.lock. Remove expired auth leases as well as demo sessions.
        for player,binding in list(self.bindings.items()):
            room=self.service.rooms.get(binding.room)
            if room is None:
                self.bindings.pop(player,None);continue
            with room.condition:
                room.expire_locked()
                if player in room.players and self.clock()>=binding.expires:
                    self.service.leave(dict(room=binding.room,playerId=player,token=binding.token))
                if player not in room.players:self.bindings.pop(player,None)
        for name,room in list(self.service.rooms.items()):
            with room.condition:
                if not room.players:self.service.rooms.pop(name,None)

    def _binding(self, data):
        player=data.get('playerId')
        if type(player) is not str:raise ApiError(401,'Room session required')
        token=data.get('token')
        if type(token) is not str or not token.isascii() or not 1<=len(token)<=256:
            raise ApiError(401,'Valid room credential required')
        with self.lock:
            binding=self.bindings.get(player)
            if not binding or binding.room!=data.get('room') or self.clock()>=binding.expires:
                raise ApiError(401,'Reauthenticate the account to join again')
            # RoomService additionally checks the unguessable room token in constant time.
            return binding

    def _state(self, state):
        # Never expose persistent backend IDs, account credentials, or room tokens to peers.
        with self.lock:
            players=[]
            for player in state['players']:
                binding=self.bindings.get(player['id'])
                if binding and self.clock()<binding.expires:
                    players.append({**player,'characterId':binding.character,'level':binding.level})
            return {**state,'players':players}

    def join(self, data, bearer):
        if type(data) is not dict or set(data)!={'room','characterId'}:
            raise ApiError(400,'Expected room and characterId only')
        room_name=data['room']
        from .prototype import ROOM_PATTERN
        if type(room_name) is not str or not ROOM_PATTERN.fullmatch(room_name):
            raise ApiError(400,'Invalid room name')
        account,name,level=self.authority.verify(bearer,data['characterId'])
        with self.lock:
            self._prune()
            if any(b.account==account for b in self.bindings.values()):
                raise ApiError(409,'Account already has an active room session')
            if room_name not in self.service.rooms and len(self.service.rooms)>=MAX_ROOMS:
                raise ApiError(503,'Room limit reached')
            joined=self.service.join({'room':room_name,'name':name})
            self.bindings[joined['playerId']]=Binding(account,data['characterId'],level,
                room_name,joined['token'],self.clock()+AUTH_LEASE)
            return {**joined,'protocol':'private-town-bridge-v1','photonCompatible':False,
                    'authLeaseSeconds':AUTH_LEASE,'state':self._state(joined['state'])}

    def action(self, action, data):
        fields={'poll':{'room','playerId','token','since'},'move':{'room','playerId','token','x','y'},
                'heartbeat':{'room','playerId','token'},'leave':{'room','playerId','token'}}
        if action not in fields:raise ApiError(404,'Unknown bridge operation')
        if type(data) is not dict or set(data)!=fields[action]:raise ApiError(400,'Invalid bridge fields')
        self._binding(data)
        result=getattr(self.service,action)(data)
        if action=='leave':
            with self.lock:self.bindings.pop(data['playerId'],None)
        else:
            # A long poll may outlive its authorization lease.
            self._binding(data)
        if 'state' in result:result={**result,'state':self._state(result['state'])}
        return result

class BridgeHandler(TownHandler):
    def log_message(self,*args):
        pass  # Do not log incoming credentials or request metadata.

    def do_GET(self):
        if self.path=='/health':
            self._json(200,{'ok':True,'protocol':'private-town-bridge-v1','photonCompatible':False,
                            'nativeIntegration':'not-implemented','databaseWrites':False})
        else:self._json(404,{'error':'Not found'})

    def do_POST(self):
        if not self._origin_ok():self._json(403,{'error':'Cross-origin requests disabled'});return
        try:
            if self.headers.get('Content-Type','').split(';',1)[0].lower()!='application/json':
                raise ApiError(415,'JSON required')
            length=int(self.headers.get('Content-Length','0'))
            if not 1<=length<=4096:raise ApiError(413,'Invalid request size')
            data=json.loads(self.rfile.read(length))
            if type(data) is not dict:raise ApiError(400,'JSON object required')
            bridge=self.server.bridge
            if self.path=='/bridge/v1/join':
                auth=self.headers.get('Authorization','')
                if not auth.startswith('Bearer '):raise ApiError(401,'Account credential required')
                result=bridge.join(data,auth[7:])
            elif self.path.startswith('/bridge/v1/'):
                result=bridge.action(self.path[len('/bridge/v1/'):],data)
            else:raise ApiError(404,'Not found')
            self._json(200,result)
        except ApiError as error:self._json(error.status,{'error':error.message})
        except (ValueError,UnicodeDecodeError):self._json(400,{'error':'Invalid JSON request'})

def make_server(port=8766,authority=None):
    server=ThreadingHTTPServer(('127.0.0.1',port),BridgeHandler)
    server.daemon_threads=True
    server.bridge=AccountRoomBridge(authority)
    return server

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--port',type=int,default=8766)
    args=parser.parse_args();server=make_server(args.port)
    print('Loopback account-bound Town bridge; native/Photon integration is not implemented. No database writes.')
    try:server.serve_forever()
    except KeyboardInterrupt:pass
    finally:server.server_close()
