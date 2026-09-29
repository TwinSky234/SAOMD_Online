import assert from 'node:assert/strict';
import {test} from 'node:test';
import {selectR5OwnedUiPointers as select} from '../client/r5_scoped_pointer_projection.mjs';
const k=(master,n,lev)=>({master_character_id:master,
 backend_owned_id:n,local_pointer_identity_candidate_id:n,
 authoritative_display_level:lev});
const plan=(...entries)=>({scope:'r5-owned-scene-offline-plan-only',build:555,
 androidUiImplemented:false,sharedGlobalRosterModified:false,backendWritten:false,
 scoutEnabled:false,backendSnapshotRequired:true,nativeReceiverRva:'0x11abc4c',
 expectedVisibleCount:entries.length,visible:entries});
const native=(master,key)=>({master_character_id:master,pointerKey:key,pointerHandle:{key}});
test('one server-owned Kirito produces one pointer from 952 native rows, level remains server level1',()=>{
 const input=[native(11001,'k')];
 for(let i=1;i<=951;i++) input.push(native(300000+i,'d'+i));
 const original=JSON.stringify(input);
 const p=select(plan(k(11001,11,1)),input);
 assert.equal(p.expectedCount,1);
 assert.equal(p.excludedUnownedSourceCount,951);
 assert.equal(p.entries[0].master_character_id,11001);
 assert.equal(p.entries[0].authoritative_display_level,1);
 assert.equal(JSON.stringify(input),original);
 assert.equal(p.sourceVectorMutationAllowed,false);
 assert.equal(p.levelOverlayImplemented,false); // not same as native rendering of levels
});
test('after earning Asuna both remain owned, native UI order preserved even if reversed',()=>{
 const p=select(plan(k(11001,11,1),k(12001,12,7)),[
  native(12001,'a'),native(13001,'unowned'),native(11001,'k')]);
 assert.deepEqual(p.entries.map(r=>r.master_character_id),[12001,11001]);
 assert.equal(p.expectedCount,2);
});
test('fail closed when valid server-owned master is absent from native list',()=>{
 assert.throws(()=>select(plan(k(11001,11,1),k(12001,12,7)),[native(11001,'k')]),/refuse partial/);
});
test('reject duplicate native candidates for an owned master',()=>{
 assert.throws(()=>select(plan(k(11001,11,1)),[native(11001,'k'),native(11001,'k2')]),/duplicate native/);
});
test('reject repeated pointer identities in the source list',()=>{
 assert.throws(()=>select(plan(k(11001,11,1)),[native(11001,'same'),native(13001,'same')]),/reused native object/);
});
test('incomplete/empty/wrong source plan is never treated as authorization',()=>{
 assert.throws(()=>select(plan(),[native(11001,'k')]),/incomplete/);
 assert.throws(()=>select({...plan(k(11001,11,1)),expectedVisibleCount:952},[native(11001,'k')]),/incomplete/);
 assert.throws(()=>select({...plan(k(11001,11,1)),nativeReceiverRva:'0xdda7f0'},[native(11001,'k')]),/incomplete/);
 assert.throws(()=>select(plan(k(11001,11,1)),[]),/invalid full/);
});
test('malformed native candidate is rejected, not silently discarded',()=>{
 assert.throws(()=>select(plan(k(11001,11,1)),[{master_character_id:11001,pointerKey:'',pointerHandle:{}}]),/malformed/);
 assert.throws(()=>select(plan(k(11001,11,1)),[{master_character_id:11001,pointerKey:'k'}]),/malformed/);
});
test('reject multiple owned copies incorrectly duplicated at native-master selection',()=>{
 assert.throws(()=>select(plan(k(11001,11,1),k(11001,12,2)),[native(11001,'k')]),/ambiguous/);
});
test('returned transient plan and rows are immutable',()=>{
 const p=select(plan(k(11001,11,1)),[native(11001,'k')]);
 assert.ok(Object.isFrozen(p));assert.ok(Object.isFrozen(p.entries));assert.ok(Object.isFrozen(p.entries[0]));
 assert.equal(p.backendWritten,false);assert.equal(p.nativeSaveModified,false);
});
