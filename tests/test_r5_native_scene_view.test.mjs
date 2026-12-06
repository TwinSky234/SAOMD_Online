import {test} from 'node:test';
import assert from 'node:assert/strict';
import {R5_NATIVE_IDENTITY_DERIVATION as DERIVATION} from '../client/r5_native_identity_contract.mjs';
import {buildR5NativeSceneView as view,resolveR5OwnedCharacterDetail as detail}
 from '../client/r5_native_scene_view.mjs';
const c=(master,owned,level,name)=>({masterId:master,backendOwnedId:owned,
 authoritativeLevel:level,rarity:1,copies:1,name,sprite_image:name+'_asset'});
const kirito=()=>c(11001,68996,1,'Kirito'),asuna=()=>c(12001,68997,7,'Asuna');
const s=(...entries)=>({scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:entries.length,entries,formationRevision:3,
 party:[{slot:1,masterId:entries[0].masterId}],favoriteMasterId:entries[0].masterId,
 nativeSaveModified:false,backendWritten:false,scoutEnabled:false,chargedDrawsEnabled:false});
const row=(local,master,key)=>({localOwnedId:local,masterCharacterId:master,pointerKey:key,pointerHandle:{key}});
const capture=(...rows)=>({scope:'r5-original-native-complete-identity-scan',build:555,
 derivation:DERIVATION,complete:true,count:rows.length,rows});
const native=()=>capture(row(71,11001,'kirito'),row(72,12001,'asuna'),
 ...Array.from({length:950},(_,i)=>row(i+100,130000+i,'dummy'+i)));
const frame=(...entries)=>({epoch:11,snapshot:s(...entries)});
test('complete 952 native originals produce only genuine one-star Kirito server Level1 scene model',()=>{
 const f=frame(kirito()),n=native(),model=view(f,n,()=>f);
 assert.equal(model.ownedInventoryCount,1);
 assert.equal(model.originalDummyDriverSourceCount,952);
 assert.equal(model.excludedUnownedOriginalObjects,951);
 assert.equal(model.ownedInventory[0].serverLevel,1);
 assert.equal(model.ownedInventory[0].localNativeOwnedId,71);
 assert.equal(model.ownedInventory[0].masterCharacterId,11001);
 assert.deepEqual(model.party,[{slot:1,masterCharacterId:11001,
  originalPointerKey:'kirito',localNativeOwnedId:71,serverLevel:1}]);
 assert.equal(model.favourite.masterCharacterId,11001);
 assert.equal(model.nativeTownScreenHooked,false);
 assert.equal(model.nativeInventoryScreenHooked,false);
});
test('the actually owned Kirito detail maps Level1 and excludes all unowned dummy details',()=>{
 const f=frame(kirito()),v=view(f,native(),()=>f);
 const d=detail(v,{originalPointerKey:'kirito',localNativeOwnedId:71});
 assert.equal(d.serverLevel,1);assert.equal(d.name,'Kirito');
 assert.equal(d.masterCharacterId,11001);
 assert.throws(()=>detail(v,{originalPointerKey:'dummy0',localNativeOwnedId:100}),/not actually backend-owned/);
 assert.throws(()=>detail(v,{originalPointerKey:'kirito',localNativeOwnedId:11001}),/not actually backend-owned/);
});
test('earned Asuna Party1/Favourite replaces starter formation, not permanent Kirito inventory',()=>{
 const f=frame(kirito(),asuna());
 f.snapshot.party=[{slot:1,masterId:12001}];f.snapshot.favoriteMasterId=12001;
 const v=view(f,native(),()=>f);
 assert.deepEqual(v.ownedInventory.map(x=>x.masterCharacterId),[11001,12001]);
 assert.equal(v.party[0].masterCharacterId,12001);
 assert.equal(v.party[0].serverLevel,7);
 assert.equal(v.favourite.serverLevel,7);
 assert.equal(detail(v,{originalPointerKey:'kirito',localNativeOwnedId:71}).serverLevel,1);
 assert.equal(detail(v,{originalPointerKey:'asuna',localNativeOwnedId:72}).serverLevel,7);
});
test('user may explicitly clear Favourite while retaining only original Kirito Party1',()=>{
 const f=frame(kirito());f.snapshot.favoriteMasterId=null;
 const v=view(f,native(),()=>f);
 assert.equal(v.favourite,null);assert.equal(v.party[0].masterCharacterId,11001);
});
test('missing earned original native character fails closed instead of losing ownership',()=>{
 const f=frame(kirito(),asuna());
 assert.throws(()=>view(f,capture(row(71,11001,'kirito')),()=>f),/hydration required/);
});
test('different profile snapshot reference or verification generation blocks scene publication',()=>{
 const f=frame(kirito());
 assert.throws(()=>view(f,native(),()=>({...f,epoch:12})),/changed before/);
 assert.throws(()=>view(f,native(),()=>({...f,snapshot:s(kirito())})),/changed before/);
});
test('profile changing DURING the model build also fails closed',()=>{
 const f=frame(kirito());let n=0;
 assert.throws(()=>view(f,native(),()=>++n===1?f:{...f,epoch:12}),/switched while/);
});
test('Party master not backend-owned cannot be displayed as a genuine native member',()=>{
 const f=frame(kirito());f.snapshot.party=[{slot:1,masterId:130000}];
 assert.throws(()=>view(f,native(),()=>f),/invalid server-selected/);
});
test('source capture is never mutated by projection; returned model has no raw native pointer handles',()=>{
 const f=frame(kirito()),n=native(),before=JSON.stringify(n);
 const v=view(f,n,()=>f);
 assert.equal(JSON.stringify(n),before);
 assert.ok(Object.isFrozen(v));assert.ok(Object.isFrozen(v.ownedInventory[0]));
 assert.ok(Object.isFrozen(v.party[0]));
 assert.equal(JSON.stringify(v).includes('pointerHandle'),false);
 assert.equal(v.originalGlobalRosterChanged,false);
 assert.equal(v.nativeSaveModified,false);assert.equal(v.backendWritten,false);
 assert.equal(v.scoutEnabled,false);
});
