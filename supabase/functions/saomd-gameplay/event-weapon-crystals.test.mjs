import assert from 'node:assert/strict';
import test from 'node:test';
import {gameplayItemBaseline} from './contract.mjs';
import {areaWeaponCrystal,beginnersWeaponCrystal,planWeaponCrystal,readEventWeaponCrystals,readWeaponCrystalScouts,verifiedWeaponCrystalOffer} from './event-weapon-crystals.mjs';
import {cancelStrengthen,settleGameplay} from './settlement.mjs';

const owner = '11111111-1111-4111-8111-111111111111';
const key = '22222222-2222-4222-8222-222222222222';
const build = 61099;
const window = {pack_id:'synthetic-season', revision:1, starts_at_unix:1700000000, ends_at_unix:1800000000};
const source = {offer_id:'synthetic-selectable-offer', title:'Synthetic Weapon Crystal Offer', item_id:30125, cost:10, mode:'selectable'};
const crystal = {master_item_id:30125, item_type:26, name:'Selectable Weapon Record Crystal'};
const firstWeapon = {id:1100014, category:1, rarity:4, name:'First weapon R4'};
const secondWeapon = {id:1100024, category:1, rarity:4, name:'Second weapon R4'};
const candidate = (equipment, weight = 0) => ({equipment, weight});
const signedOffer = verifiedWeaponCrystalOffer(source, crystal, [candidate(firstWeapon), candidate(secondWeapon)]);
const before = {native_owner:'100000003', formation_digest:'a'.repeat(64), gold:20, diamond:30, capacity:3,
 characters:[{id:1, master_character_id:11001, level:1, exp:0, max_exp:100, limit_break:0}],
 items:[{master_item_id:1001, amount:1}, {master_item_id:30125, amount:10}],
 equipment:[{id:7, master_equipment_id:1100011, level:1, favorite:true}],
 assignments:[{character_id:1, equipment:[7,0,0]}]};
const selection = {event_id:423801, pack_id:window.pack_id, revision:1, offer_id:source.offer_id, master_equipment_id:secondWeapon.id};
const request = {version:1, request_key:key, operation:'weapon-crystal', selection, before};
const apply = (store, change = request, clientBuild = build) =>
 settleGameplay(store, owner, change, undefined, {clientBuild});

function fixture({open=true, failReceipt=false, items=before.items, enabled=true} = {}) {
 let state = {items:structuredClone(items), receipt:null, gear:before.equipment, writes:0};
 let pending = Promise.resolve();
 return {
  inspect: () => structuredClone(state),
  close: () => {open=false;},
  transaction(work) {
   const running = pending.then(async () => {
    const snapshot = structuredClone(state);
    const result = await work({
     lockPlayer(player) {assert.equal(player, owner);return {registered:true, native_owner:before.native_owner};},
     receipt(player, requestKey) {return snapshot.receipt?.request_key === requestKey ? snapshot.receipt : null;},
     pending() {return !!snapshot.receipt && snapshot.receipt.after;},
     verifyAndSeed(player, witness, bound, operation) {gameplayItemBaseline(witness.items, snapshot.items, true, operation);},
     weaponCrystalWindow(event, actualBuild, player) {
      assert.equal(player, owner);
      return open && event === selection.event_id && actualBuild === build ? window : null;
     },
     weaponCrystalOffers(player, active, offerId) {
      assert.equal(player, owner);
      const balance = snapshot.items.find(row => row.master_item_id === source.item_id)?.amount ?? 0;
      return enabled && active === window && (!offerId || offerId === source.offer_id) ? [{...signedOffer,balance}] : [];
     },
     maxEquipmentID() {return 41;},
     saveState(player, receipt) {snapshot.items=receipt.after.items;snapshot.gear=receipt.after.equipment;++snapshot.writes;},
     insertReceipt(player, receipt) {if(failReceipt)throw Error('Synthetic receipt failure');snapshot.receipt=receipt;},
     insertCancellation(player, receipt) {snapshot.receipt=receipt;}
    });
    state = snapshot;
    return result;
   });
   pending = running.catch(() => {});
   return running;
  }
 };
}

test('archive currency confirms selectable or weighted mode and every original four-star weapon', () => {
 assert.equal(signedOffer.choices.length,2);
 assert.equal(verifiedWeaponCrystalOffer({...source,mode:'weighted-random'},crystal,[candidate(firstWeapon,8)]),null);
 assert.equal(verifiedWeaponCrystalOffer(source,{...crystal,item_type:1},[candidate(firstWeapon)]),null);
 assert.equal(verifiedWeaponCrystalOffer(source,crystal,[candidate({...firstWeapon,category:2})]),null);
 assert.equal(verifiedWeaponCrystalOffer(source,crystal,[candidate({...firstWeapon,rarity:5})]),null);
 assert.equal(verifiedWeaponCrystalOffer(source,crystal,[candidate(firstWeapon),candidate(firstWeapon)]),null);
 assert.equal(verifiedWeaponCrystalOffer(source,crystal,[candidate(firstWeapon,1)]),null);
});

test('original Area Clearing and Dojo posters control their exact currency offers', () => {
 const areaItem = {master_item_id:30080,item_type:26,name:'Area Clearing Selection Weapon Purchase Record Crystal'};
 const dojoItem = {master_item_id:30085,item_type:26,name:'Beginners Support! ★4 Weapon Record Crystal'};
 const offer = rule => ({offer_id:rule.offer,title:'Archived Weapon Crystal Scout',item_id:rule.item,cost:rule.cost,mode:rule.mode});
 assert.equal(verifiedWeaponCrystalOffer(offer(areaWeaponCrystal),areaItem,[candidate(firstWeapon,1)]).mode,'weighted-random');
 assert.equal(verifiedWeaponCrystalOffer(offer(beginnersWeaponCrystal),dojoItem,[candidate(firstWeapon)]).mode,'selectable');
 assert.equal(verifiedWeaponCrystalOffer({...offer(areaWeaponCrystal),mode:'selectable'},areaItem,[candidate(firstWeapon)]),null);
 assert.equal(verifiedWeaponCrystalOffer({...offer(beginnersWeaponCrystal),mode:'weighted-random'},dojoItem,[candidate(firstWeapon,1)]),null);
 assert.equal(verifiedWeaponCrystalOffer({...offer(beginnersWeaponCrystal),cost:5},dojoItem,[candidate(firstWeapon)]),null);
 assert.equal(verifiedWeaponCrystalOffer({...offer(beginnersWeaponCrystal),offer_id:'different-scout'},dojoItem,[candidate(firstWeapon)]),null);
});

test('catalog lists only this event offer and omits internal weights', async () => {
 const store = fixture();
 const open = await readEventWeaponCrystals(store,owner,selection.event_id,build);
 assert.deepEqual(open.window,window);
 assert.deepEqual(open.offers[0].choices,[{master_equipment_id:firstWeapon.id,label:firstWeapon.name},
  {master_equipment_id:secondWeapon.id,label:secondWeapon.name}]);
 assert.equal(open.offers[0].balance,10);
 const foreign = await readEventWeaponCrystals(store,owner,selection.event_id+1,build);
 assert.equal(foreign.window,null);
 assert.deepEqual(foreign.offers,[]);
 assert.deepEqual((await readEventWeaponCrystals(fixture({enabled:false}),owner,selection.event_id,build)).offers,[]);
 await assert.rejects(readEventWeaponCrystals(store,owner,selection.event_id,build-1),/Invalid Weapon Record Crystal event/);
});

test('Scout catalog lists verified active event offers and original poster pins for the requesting owner', async () => {
 const newBuild=61107;
 const calls=[];
 const events=[190,440401,423801,905001];
 const windows=new Map(events.map(event=>[event,{...window,pack_id:`season-${event}`}]));
 const valid={offer_id:source.offer_id,key:'10000_r_crystal.png',path:'selection_weapon/10000_r_crystal.png',sha256:'e'.repeat(64),bytes:28190};
 const noPoster={...signedOffer,offer_id:'unverified'};
 const store={transaction:async work=>work({
  weaponCrystalEventIDs(player, actualBuild) {
   assert.equal(player,owner);
   assert.equal(actualBuild,newBuild);
   return events;
  },
  weaponCrystalWindow(event, actualBuild, player) {
   assert.equal(player,owner);
   assert.equal(actualBuild,newBuild);
   calls.push(event);
   return event===905001?null:windows.get(event);
  },
  weaponCrystalOffers(player, active) {
   assert.equal(player,owner);
   return active===windows.get(423801)
    ? [{...signedOffer,balance:10}, {...noPoster,balance:10}]
    : [{...signedOffer,balance:0}];
  },
  weaponCrystalArtwork(active, ids) {
   assert.ok(ids.includes(source.offer_id));
   if (active===windows.get(440401)) return [{...valid,path:'selection_weapon/different_key.png'}];
   return [valid, {...valid,offer_id:noPoster.offer_id,bytes:4194305}];
  }
 })};
 await assert.rejects(readWeaponCrystalScouts(store,owner,newBuild-1),/Invalid Weapon Record Crystal Scout build/);
 const catalog=await readWeaponCrystalScouts(store,owner,newBuild);
 assert.deepEqual(calls,events);
 assert.equal(catalog.scope,'registered-weapon-crystal-scouts');
 assert.equal(catalog.player_id,owner);
 assert.deepEqual(catalog.catalogs.map(c=>c.event_id),[190,423801]);
 assert.equal(catalog.catalogs[0].offers[0].balance,0);
 assert.equal(catalog.catalogs[1].offers.length,1);
 assert.deepEqual(catalog.catalogs[1].offers[0].artwork,{key:valid.key,path:valid.path,sha256:valid.sha256,bytes:valid.bytes});
 assert.ok(catalog.catalogs.every(c=>c.offers.every(o=>o.choices.every(row=>!Object.hasOwn(row,'weight')))));
});

test('selectable purchase consumes only saved crystals, preserves assignments, and cannot double-award on retry', async () => {
 const store = fixture();
 const [result,retry] = await Promise.all([apply(store),apply(store)]);
 assert.deepEqual(result.awards,{weapon_crystal:{item_id:30125,cost:10,master_equipment_id:secondWeapon.id,native_id:42}});
 assert.deepEqual(result.after.items,[before.items[0]]);
 assert.deepEqual(result.after.equipment,[...before.equipment,{id:42,master_equipment_id:secondWeapon.id,level:1,favorite:false}]);
 assert.deepEqual(result.after.assignments,before.assignments);
 assert.equal(result.after.diamond,before.diamond);
 assert.equal(result.after.gold,before.gold);
 assert.equal(result.formation_changes,false);
 assert.deepEqual(retry,{...result,replayed:true});
 assert.equal(store.inspect().writes,1);
 store.close();
 assert.deepEqual(await apply(store),retry);
 await assert.rejects(apply(store,{...request,selection:{...selection,master_equipment_id:firstWeapon.id}}),/Saved gameplay request changed/);
});

test('weighted purchase does not accept a player choice and selects by the saved weights', () => {
 const weighted = verifiedWeaponCrystalOffer({...source,mode:'weighted-random'},
  {...crystal,name:'Guaranteed Weapon Record Crystal'},[candidate(firstWeapon,1),candidate(secondWeapon,9)]);
 const offer = {...weighted,balance:10};
 assert.throws(()=>planWeaponCrystal(request,offer,41),/purchase is random/);
 const randomRequest = {...request,selection:{...selection,master_equipment_id:0}};
 assert.equal(planWeaponCrystal(randomRequest,offer,41,()=>0).awards.weapon_crystal.master_equipment_id,firstWeapon.id);
 assert.equal(planWeaponCrystal(randomRequest,offer,41,bound=>bound-1).awards.weapon_crystal.master_equipment_id,secondWeapon.id);
});

test('upgrades, foreign offers, currency mismatch, full inventory and cancelled requests cannot debit', async () => {
 const old = fixture(), foreign = fixture(), forged = fixture({items:[before.items[0]]}), full = fixture(), rollback = fixture({failReceipt:true}), cancelled = fixture();
 await assert.rejects(apply(old,request,build-1),/update required/);
 await assert.rejects(apply(foreign,{...request,selection:{...selection,pack_id:'different-season'}}),/offer has rotated/);
 await assert.rejects(apply(forged),/Material balance changed/);
 await assert.rejects(apply(full,{...request,before:{...before,capacity:1}}),/storage is full/);
 await assert.rejects(apply(rollback),/Synthetic receipt failure/);
 await cancelStrengthen(cancelled,owner,request);
 assert.equal((await apply(cancelled)).cancelled,true);
 for (const store of [old,foreign,forged,full,rollback,cancelled]) {
  assert.equal(store.inspect().writes,0);
  assert.deepEqual(store.inspect().gear,before.equipment);
 }
 assert.deepEqual(rollback.inspect().items,before.items);
});
