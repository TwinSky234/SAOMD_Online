import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {validatePool, validateDraw, sha256, drawWeapon, acknowledgeWeapon, pickWeapon, randomBelow, windRotation, weaponRotationState} from './contract.mjs';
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
