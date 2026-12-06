import test from 'node:test';
import assert from 'node:assert/strict';
import {parseRegistration, publicPlayer, parseManifestRequest, safePath, manifestFor} from '../supabase/functions/saomd-bootstrap/contract.mjs';
const credential = Buffer.alloc(32, 0x42).toString('base64url');

test('canonical 32-byte credential and strict registration request', () => {
 assert.equal(parseRegistration({credential,protocol:1,client_build:555}).credential,credential);
 for (const bad of ['',credential+'x','a'.repeat(43),'___'.repeat(14)+'_','X'.repeat(43)])
  assert.throws(()=>parseRegistration({credential:bad,protocol:1,client_build:555}));
 assert.throws(()=>parseRegistration({credential,protocol:1,client_build:555,diamonds:9999}));
 assert.throws(()=>parseRegistration({credential,protocol:2,client_build:555}));
});
test('response contains public identity only',()=>{
 const response=publicPlayer({id:'uuid',player_code:'SAO-ABC',token_sha256:'secret'},true);
 assert.deepEqual(Object.keys(response).sort(), ['client_build','created','player_code','player_id','protocol']);
 assert.equal(JSON.stringify(response).includes('secret'),false);
});
test('manifest request validates build and channel',()=>{
 assert.deepEqual(parseManifestRequest(new URL('https://x/manifest?build=555&channel=pilot')),{build:555,channel:'pilot'});
 for (const query of ['?build=0','?build=foobar','?build=555&channel=other','?build=555&channel=../../x'])
  assert.throws(()=>parseManifestRequest(new URL('https://x/manifest'+query)));
});
test('paths reject traversal and unsupported characters',()=>{
 for (const p of ['/x','a/../b','a/./b','a//b','a\\b','https://host/secret','a?b'])
  assert.throws(()=>safePath(p));
 assert.equal(safePath('gacha/20057/scout_top_s.png'),'gacha/20057/scout_top_s.png');
});
test('empty release is no-op',()=>assert.deepEqual(manifestFor(null,[]).files,[]));
test('published manifest has pinned size, hash, and HTTPS URL',()=>{
 const m=manifestFor({revision:17,required:false,min_client_build:555,max_client_build:null},[
 {logical_path:'gacha/20057/scout_top_s.png',storage_key:'revision-17/gacha/scout_top_s.png',sha256:'a'.repeat(64),byte_size:901,media_type:'image/png'}]);
 assert.equal(m.revision,17);assert.equal(m.total_download_bytes,901);assert.equal(m.files[0].sha256,'a'.repeat(64));
 assert.match(m.files[0].url,/^https:\/\/dwttylsjxqgpukszxayf\.supabase\.co\/storage\/v1\/object\/public\/saomd-content\//);
 assert.throws(()=>manifestFor({revision:17},[{logical_path:'a',storage_key:'../../evil',byte_size:1,sha256:'a'.repeat(64)}]));
});
