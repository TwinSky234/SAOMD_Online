import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {defaultScoutPath,defaultScoutResponse} from './default_scout_asset.mjs';
test('exact pinned JPEG downloads through GET without changing the PNG manifest',async()=>{
 assert.equal(defaultScoutPath,'banner-preview/dream_stage_default.jpg');
 const r=defaultScoutResponse('GET'),b=Buffer.from(await r.arrayBuffer());
 assert.equal(r.status,200);assert.equal(r.headers.get('Content-Type'),'image/jpeg');assert.equal(b.length,232227);
 assert.equal(createHash('sha256').update(b).digest('hex'),'190c0bd538c4072d7954637730f81b65ed4d830e09fee7e277d1d72d6f3f3f71');
 assert.equal(r.headers.get('X-Content-SHA256'),createHash('sha256').update(b).digest('hex'));
});
test('HEAD reports the same pin without bytes and writes are rejected',async()=>{
 const r=defaultScoutResponse('HEAD');assert.equal((await r.arrayBuffer()).byteLength,0);assert.equal(r.headers.get('Content-Length'),'232227');
 for(const method of ['POST','PUT','DELETE'])assert.throws(()=>defaultScoutResponse(method));
});
