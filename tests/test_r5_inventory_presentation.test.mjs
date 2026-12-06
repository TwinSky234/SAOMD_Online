import assert from 'node:assert/strict';
import {test} from 'node:test';
import {createR5InventoryPresentation as present} from '../client/r5_inventory_presentation.mjs';
const row=(m,k)=>({masterId:m,pointerKey:k,pointerHandle:{k}});
const char=(m,b,l,name)=>({masterId:m,backendOwnedId:b,authoritativeLevel:l,rarity:1,copies:1,name,sprite_image:'native_original'});
const s=(...entries)=>({scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:entries.length,entries,
 party:[{slot:1,masterId:entries[0].masterId}],
 favoriteMasterId:entries[0].masterId,formationRevision:1,
 nativeSaveModified:false,backendWritten:false,scoutEnabled:false,chargedDrawsEnabled:false});
const k=()=>char(11001,68996,1,'Kirito');
test('starter owned inventory shows ONLY Kirito and uses server Level1, not generated level70',()=>{
 const native=[row(11001,'original-kirito'),...Array.from({length:951},(_,i)=>row(200000+i,'unowned'+i))];
 const o=present(s(k()),native,[]);
 assert.equal(o.ownedInventoryCount,1);assert.equal(o.fullInventoryCardCount,1);
 assert.equal(o.fullInventoryCards[0].masterCharacterId,11001);
 assert.equal(o.fullInventoryCards[0].serverCharacterLevel,1);
 assert.equal(o.originalGlobalObjectCount,952);assert.equal(o.excludedUnownedObjectCount,951);
 assert.equal(o.eligibleMemberSelectionCount,0);
 assert.deepEqual(o.party,[{slot:1,masterCharacterId:11001,serverCharacterLevel:1}]);
 assert.equal(o.favourite.serverCharacterLevel,1);
 assert.equal(o.serverLevelNativeRenderingImplemented,false);
});
test('after legitimate earned Asuna, replacing starter Party does not revoke Kirito',()=>{
 const snap=s(k(),char(12001,68997,7,'Asuna'));snap.party=[{slot:1,masterId:12001}];
 snap.favoriteMasterId=12001;snap.formationRevision=2;
 const o=present(snap,[row(11001,'k'),row(12001,'a')],[row(11001,'k')]);
 assert.deepEqual(o.fullInventoryCards.map(x=>x.masterCharacterId),[11001,12001]);
 assert.deepEqual(o.party,[{slot:1,masterCharacterId:12001,serverCharacterLevel:7}]);
 assert.equal(o.eligibleMemberSelectionCount,1);
 assert.equal(o.eligibleMemberSelectionCards[0].masterCharacterId,11001);
 assert.equal(o.favourite.masterCharacterId,12001);
});
test('unverified account/missing earned native model fails closed, no 952 fallback',()=>{
 const native=[row(11001,'k')],snap=s(k());
 assert.throws(()=>present({...snap,originalV05aVerifierPassed:false},native,[]),/authenticated/);
 assert.throws(()=>present(s(k(),char(12001,68997,7,'Asuna')),[...native,row(13001,'u')],[]),/hydration required/);
});
test('no mutable raw native pointer handles exposed to plain UI model',()=>{
 const o=present(s(k()),[row(11001,'k')],[]);
 assert.equal(JSON.stringify(o).includes('pointerHandle'),false);
 assert.equal(o.nativeRenderingImplemented,false);
 assert.ok(Object.isFrozen(o));assert.ok(Object.isFrozen(o.fullInventoryCards[0]));
});
