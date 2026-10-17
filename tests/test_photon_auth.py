import json
import threading
import unittest
from urllib.parse import urlencode
from urllib.request import Request, urlopen
from backend.private_town.bridge import AccountAuthority, ApiError
from backend.private_town.photon_auth import PhotonAuthority, make_server

ACCOUNT='11111111-1111-4111-8111-111111111111'
BEARER='a'*43
CALLBACK='b'*43
def snapshot(token):
    if token!=BEARER:raise ApiError(401,'Rejected')
    return {'version':1,'scope':'wallet-and-characters','complete':True,
            'player':{'id':ACCOUNT,'display_name':'Kirito'},
            'inventory':[{'character_id':11001,'level':7}]}

class PhotonAuthTests(unittest.TestCase):
    def setUp(self):
        self.now=100
        self.auth=PhotonAuthority(b'i'*32,CALLBACK,AccountAuthority(snapshot),lambda:self.now)
    def issue(self):return self.auth.issue({'characterId':11001},BEARER)
    def callback(self,ticket,**overrides):
        return self.auth.authenticate({'bridgeKey':CALLBACK,'username':ticket['username'],
                                      'token':ticket['token'],**overrides})
    def test_success_and_retry_with_no_account_credential_exposure(self):
        ticket=self.issue();reply=self.callback(ticket)
        self.assertEqual(reply['ResultCode'],1)
        self.assertEqual(reply,self.callback(ticket))
        self.assertEqual(reply['AuthCookie'],{'characterId':11001,'level':7})
        for private in (BEARER,ACCOUNT):self.assertNotIn(private,json.dumps([ticket,reply]))
        self.assertNotIn(ticket['token'],repr(self.auth.grants))
    def test_expiry_and_reissue(self):
        old=self.issue();new=self.issue()
        self.assertEqual(old['username'],new['username'])
        self.assertEqual(self.callback(old)['ResultCode'],2)
        self.now+=45
        self.assertEqual(self.callback(new)['ResultCode'],2)
        self.assertEqual(len(self.auth.grants),0)
    def test_wrong_key_forged_ticket_and_identity(self):
        ticket=self.issue()
        for overrides in ({'bridgeKey':'z'*43},{'token':'z'*43},{'username':'sao_'+'0'*64},
                          {'bridgeKey':'☃'},{'token':None}):
            self.assertEqual(self.callback(ticket,**overrides)['ResultCode'],2)
        self.assertEqual(self.auth.authenticate({})['ResultCode'],3)
    def test_unowned_and_forged_fields(self):
        for data in ({'characterId':12001},{'characterId':True},
                     {'characterId':11001,'name':'Admin'}):
            with self.assertRaises(ApiError):self.auth.issue(data,BEARER)
        with self.assertRaises(ApiError):self.auth.issue({'characterId':11001},'wrong')
        self.assertEqual(self.auth.grants,{})
    def test_stable_private_pseudonym_key(self):
        a=self.issue()
        other=PhotonAuthority(b'j'*32,CALLBACK,AccountAuthority(snapshot))
        self.assertNotEqual(a['username'],other.issue({'characterId':11001},BEARER)['username'])
    def test_http_ticket_and_photon_callback(self):
        server=make_server(b'i'*32,CALLBACK,0,AccountAuthority(snapshot),lambda:self.now)
        thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        base='http://127.0.0.1:'+str(server.server_port)
        try:
            req=Request(base+'/v1/photon/tickets',data=b'{"characterId":11001}',
                        headers={'Content-Type':'application/json','Authorization':'Bearer '+BEARER})
            with urlopen(req,timeout=3) as response:
                self.assertEqual(response.headers['Cache-Control'],'no-store')
                ticket=json.load(response)
            query=urlencode({'bridgeKey':CALLBACK,'username':ticket['username'],'token':ticket['token']})
            with urlopen(base+'/photon/auth?'+query,timeout=3) as response:
                self.assertEqual(json.load(response)['ResultCode'],1)
            with urlopen(base+'/photon/auth?'+query+'&token=duplicate',timeout=3) as response:
                self.assertEqual(json.load(response)['ResultCode'],3)
        finally:server.shutdown();server.server_close();thread.join(3)

if __name__=='__main__':unittest.main()
