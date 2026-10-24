import {test} from 'node:test';
import assert from 'node:assert/strict';
import {indexCatalog,authorized,sha256} from '../supabase/functions/saomd-original-assets/contract.mjs';
const hash='a'.repeat(64);
const file={sha256:hash,md5:'b'.repeat(32),byte_size:5,storage_key:'build510-startup-v1/'+hash,aliases:['/assets/en/abc/test.csb']};
const plan=()=>({schema:1,scope:'exact-original-startup-ui-subset',complete_native_release:false,total_bytes:5,files:[structuredClone(file)]});
test('only listed exact aliases resolve; absent content stays absent',()=>{
 const index=indexCatalog(plan());assert.equal(index.aliases.get(file.aliases[0]).sha256,hash);
 assert.equal(index.aliases.get('/assets/en/data/adventure_story_content.bin'),undefined);
});
test('rejects fabricated complete releases, traversal and inconsistent metadata',()=>{
 for(const mutate of [p=>p.complete_native_release=true,p=>p.files[0].aliases=['/assets/en/../secret'],p=>p.files[0].aliases=['/assets/en/%2e/test'],p=>p.files[0].byte_size=0,p=>p.total_bytes=6,p=>p.files[0].storage_key='other']){
  const p=plan();mutate(p);assert.throws(()=>indexCatalog(p));
 }
});
test('upload authorization is bounded, hashed and revocable',async()=>{
 const token='c'.repeat(64),digest=await sha256(new TextEncoder().encode(token));
 const config={enabled:true,sha256:digest,expires_at:100};
 assert.equal(await authorized('Bearer '+token,config,99),true);
 assert.equal(await authorized('Bearer '+token,config,100),false);
 assert.equal(await authorized('Bearer '+hash,config,99),false);
 assert.equal(await authorized('Bearer '+token,{...config,enabled:false},99),false);
 assert.equal(await authorized(null,config,99),false);
});
