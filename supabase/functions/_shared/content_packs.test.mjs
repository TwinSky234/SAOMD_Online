import test from 'node:test';
import assert from 'node:assert/strict';
import {contentPlan,missingContent} from './content_packs.mjs';
const h='a'.repeat(64),now='2026-11-01T00:00:00Z';
const file=(name='shared.png',hash=h)=>({path:'en/'+name,sha256:hash,bytes:10});
const pack=(id,kind='main',change={})=>({id,kind,revision:1,min_client_build:609,max_client_build:699,
 enabled:true,source_sha256:h,dependencies_verified:true,dependencies:[],files:[file()],
 starts_at:null,ends_at:null,...change});
const event=(id,change={})=>pack(id,'event',{starts_at:'2026-11-01T08:00:00+08:00',ends_at:'2026-11-02T08:00:00+08:00',...change});
test('only permanent content and current dated events are selected at server time',()=>{
 const p=contentPlan([pack('main'),pack('tutorial','tutorial'),event('current'),event('future',{starts_at:'2026-11-03T00:00:00Z',ends_at:'2026-11-04T00:00:00Z'}),event('expired',{starts_at:'2026-10-01T00:00:00Z',ends_at:now}),event('disabled',{enabled:false})],now,609);
 assert.deepEqual(p.packs.map(p=>p.id),['current','main','tutorial']);assert.equal(p.total_bytes,10);
 assert.equal(p.next_change_at,'2026-11-02T00:00:00.000Z');assert.equal(p.cache_deletion_authorized,false);
});
test('end is exclusive and shared resources survive event expiry',()=>{
 const p=contentPlan([pack('main'),event('ended',{ends_at:now,starts_at:'2026-10-31T00:00:00Z'})],now,609);
 assert.deepEqual(p.files[0].packs,['main']);assert.equal(p.files.length,1);
});
test('required dependency must itself be active, verified and build-compatible',()=>{
 const p=contentPlan([pack('core','core',{min_client_build:650}),pack('main','main',{dependencies:['core']}),event('unverified',{dependencies_verified:false})],now,609);
 assert.deepEqual(p.files,[]);assert(p.blocked.some(x=>x.id==='main'));assert(p.blocked.some(x=>x.reason==='unverified-dependencies'));
});
test('missing dependency and cycle cannot publish a partial event',()=>{
 const p=contentPlan([event('missing',{dependencies:['absent']}),event('a',{dependencies:['b']}),event('b',{dependencies:['a']})],now,609);
 assert.deepEqual(p.packs,[]);assert(p.blocked.some(x=>x.reason==='dependency-cycle'));
});
test('only changed or missing verified files need a transfer',()=>{
 const p=contentPlan([pack('main','main',{files:[file(),file('new.png'),file('updated.png')]})],now,609);
 assert.deepEqual(missingContent(p,[file(),file('updated.png','b'.repeat(64))]).files.map(f=>f.path),['en/new.png','en/updated.png']);
 assert.equal(missingContent(p,p.files).total_bytes,0);
 assert.equal(missingContent(p,[]).total_bytes,30);
});
test('reject conflicting active versions and unsafe resource paths',()=>{
 assert.throws(()=>contentPlan([pack('main'),event('bad',{files:[file('shared.png','b'.repeat(64))]})],now,609),/Conflicting/);
 for(const name of ['../save','foo/../../save','/tmp','x\\y','x%2fy','foo//bar'])assert.throws(()=>contentPlan([pack('bad','main',{files:[file(name)]})],now,609));
 assert.throws(()=>contentPlan([pack('bad','main',{files:[{...file(),url:'https://unexpected.invalid/asset'}]})],now,609));
});
test('no undated event, assumed local timezone or unverified empty pack',()=>{
 assert.throws(()=>contentPlan([pack('bad','event')],now,609));
 assert.throws(()=>contentPlan([pack('main')],'2026-11-01T00:00:00',609));
 assert.throws(()=>contentPlan([pack('bad','main',{files:[]})],now,609));
 assert.deepEqual(contentPlan([pack('pending','main',{files:[],dependencies_verified:false})],now,609).files,[]);
});
