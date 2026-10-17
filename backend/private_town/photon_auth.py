"""Local Photon custom-auth provider. Does not implement Photon room transport.

Run behind a TLS reverse proxy before accepting device account credentials.
The callback is for a separately installed Photon NameServer, never a client.
"""
from __future__ import annotations
import argparse
from dataclasses import dataclass, field
import hashlib
import hmac
import json
import os
import re
import secrets
import threading
import time
from urllib.parse import parse_qs, urlsplit
from .bridge import AccountAuthority, ApiError
from .prototype import TownHandler, ThreadingHTTPServer

TOKEN = re.compile(r'[A-Za-z0-9_-]{43}\Z')

@dataclass(frozen=True)
class Grant:
    user: str
    name: str
    character: int
    level: int
    expires: float
    digest: str = field(repr=False)

class PhotonAuthority:
    def __init__(self, identity_key, callback_key, authority=None, clock=time.monotonic,
                 ttl=45, capacity=1024):
        if type(identity_key) is not bytes or len(identity_key)<32:
            raise ValueError('Identity key requires at least 32 bytes')
        if type(callback_key) is not str or not TOKEN.fullmatch(callback_key):
            raise ValueError('Callback key requires a token_urlsafe(32) value')
        if not 1<=ttl<=120 or not 1<=capacity<=10000:raise ValueError('Invalid limits')
        self.identity_key=identity_key
        self.callback_key=callback_key
        self.authority=authority or AccountAuthority()
        self.clock=clock
        self.ttl=ttl
        self.capacity=capacity
        self.grants={}
        self.lock=threading.Lock()

    def issue(self, data, bearer):
        if type(data) is not dict or set(data)!={'characterId'}:
            raise ApiError(400,'Expected characterId only')
        account,name,level=self.authority.verify(bearer,data['characterId'])
        user='sao_'+hmac.new(self.identity_key,account.encode('ascii'),hashlib.sha256).hexdigest()
        ticket=secrets.token_urlsafe(32)
        digest=hashlib.sha256(ticket.encode('ascii')).hexdigest()
        with self.lock:
            now=self.clock()
            self.grants={k:v for k,v in self.grants.items() if v.expires>now}
            # One pending identity grant: reissuing invalidates that account's older tickets.
            self.grants.pop(user,None)
            if len(self.grants)>=self.capacity:raise ApiError(503,'Ticket capacity reached')
            self.grants[user]=Grant(user,name,data['characterId'],level,now+self.ttl,digest)
        return {'username':user,'token':ticket,'expiresIn':self.ttl,'authenticationType':0}

    def authenticate(self, parameters):
        # Static Photon CustomAttributes override client parameters in NameServer.
        if type(parameters) is not dict or set(parameters)!={'bridgeKey','username','token'}:
            return {'ResultCode':3,'Message':'Invalid authentication parameters'}
        key=parameters['bridgeKey'];user=parameters['username'];ticket=parameters['token']
        if (type(key) is not str or not TOKEN.fullmatch(key)
            or not hmac.compare_digest(key,self.callback_key)):
            return {'ResultCode':2,'Message':'Authentication rejected'}
        if (type(user) is not str or not re.fullmatch(r'sao_[0-9a-f]{64}',user)
            or type(ticket) is not str or not TOKEN.fullmatch(ticket)):
            return {'ResultCode':2,'Message':'Authentication rejected'}
        with self.lock:
            grant=self.grants.get(user)
            if grant and grant.expires<=self.clock():
                self.grants.pop(user,None);grant=None
            if not grant or not hmac.compare_digest(grant.digest,hashlib.sha256(ticket.encode('ascii')).hexdigest()):
                return {'ResultCode':2,'Message':'Authentication rejected'}
            # Retry-safe during the short lease. Photon issues its own server-switch token.
            return {'ResultCode':1,'UserId':grant.user,'Nickname':grant.name,
                    'AuthCookie':{'characterId':grant.character,'level':grant.level}}

class PhotonAuthHandler(TownHandler):
    def log_message(self,*args):pass

    def _json(self,code,response):
        raw=json.dumps(response,separators=(',',':')).encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type','application/json; charset=utf-8')
        self.send_header('Content-Length',str(len(raw)))
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Content-Type-Options','nosniff')
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):
        if len(self.path)>4096:self._json(414,{'error':'Request too long'});return
        parsed=urlsplit(self.path)
        if parsed.path=='/health' and not parsed.query:
            self._json(200,{'ok':True,'component':'photon-custom-auth','roomTransport':False});return
        if parsed.path!='/photon/auth':self._json(404,{'error':'Not found'});return
        try:
            values=parse_qs(parsed.query,keep_blank_values=True,strict_parsing=True,max_num_fields=8)
            if any(len(v)!=1 for v in values.values()):raise ValueError()
            result=self.server.authority.authenticate({k:v[0] for k,v in values.items()})
        except ValueError:result={'ResultCode':3,'Message':'Invalid authentication parameters'}
        self._json(200,result)

    def do_POST(self):
        # No browser access. Devices must reach this through a TLS endpoint.
        if self.headers.get('Origin') is not None:
            self._json(403,{'error':'Browser requests disabled'});return
        try:
            if self.path!='/v1/photon/tickets':raise ApiError(404,'Not found')
            if self.headers.get('Transfer-Encoding'):raise ApiError(400,'Transfer encoding unsupported')
            if self.headers.get('Content-Type','').split(';',1)[0].lower()!='application/json':
                raise ApiError(415,'JSON required')
            sizes=self.headers.get_all('Content-Length',[])
            if len(sizes)!=1:raise ApiError(400,'Content length required')
            length=int(sizes[0])
            if not 1<=length<=1024:raise ApiError(413,'Invalid request size')
            auths=self.headers.get_all('Authorization',[])
            if len(auths)!=1 or not auths[0].startswith('Bearer '):
                raise ApiError(401,'Account credential required')
            data=json.loads(self.rfile.read(length))
            self._json(200,self.server.authority.issue(data,auths[0][7:]))
        except ApiError as error:self._json(error.status,{'error':error.message})
        except (ValueError,UnicodeDecodeError):self._json(400,{'error':'Invalid request'})

def make_server(identity_key,callback_key,port=8767,authority=None,clock=time.monotonic):
    auth=PhotonAuthority(identity_key,callback_key,authority,clock)
    server=ThreadingHTTPServer(('127.0.0.1',port),PhotonAuthHandler)
    server.daemon_threads=True
    server.authority=auth
    return server

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port',type=int,default=8767)
    args=parser.parse_args()
    # Provision independently; never commit keys or accept them on the command line.
    identity=os.environ.pop('SAOMD_PHOTON_IDENTITY_KEY','')
    callback=os.environ.pop('SAOMD_PHOTON_CALLBACK_KEY','')
    if not TOKEN.fullmatch(identity):parser.error('Set SAOMD_PHOTON_IDENTITY_KEY to token_urlsafe(32)')
    server=make_server(identity.encode('ascii'),callback,args.port)
    print('Photon custom-auth provider on loopback. Requires separate Photon server and TLS proxy.')
    try:server.serve_forever()
    except KeyboardInterrupt:pass
    finally:server.server_close()

if __name__=='__main__':main()
