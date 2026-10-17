import json
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request,urlopen
from backend.private_town.bridge import AccountAuthority,AccountRoomBridge,ApiError,make_server

A='a'*40
B='b'*40
ID_A='11111111-1111-4111-8111-111111111111'
ID_B='22222222-2222-4222-8222-222222222222'
def snapshot(token):
    if token not in (A,B):raise ApiError(401,'Unknown test identity')
    return dict(version=1,scope='wallet-and-characters',complete=True,
        player=dict(id=ID_A if token==A else ID_B,display_name='Kirito' if token==A else 'Asuna'),
        inventory=[dict(character_id=11001 if token==A else 12001,level=7,native_id=1)])

class BridgeTests(unittest.TestCase):
    def setUp(self):
        self.now=100
        self.bridge=AccountRoomBridge(AccountAuthority(request=snapshot),clock=lambda:self.now)
    def join(self,token=A,character=11001):
        return self.bridge.join(dict(room='town-1',characterId=character),token)
    @staticmethod
    def credentials(join):
        return dict(room='town-1',playerId=join['playerId'],token=join['token'])
    def test_identity_ownership_and_private_room_credentials(self):
        a=self.join();b=self.join(B,12001)
        self.assertFalse(a['photonCompatible'])
        polled=self.bridge.action('poll',{**self.credentials(a),'since':-1})
        self.assertEqual({p['characterId'] for p in polled['state']['players']},{11001,12001})
        text=json.dumps(polled)
        for secret in [A,B,ID_A,ID_B,a['token'],b['token']]:self.assertNotIn(secret,text)
        with self.assertRaises(ApiError):self.join(A,12001)
    def test_two_distinct_account_sessions_move_and_leave(self):
        a=self.join();b=self.join(B,12001);ac=self.credentials(a);bc=self.credentials(b)
        self.bridge.action('move',{**ac,'x':500,'y':450})
        state=self.bridge.action('poll',{**bc,'since':-1})['state']
        player=next(p for p in state['players'] if p['id']==a['playerId'])
        self.assertEqual((player['x'],player['y']),(500,450))
        self.bridge.action('leave',ac)
        self.assertEqual(len(self.bridge.action('poll',{**bc,'since':-1})['state']['players']),1)
    def test_forged_account_name_and_duplicate_account_are_rejected(self):
        with self.assertRaises(ApiError):self.bridge.join(dict(room='town-1',characterId=11001,name='Other'),A)
        self.join()
        with self.assertRaises(ApiError):self.join()
    def test_swapped_local_token_and_expired_account_lease_rejected(self):
        a=self.join();b=self.join(B,12001);ac=self.credentials(a)
        with self.assertRaises(ApiError):self.bridge.action('heartbeat',{**ac,'token':b['token']})
        with self.assertRaises(ApiError):self.bridge.action('heartbeat',{**ac,'token':'\u2603'})
        self.now+=301
        with self.assertRaises(ApiError):self.bridge.action('heartbeat',ac)
        fresh=self.join()
        self.assertNotEqual(fresh['playerId'],a['playerId'])
    def test_incomplete_or_ambiguous_backend_snapshot_rejected(self):
        for kind in ('incomplete','duplicate','wrong-scope'):
            state=snapshot(A)
            if kind=='incomplete':state['complete']=False
            elif kind=='duplicate':state['inventory']*=2
            else:state['scope']='other'
            authority=AccountAuthority(request=lambda token:state)
            with self.subTest(kind=kind),self.assertRaises(ApiError):authority.verify(A,11001)
    def test_invalid_room_does_not_contact_account_service(self):
        def fail(token):raise AssertionError('must validate room first')
        bridge=AccountRoomBridge(AccountAuthority(request=fail))
        with self.assertRaises(ApiError):bridge.join(dict(room='../bad',characterId=11001),A)
    def test_backend_transport_is_only_bounded_authenticated_get(self):
        authority=AccountAuthority();calls=[]
        class Reply:
            def __enter__(self):return self
            def __exit__(self,*args):pass
            def read(self,maximum):
                self.maximum=maximum
                return json.dumps(snapshot(A)).encode()
        class Opener:
            def open(self,request,timeout):
                calls.append((request,timeout));return Reply()
        authority.opener=Opener()
        self.assertEqual(authority.verify(A,11001)[0],ID_A)
        request,timeout=calls[0]
        self.assertEqual(request.get_method(),'GET');self.assertIsNone(request.data)
        self.assertEqual(request.full_url,'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api/v1/player-state')
        self.assertEqual(request.get_header('Authorization'),'Bearer '+A)
        self.assertEqual(timeout,8)
    def test_backend_authentication_errors_do_not_leak_details(self):
        authority=AccountAuthority()
        class Opener:
            def open(self,*args,**kwargs):raise HTTPError('private-url',401,'secret-detail',{},None)
        authority.opener=Opener()
        with self.assertRaises(ApiError) as error:authority.verify(A,11001)
        self.assertEqual(error.exception.status,401)
        self.assertNotIn('secret-detail',error.exception.message)

class HTTPBridgeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server=make_server(0,AccountAuthority(request=snapshot))
        cls.thread=threading.Thread(target=cls.server.serve_forever,daemon=True);cls.thread.start()
    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown();cls.server.server_close();cls.thread.join(timeout=3)
    def setUp(self):
        self.server.bridge=AccountRoomBridge(AccountAuthority(request=snapshot))
    def request(self,path,data,token=None):
        headers={'Content-Type':'application/json'}
        if token:headers['Authorization']='Bearer '+token
        req=Request(f'http://127.0.0.1:{self.server.server_port}'+path,json.dumps(data).encode(),headers=headers)
        try:
            with urlopen(req,timeout=3) as response:return response.status,json.loads(response.read())
        except HTTPError as error:return error.code,json.loads(error.read())
    def test_account_join_over_http_and_unauthenticated_demo_route_rejected(self):
        self.assertEqual(self.request('/bridge/v1/join',dict(room='town-http',characterId=11001))[0],401)
        status,joined=self.request('/bridge/v1/join',dict(room='town-http',characterId=11001),A)
        self.assertEqual(status,200);self.assertEqual(joined['state']['players'][0]['name'],'Kirito')
        self.assertEqual(self.request('/api/join',dict(room='town-http',name='Guest'))[0],404)
        self.assertEqual(self.request('/bridge/v1/reward',{})[0],404)
    def test_two_account_http_round_trip(self):
        a=self.request('/bridge/v1/join',dict(room='town-http',characterId=11001),A)[1]
        b=self.request('/bridge/v1/join',dict(room='town-http',characterId=12001),B)[1]
        ac=dict(room='town-http',playerId=a['playerId'],token=a['token'])
        bc=dict(room='town-http',playerId=b['playerId'],token=b['token'])
        self.assertEqual(self.request('/bridge/v1/move',{**ac,'x':700,'y':420})[0],200)
        status,polled=self.request('/bridge/v1/poll',{**bc,'since':-1})
        self.assertEqual(status,200)
        actor=next(p for p in polled['state']['players'] if p['id']==a['playerId'])
        self.assertEqual((actor['x'],actor['y']),(700,420))
        self.assertEqual(self.request('/bridge/v1/leave',ac)[0],200)
        self.assertEqual(len(self.request('/bridge/v1/poll',{**bc,'since':-1})[1]['state']['players']),1)

if __name__=='__main__':unittest.main()
