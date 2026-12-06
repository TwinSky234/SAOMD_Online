import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {validatePool, validateDraw, sha256, drawWeapon, acknowledgeWeapon, pickWeapon, randomBelow, windRotation, featuredRotation, restoredNormalRotation, weaponRotationState, restoredStepUpRotation, weaponStepQuote, weaponStepGroups} from './contract.mjs';
const raw = JSON.parse(readFileSync(new URL('./archive.json', import.meta.url)));
const source = validatePool(raw), catalogue = {source, digest: await sha256(source)};
const owner = '12345678-1234-1234-1234-123456789abc';
function request(extra = {}) { return {version: 1, build: 555, request_key: crypto.randomUUID(), catalog_digest: catalogue.digest,
  count: 1, expected_balance: 500, native_owner: '100000396', formation_digest: 'a'.repeat(64), character_digest: 'b'.repeat(64),
  equipment_capacity: 300, equipment: [{id: 8, master_equipment_id: 1100011, level: 20, favorite: true}], ...extra}; }
class Database {
  state = {player: {registered: true, native_owner: '100000396', diamonds: 500}, gate: {enabled: true, max_count: 11}, draws: [], gear: [], debits: 0};
  queue = Promise.resolve(); fail = false;
  async begin(action) {
    let unlock; const previous = this.queue; this.queue = new Promise(r => unlock = r); await previous;
    const state = structuredClone(this.state);
    const tx = {
      lockPlayer: async id => {assert.equal(id, owner); return state.player;},
      findDraw: async (id, key) => state.draws.find(r => r.key === key),
      pendingDraw: async () => state.draws.some(r => !r.ack),
      stepDrawCount: async (id,digest,windowStart) => state.draws.filter(r =>
        r.receipt.owner===id && r.receipt.catalog_digest===digest && r.receipt.step_up?.window_start===windowStart).length,
      rollout: async () => state.gate,
      tutorialEligible: async () => state.tutorialEligible === true,
      tutorialClaimed: async () => state.draws.some(r=>r.receipt.cost===0),
      maxNativeID: async () => Math.max(0, ...state.gear.map(r => r.native_id)),
      saveDraw: async (id, key, fingerprint, receipt, results) => {
        state.draws.push({key, fingerprint, receipt, ack: false});state.gear.push(...results);
        if (this.fail) throw Error('interrupted after receipt/inventory insert');
      },
      debit: async (id, cost, expected) => {assert.equal(state.player.diamonds, expected);state.player.diamonds -= cost;++state.debits;},
      markAcknowledged: async (id, key, draw, proof) => {const row=state.draws.find(r=>r.key===key);assert.equal(row.receipt.draw_id,draw);row.ack=true;row.nativeAfterDigest=proof;},
    };
    try { const result = await action(tx);this.state = state;return result; } finally {unlock();}
  }
}
async function submit(db, r, selected = catalogue, rng = () => 0) {
  const fingerprint = await sha256(r);
  return db.begin(tx => drawWeapon(tx, owner, r, selected, fingerprint, rng));
}

test('equipment tutorial grants once with zero diamonds and disabled paid rollout', async () => {
 const db=new Database();db.state.tutorialEligible=true;db.state.player.diamonds=0;db.state.gate.enabled=false;
 const r=request({mode:'tutorial-equipment-v1',expected_balance:0});
 const receipts=await Promise.all(Array.from({length:8},()=>submit(db,r)));
 receipts.forEach(x=>assert.deepEqual(x,receipts[0]));
 assert.equal(receipts[0].cost,0);assert.equal(receipts[0].balance,0);assert.equal(db.state.gear.length,1);
 assert.equal(db.state.player.diamonds,0);
 await db.begin(tx=>acknowledgeWeapon(tx,owner,{request_key:r.request_key,draw_id:receipts[0].draw_id,native_after_digest:receipts[0].expected_native_digest}));
 await assert.rejects(submit(db,request({mode:'tutorial-equipment-v1',expected_balance:0})),/already claimed/);
 assert.deepEqual(await submit(db,r),receipts[0]);assert.equal(db.state.gear.length,1);
});
test('tutorial mode cannot bypass prerequisites, count, witness or rollback',async()=>{
 const db=new Database();db.state.player.diamonds=0;
 const r=request({mode:'tutorial-equipment-v1',expected_balance:0});
 await assert.rejects(submit(db,r),/unavailable/);assert.equal(db.state.gear.length,0);
 db.state.tutorialEligible=true;
 await assert.rejects(submit(db,{...r,count:11}),/one free/);
 await assert.rejects(submit(db,{...r,mode:'anything-free'}),/fields/);
 await assert.rejects(submit(db,{...r,expected_balance:1}),/Wallet changed/);
 db.fail=true;const before=structuredClone(db.state);await assert.rejects(submit(db,r),/interrupted/);assert.deepEqual(db.state,before);
 db.fail=false;await submit(db,r);assert.equal(db.state.gear.length,1);assert.equal(db.state.player.diamonds,0);
});
test('archive maps 63 unique original masters and exact normal tier proportions', () => {
  assert.equal(new Set(source.groups.flatMap(g => g.weapons.map(w => w.equipmentId))).size, 63);
  const counts = {2: 0, 3: 0, 4: 0};
  for (let ticket = 0; ticket < 10000; ++ticket) {let n = 0; ++counts[pickWeapon(source, () => n++ ? 0 : ticket).rarity];}
  assert.deepEqual(counts, {2: 7100, 3: 2500, 4: 400});
  for (const group of source.groups) {
    const base = source.groups.filter(g => g.rarity < group.rarity).reduce((n, g) => n + g.basisPoints, 0);
    for (let slot = 0; slot < group.weapons.length; ++slot) {let n = 0;assert.equal(pickWeapon(source, () => n++ ? slot : base).equipmentId, group.weapons[slot].equipmentId);}
  }
});
test('bounded unbiased RNG rejects the modulo tail and broken sources', () => {
  const values = [4294967295, 5];assert.equal(randomBelow(3, () => values.shift()), 2);
  assert.throws(() => randomBelow(3, () => 4294967295), /unavailable/);
  assert.throws(() => randomBelow(3, () => -1), /failed/);
});
test('single and eleven draws produce distinct instances, preserved old gear and one debit', async () => {
  for (const count of [1, 11]) {
    const db = new Database(), r = request({count}), before = structuredClone(r.equipment);
    const receipt = await submit(db, r);
    assert.equal(receipt.cost, count === 1 ? 15 : 150);assert.equal(receipt.results.length, count);
    assert.equal(db.state.player.diamonds, 500 - receipt.cost);assert.equal(db.state.debits, 1);
    assert.equal(new Set(receipt.results.map(i => i.native_id)).size, count);
    assert.ok(receipt.results.every(i => i.native_id > 8 && i.level === 1 && !i.favorite));
    assert.deepEqual(r.equipment, before); // request baseline is never granted/modified
  }
});
test('concurrent identical retries grant and charge exactly once', async () => {
  const db = new Database(), r = request({count: 11});
  const receipts = await Promise.all(Array.from({length: 8}, () => submit(db, r)));
  receipts.forEach(receipt => assert.deepEqual(receipt, receipts[0]));
  assert.equal(db.state.debits, 1);assert.equal(db.state.gear.length, 11);
  db.state.gate.enabled = false;
  assert.deepEqual(await submit(db, r, {source, digest: 'c'.repeat(64)}), receipts[0]);
});
test('key conflicts and a different new draw cannot bypass pending delivery', async () => {
  const db = new Database(), r = request();await submit(db, r);
  await assert.rejects(submit(db, {...r, count: 11}), /different draw/);
  await assert.rejects(submit(db, request()), /pending/);
  assert.equal(db.state.debits, 1);assert.equal(db.state.gear.length, 1);
});
test('failure after receipt insert rolls back gear and wallet together; same key retries', async () => {
  const db = new Database(), r = request();const before = structuredClone(db.state);db.fail = true;
  await assert.rejects(submit(db, r), /interrupted/);assert.deepEqual(db.state, before);
  db.fail = false;await submit(db, r);assert.equal(db.state.debits, 1);assert.equal(db.state.gear.length, 1);
});
test('only the exact receipt readback can ACK; retry is idempotent and permits the next draw', async () => {
  const db=new Database(), r=request(), receipt=await submit(db,r);
  const ack={request_key:r.request_key,draw_id:receipt.draw_id,native_after_digest:receipt.expected_native_digest};
  for(const bad of [{...ack,native_after_digest:'c'.repeat(64)},{...ack,draw_id:crypto.randomUUID()},{...ack,request_key:crypto.randomUUID()},{...ack,owner}])
    await assert.rejects(db.begin(tx=>acknowledgeWeapon(tx,owner,bad)));
  assert.equal(db.state.draws[0].ack,false);
  const first=await db.begin(tx=>acknowledgeWeapon(tx,owner,ack));
  assert.deepEqual(await db.begin(tx=>acknowledgeWeapon(tx,owner,ack)),first);
  const next=request({expected_balance:485,equipment:[...r.equipment,{id:9,master_equipment_id:receipt.results[0].master_equipment_id,level:1,favorite:false}]});
  const second=await submit(db,next);assert.equal(second.results[0].native_id,10);assert.equal(db.state.player.diamonds,470);assert.equal(db.state.debits,2);
});
test('disabled rollout, owner/catalogue/wallet mismatch, capacity, insufficient funds and RNG failure do not charge', async () => {
  const cases = [
    [db => db.state.gate.enabled = false, {}], [db => db.state.gate.max_count = 1, {count: 11}],
    [db => {}, {native_owner: '100000397'}], [db => {}, {catalog_digest: 'c'.repeat(64)}],
    [db => {}, {expected_balance: 499}], [db => {}, {equipment_capacity: 1}],
    [db => db.state.player.diamonds = 0, {expected_balance: 0}],
  ];
  for (const [change, extra] of cases) {const db = new Database();change(db);const before = structuredClone(db.state);await assert.rejects(submit(db, request(extra)));assert.deepEqual(db.state, before);}
  const db = new Database(), before = structuredClone(db.state);await assert.rejects(submit(db, request(), catalogue, () => -1));assert.deepEqual(db.state, before);
});
test('strict request and archive validation reject ambiguous or injected fields', () => {
  for (const extra of [{count: 2}, {expected_balance: true}, {native_owner: '01'}, {equipment_capacity: 0}, {party: [1]},
    {equipment: [{id: 8, master_equipment_id: 1100011, level: 0, favorite: false}]},
    {equipment: [{id: 8, master_equipment_id: 1100011, level: 1, favorite: false}, {id: 8, master_equipment_id: 1100011, level: 1, favorite: false}]}]) assert.throws(() => validateDraw(request(extra)));
  const bad = structuredClone(source);bad.groups[0].weapons[0].equipmentId = bad.groups[1].weapons[0].equipmentId;assert.throws(() => validatePool(bad));
});

test('Wind rotation uses exactly the featured R4s, and an ended rotation can only replay a committed draw', async ()=>{
 const row=JSON.parse(readFileSync(new URL('./wind.json',import.meta.url)));
 const rotation=await windRotation(source,row);
 assert.equal(rotation.digest,'c6b9a61ca8fdae78bbcd5e6d2365e2dcdf96a1b3db20c5d721808727b4e00eea');
 assert.deepEqual(rotation.source.groups[2].weapons.map(w=>w.equipmentId),[1100264,1300184,1400214,1500194,1800184]);
 assert.equal(weaponRotationState(rotation,rotation.start-1),'upcoming');
 assert.equal(weaponRotationState(rotation,rotation.start),'active');
 assert.equal(weaponRotationState(rotation,rotation.end),'ended');
 const db=new Database(), r=request({count:11,catalog_digest:rotation.digest});
 let state='active';
 const signed={...rotation,rotationState:()=>state};
 let roll=0;
 const receipt=await submit(db,r,signed,()=>roll++%2===0?9600:0);
 assert.ok(receipt.results.every(x=>x.master_equipment_id===1100264));
 assert.equal(receipt.cost,150);
 state='ended';
 assert.deepEqual(await submit(db,r,signed),receipt);
 const stale=request({catalog_digest:rotation.digest,expected_balance:350});
 assert.equal((await submit(db,stale,signed)).scope,'registered-weapon-rotation-ended');
 assert.equal(db.state.debits,1);
 assert.equal(db.state.gear.length,11);
 state='upcoming';
 await assert.rejects(submit(new Database(),stale,signed),/rotation unavailable/);
});

test('ALfheim and Halloween preserve their exact signed featured pools', async () => {
 const manifests=JSON.parse(readFileSync(new URL('./featured.json',import.meta.url)));
 const pins=['7c6b61f3774529edfe078c986b57b60c6755b1fbe0b3fb2e1558e614a3b990fe',
  '00a134c0f858664d77b940760b7800e0e86dec6937a4da8b98852f888055e596'];
 for(const [index,manifest] of manifests.entries()){
  const rotation=await featuredRotation(source,manifest);
  assert.equal(rotation.digest,pins[index]);
  assert.deepEqual(rotation.source.groups.slice(0,2),source.groups.slice(0,2));
  for(const [slot,expected] of manifest.featured.entries()){
   let call=0;
   const db=new Database(),r=request({catalog_digest:rotation.digest});
   const receipt=await submit(db,r,{...rotation,rotationState:()=> 'active'},()=>call++?slot:9600);
   assert.equal(receipt.results[0].master_equipment_id,expected.equipmentId);
   assert.equal(receipt.cost,15);
   assert.deepEqual(await submit(db,r,{...rotation,rotationState:()=> 'ended'}),receipt);
   assert.equal(db.state.debits,1);
  }
 }
 const changed=structuredClone(manifests[0]);
 changed.featured[0].equipmentId=1100164;
 await assert.rejects(featuredRotation(source,changed),/Invalid featured weapon rotation/);
});

test('every restored normal Scout matches its native pin and draws its pictured R4 weapons', async () => {
 const catalogueRows=JSON.parse(readFileSync(new URL('./restored-normal.json',import.meta.url)));
 const nativeHeader=readFileSync(new URL('../../../ios/native/RestoredNormalWeaponCatalog.hpp',import.meta.url),'utf8');
 assert.equal(new Set(catalogueRows.map(row=>row.clientId)).size,catalogueRows.length);
 for(const row of catalogueRows){
  const restored=await restoredNormalRotation(source,row);
  assert.ok(nativeHeader.includes(`{${row.clientId}, "${restored.digest}", "${row.art.key}",`));
  assert.equal(restored.source.groups.reduce((total,tier)=>total+tier.basisPoints,0),10000);
  for(const [slot,weapon] of row.featured.entries()){
   let calls=0;
   assert.deepEqual(pickWeapon(restored.source,()=>calls++?slot:10000-row.r4BasisPoints),weapon);
  }
  const db=new Database(), r=request({catalog_digest:restored.digest});
  const active=await submit(db,r,{...restored,rotationState:()=> 'active'});
  assert.equal(active.cost,15);
  assert.deepEqual(await submit(db,r,{...restored,rotationState:()=> 'ended'}),active);
  assert.equal((await submit(db,request({catalog_digest:restored.digest,expected_balance:485}),
    {...restored,rotationState:()=> 'ended'})).scope,'registered-weapon-rotation-ended');
  assert.equal(db.state.debits,1);
 }
 const candidate=catalogueRows[0];
 for(const tampered of [{...candidate,clientId:1555101},{...candidate,r4BasisPoints:900},
  {...candidate,art:{...candidate.art,key:'10011_weapon_top_s.png'}},
  {...candidate,featured:[candidate.featured[0],candidate.featured[0]]}])
  await assert.rejects(restoredNormalRotation(source,tampered),/Invalid restored/);
});

const stepManifests=JSON.parse(readFileSync(new URL('./restored-step-up.json',import.meta.url)));
const startingWindow=1796601600;
async function ack(db,receipt){
 return db.begin(tx=>acknowledgeWeapon(tx,owner,{request_key:receipt.request_key,draw_id:receipt.draw_id,native_after_digest:receipt.expected_native_digest}));
}
function stepRequest(offer,sequence,balance,window=startingWindow){
 return request({catalog_digest:offer.digest,count:11,expected_balance:balance,step_up:weaponStepQuote(offer.source,window,sequence)});
}

test('Promised Sword charges the shown repeating step price and doubles only the third step R4 rate',async()=>{
 const offer=await restoredStepUpRotation(source,stepManifests[0]);
 assert.equal(offer.digest,'5ff9096b86352b4183b489da7b75579c9102f019ef5f0a7e2949b1cc050bd7b8');
 assert.deepEqual(offer.source.groups[2].weapons.map(w=>w.equipmentId),[1101554,1101564]);
 const db=new Database(),active={...offer,stepWindow:async()=>startingWindow};
 db.state.player.diamonds=1000;
 for(const [sequence,cost] of [100,150,150,100].entries()){
  const req=stepRequest(offer,sequence,db.state.player.diamonds);
  const groups=weaponStepGroups(offer.source,offer.source.steps[req.step_up.step-1]);
  assert.equal(groups[2].basisPoints,sequence===2?800:400);
  let call=0;
  const receipt=await submit(db,req,active,()=>call++%2?1:9400);
  assert.equal(receipt.cost,cost);
  assert.deepEqual(receipt.step_up,req.step_up);
  assert.ok(receipt.results.every(w=>w.rarity===(sequence===2?4:3)));
  if(sequence===2)assert.ok(receipt.results.every(w=>w.master_equipment_id===1101564));
  await ack(db,receipt);
 }
 assert.equal(db.state.player.diamonds,500);
 assert.equal(db.state.gear.length,44);
});

test('Accelerating Reality preserves both poster steps, two purchases and exactly one final R4 per purchase',async()=>{
 const offer=await restoredStepUpRotation(source,stepManifests[1]);
 assert.equal(offer.digest,'8dd4a96333e044176aa4a22027977c74bc89f17f73e5e7e394c31e773e5de9b4');
 assert.deepEqual(offer.source.steps.map(step=>step.artKey),['10132_weapon_top_s.png','10134_weapon_top_s.png']);
 assert.ok(offer.source.groups[2].weapons.some(w=>w.equipmentId===1200074));
 const db=new Database(),active={...offer,stepWindow:async()=>startingWindow};
 for(const [sequence,cost] of [150,1].entries()){
  const req=stepRequest(offer,sequence,db.state.player.diamonds);
  const receipts=await Promise.all(Array.from({length:5},()=>submit(db,req,active,()=>9999)));
  const [receipt]=receipts;receipts.forEach(r=>assert.deepEqual(r,receipt));
  assert.equal(receipt.cost,cost);
  assert.equal(receipt.results.filter(w=>w.rarity===4).length,1);
  assert.equal(receipt.results.at(-1).rarity,4);
  assert.deepEqual(await submit(db,req,{...active,stepWindow:async()=>null}),receipt);
  await ack(db,receipt);
 }
 const again=stepRequest(offer,0,db.state.player.diamonds);
 assert.equal((await submit(db,again,active)).scope,'registered-weapon-rotation-ended');
 assert.equal(db.state.debits,2); assert.equal(db.state.player.diamonds,349);
 const nextWindow=startingWindow+604800;
 const fresh=stepRequest(offer,0,db.state.player.diamonds,nextWindow);
 assert.equal((await submit(db,fresh,{...active,stepWindow:async()=>nextWindow})).cost,150);
});

test('stale window, revision, sequence or price never charges or advances a Weapon Step-Up',async()=>{
 const offer=await restoredStepUpRotation(source,stepManifests[0]);
 const active={...offer,stepWindow:async()=>startingWindow},db=new Database();
 const request=stepRequest(offer,0,500);
 for(const mutation of [{window_start:startingWindow+1},{revision:2},{sequence:1},{step:2},{cost:150}]){
  const fresh={...request,request_key:crypto.randomUUID(),step_up:{...request.step_up,...mutation}};
  assert.deepEqual(await submit(db,fresh,active),{scope:'registered-weapon-rotation-ended',owner,
    request_key:fresh.request_key,catalog_digest:offer.digest});
 }
 assert.equal(db.state.debits,0);assert.deepEqual(db.state.gear,[]);
 await assert.rejects(submit(db,{...request,count:1},active),/eleven-weapon/);
 await assert.rejects(submit(db,{...request,mode:'tutorial-equipment-v1'},active));
 await assert.rejects(submit(db,{...request,step_up:{...request.step_up,unknown:1}},active),/fields/);
 db.fail=true;
 const before=structuredClone(db.state);
 await assert.rejects(submit(db,request,active),/interrupted/);
 assert.deepEqual(db.state,before);
 db.fail=false;
 assert.equal((await submit(db,request,active)).step_up.sequence,0);
});

test('Guaranteed six-step campaigns keep their enhanced original masters, fifth guarantee, and repeating sixth rate',async()=>{
 const expected=[
  ['c9f1b4ca58b575f83c8610d28fdde63ce8c4467b8c84d89e54d5f91eb5af2d4d',[1300854,1101704,1101714]],
  ['527e92600d8b537014388c3d9dbd676a7f9dd5465eee0e282d81caa05702969e',[1400764,1101974]],
 ];
 for(const [index,[digest,ids]] of expected.entries()){
  const offer=await restoredStepUpRotation(source,stepManifests[index+2]);
  assert.equal(offer.digest,digest);
  assert.deepEqual(offer.source.groups[2].weapons.map(w=>w.equipmentId),ids);
  const db=new Database(),active={...offer,stepWindow:async()=>startingWindow};
  db.state.player.diamonds=2000;
  for(const [sequence,cost] of [100,150,100,150,150,150,150].entries()){
   const req=stepRequest(offer,sequence,db.state.player.diamonds);
   const step=offer.source.steps[req.step_up.step-1];
   assert.equal(req.step_up.step,Math.min(sequence+1,6));
   assert.equal(step.r4BasisPoints,sequence>=5?800:sequence===2?600:400);
   const receipt=await submit(db,req,active,()=>0);
   assert.equal(receipt.cost,cost);
   assert.equal(receipt.results.filter(w=>w.rarity===4).length,sequence===4?1:0);
   if(sequence===4)assert.equal(receipt.results.at(-1).master_equipment_id,ids[0]);
   await ack(db,receipt);
  }
 }
});

test('Winter and GGO Step-Ups retain their original featured gear, discounts, boosts and guarantees',async()=>{
 const expected=[
  [10551,[1800364,1300564,1100994,1100984],100,false],
  [11211,[1600364,4000094],100,true],
  [11201,[1101574,1101584],100,true],
  [15361,[1600524],20,true],
  [13291,[1200654,1301224,1102284,1102274],100,true],
 ];
 for(const [target,masters,discount,sixSteps] of expected){
  const offer=await restoredStepUpRotation(source,stepManifests.find(row=>row.sourceTargetId===target));
  assert.deepEqual(offer.source.groups[2].weapons.map(w=>w.equipmentId),masters);
  const db=new Database(),active={...offer,stepWindow:async()=>startingWindow};
  db.state.player.diamonds=2000;
  const costs=sixSteps?[discount,150,discount,150,150,150,150]:[100,150,150,100];
  for(const [sequence,cost] of costs.entries()){
   const req=stepRequest(offer,sequence,db.state.player.diamonds);
   const step=offer.source.steps[req.step_up.step-1];
   assert.equal(req.step_up.step,sixSteps?Math.min(sequence+1,6):sequence%3+1);
   const rate=sixSteps?(sequence>=5?800:sequence===2?600:400):(sequence===2?800:400);
   assert.equal(step.r4BasisPoints,rate);
   const receipt=await submit(db,req,active,()=>0);
   assert.equal(receipt.cost,cost);
   assert.equal(receipt.results.filter(w=>w.rarity===4).length,sixSteps&&sequence===4?1:0);
   if(sixSteps&&sequence===4)assert.equal(receipt.results.at(-1).master_equipment_id,masters[0]);
   await ack(db,receipt);
  }
  assert.equal(db.state.player.diamonds,2000-costs.reduce((sum,cost)=>sum+cost,0));
 }
});

test('Anniversary weights only four advertised weapons and uses one finite, two-cover track',async()=>{
 const offer=await restoredStepUpRotation(source,stepManifests.find(row=>row.sourceTargetId===10381));
 const masters=[1700304,1100874,1200254,1300514,1400324,1300364,1100614,1500374,1900024,1200164];
 const weightedSlots=masters.flatMap((id,index)=>index<4?[id,id]:[id]);
 assert.deepEqual(offer.source.steps.map(step=>step.artKey),['10381_weapon_top_s.png','10382_weapon_top_s.png']);
 const groups=weaponStepGroups(offer.source,offer.source.steps[0]);
 assert.deepEqual(groups.map(group=>group.withinTier),['uniform','uniform','weighted']);
 assert.deepEqual(groups.map(group=>group.basisPoints),[6940,2500,560]);
 for(const [ticket,id] of weightedSlots.entries()){
  const draws=[9440,ticket];
  assert.equal(pickWeapon({groups},()=>draws.shift()).equipmentId,id);
 }
 const db=new Database(),active={...offer,stepWindow:async()=>startingWindow};
 const first=stepRequest(offer,0,500);
 let roll=0;
 const firstReceipt=await submit(db,first,active,()=>roll++===20?7:0);
 assert.equal(firstReceipt.cost,150);
 assert.deepEqual(firstReceipt.results.filter(w=>w.rarity===4).map(w=>w.master_equipment_id),[1300514]);
 await ack(db,firstReceipt);
 const second=stepRequest(offer,1,350);
 roll=0;
 const secondReceipt=await submit(db,second,active,()=>{
  const slot=roll++;
  if(slot===0)return 9440;
  if(slot===1)return 8;
  return slot===20?13:0;
 });
 assert.equal(secondReceipt.cost,1);
 assert.deepEqual(secondReceipt.results.filter(w=>w.rarity===4).map(w=>w.master_equipment_id),[1400324,1200164]);
 assert.equal(weaponStepQuote(offer.source,startingWindow,2),null);
 assert.equal(db.state.player.diamonds,349);
});

test('Under Sunny Skies rolls older R4s, boosts the featured blade, and only guarantees that blade at Step 5',async()=>{
 const row=stepManifests.find(row=>row.sourceTargetId===12791);
 const offer=await restoredStepUpRotation(source,row);
 const db=new Database(),active={...offer,stepWindow:async()=>startingWindow};
 db.state.player.diamonds=1000;
 const groups=weaponStepGroups(offer.source,offer.source.steps[0]);
 assert.deepEqual(groups[2].weapons.map(w=>w.weight),[2,1,1,1,1,1]);
 for(const [ticket,id] of [1102354,1102354,1101554,1101564,1600364,1300854,1400764].entries()){
  const draws=[9600,ticket];
  assert.equal(pickWeapon({groups},()=>draws.shift()).equipmentId,id);
 }
 for(let sequence=0;sequence<5;sequence++){
  const request=stepRequest(offer,sequence,db.state.player.diamonds);
  const receipt=await submit(db,request,active,()=>6);
  assert.deepEqual(receipt.results.filter(w=>w.rarity===4).map(w=>w.master_equipment_id),sequence===4?[1102354]:[]);
  await ack(db,receipt);
 }
 const invalid=structuredClone(row);
 invalid.offBannerWeapons[0].weight=0;
 await assert.rejects(restoredStepUpRotation(source,invalid),/archived Step-Up weapon/);
 invalid.offBannerWeapons[0]={...invalid.featured[0]};
 await assert.rejects(restoredStepUpRotation(source,invalid),/archived Step-Up weapon/);
});
