import assert from 'node:assert/strict';
import test from 'node:test';
import {drawMaterialTicketScout, materialTicketRules, materialTicketScope, parseMaterialTicketRequest,
  pickMaterialTicketReward, readMaterialTicketScouts} from './material_ticket.mjs';

const player = '4394d5cc-47d7-481a-bcb8-519b82f47e10';
const other = '1341ed7d-d1c0-4a7e-9af9-da5fc8a617fb';
const eventID = 405001;
const build = 61105;
const rule = currency => materialTicketRules.find(entry => entry.currency === currency);
const request = (currency, suffix = 'af8', expected_items = 2) => ({
  banner_id:rule(currency).id, revision:1, expected_items,
  request_key:'material_scout_fd7847a9-15b0-4d32-9e22-afd91c6e1'+suffix,
});

function repository() {
  const master = new Map(materialTicketRules.flatMap(entry => [
    [`1:${entry.currency}`,{reward_type:1,id:entry.currency,name:'Ticket '+entry.currency,item_type:'21'}],
    ...entry.pool.filter(reward=>reward.reward_type!==4).map(reward=>[
      `${reward.reward_type}:${reward.reward_id}`,
      {reward_type:reward.reward_type,id:reward.reward_id,name:'Master '+reward.reward_id,
        category:1,rarity:reward.rarity},
    ]),
  ]));
  const banners = new Set([rule(60051).banner,rule(60052).banner,rule(60062).banner]);
  const gates = new Set([player,other]);
  const currencies = new Set([60051,60052]);
  const key = (owner,id) => owner+':'+id;
  let balances = new Map(), draws = new Map(), gifts = new Map(), serial=Promise.resolve();
  const config = {open:true,failGift:false,failReceipt:false,dependencyOpen:true};
  const read = (owner,id) => balances.get(key(owner,id)) ?? 0;
  const tx = async (strings,...args) => {
    const sql = strings.join('?');
    if (sql.includes('select id from saomd.players')) {
      assert.match(sql,/for update/);
      return args[0]===player||args[0]===other?[{id:args[0]}]:[];
    }
    if (sql.includes('select enabled from')) return [{enabled:gates.has(args[0])}];
    if (sql.includes('select revision,starts_at,ends_at')) return config.open && args[0]==='material-ticket-scout-event-'+eventID &&
      args[2]>=build ? [{revision:1,original_content_id:eventID,dependencies:['ranking-405001'],starts_at:'2026-12-02',ends_at:'2026-12-09'}] : [];
    if (sql.includes('from saomd.ios_content_packs e')) {
      assert.match(sql,/e.original_content_id=\?/);
      return config.dependencyOpen && args[5]===eventID?[{starts_at:'2026-12-03',ends_at:'2026-12-08'}]:[];
    }
    if (sql.includes('with original_event_rewards')) return args[0]===String(eventID)?
      args[1].map(Number).filter(id=>currencies.has(id)).map(currency=>({currency})):[];
    if (sql.includes('select id from saomd.banners')) return banners.has(args[0])?[{id:args[0]}]:[];
    if (sql.includes('case when m.source_name=')) return [
      ...args[0].map(id=>master.get('1:'+id)),...args[1].map(id=>master.get('2:'+id)),
    ].filter(Boolean);
    if (sql.includes('select amount from')) return [{amount:read(...args)}];
    if (sql.includes('select banner_id,response')) {
      const row = draws.get(key(...args));
      return row?[row]:[];
    }
    if (sql.includes('update saomd.item_inventory')) {
      const [cost, owner, id, expected] = args;
      assert.match(sql,/where player_id=\? and item_id=\? and amount=\?/);
      if (read(owner,id)!==expected) return [];
      balances.set(key(owner,id),expected-cost);
      return [{amount:expected-cost}];
    }
    if (sql.includes('insert into saomd.gifts')) {
      if (config.failGift) throw Error('gift insert failed');
      const [owner,request_key,reason_id,reward_type,reward_id,amount] = args;
      const id = gifts.size+1;
      gifts.set(key(owner,request_key),{id,owner,reason_id,reward_type,reward_id,amount});
      return [{id}];
    }
    if (sql.includes('insert into saomd.draws')) {
      if (config.failReceipt) throw Error('receipt insert failed');
      const [,owner,req,banner_id,response] = args;
      draws.set(key(owner,req),{banner_id,response});
      return [];
    }
    assert.fail('Unexpected query: '+sql);
  };
  tx.json = structuredClone;
  const sql = Object.assign(tx,{begin(operation){
    const result = serial.then(async () => {
      const saved = [new Map(balances),new Map(draws),new Map(gifts)];
      try { return await operation(tx); } catch (error) { [balances,draws,gifts] = saved; throw error; }
    });
    serial = result.catch(()=>{});
    return result;
  }});
  return {sql,config,banners,gates,master,read,count:()=>[draws.size,gifts.size],
    gift:(owner,req)=>gifts.get(key(owner,req)),
    fund:(owner,id,amount)=>balances.set(key(owner,id),amount)};
}

test('each verified material ticket carries its own artwork and awards only original material, Col or equipment masters',() => {
  assert.equal(materialTicketRules.length,31);
  assert.equal(new Set(materialTicketRules.map(entry=>entry.currency)).size,31);
  for (const entry of materialTicketRules) {
    assert.match(entry.artwork,/^130\d{3}_event_top\.png$/);
    assert.equal(entry.cost,1);
    assert.ok(entry.pool.every(reward=>[1,2,4].includes(reward.reward_type)));
    assert.equal(entry.pool.reduce((sum,reward)=>sum+reward.weight,0),10000);
    let from=0;
    for (const prize of entry.pool) {
      assert.equal(pickMaterialTicketReward(entry.pool,from),prize);
      assert.equal(pickMaterialTicketReward(entry.pool,from+prize.weight-1),prize);
      from+=prize.weight;
    }
  }
  assert.equal(rule(60051).pool[0].reward_id,1100752);
  assert.equal(rule(60052).pool[0].reward_id,1100754);
  assert.equal(rule(60032).pool.filter(reward=>reward.reward_type===2).length,10);
  assert.deepEqual(rule(60192).pool.filter(reward=>reward.reward_type===2).map(reward=>reward.reward_id),[1101464,1900254]);
  assert.ok(rule(68004).pool.some(reward=>reward.reward_id===21001));
  assert.throws(()=>pickMaterialTicketReward(rule(60051).pool,10000),/pool unavailable/);
  assert.deepEqual(parseMaterialTicketRequest(request(60051)),request(60051));
  assert.throws(()=>parseMaterialTicketRequest({...request(60051),player_id:other}),/Invalid/);
  assert.throws(()=>parseMaterialTicketRequest({...request(60051),request_key:request(60051).request_key.toUpperCase()}),/Invalid/);
});

test('catalog requires a supported client, exact linked event and live rolling dates',async () => {
  const r = repository();
  r.fund(player,60051,7);
  await assert.rejects(()=>readMaterialTicketScouts(r.sql,player,61104,eventID),/supported event/);
  assert.deepEqual((await readMaterialTicketScouts(r.sql,player,build,eventID+1)).banners,[]);
  const catalog = await readMaterialTicketScouts(r.sql,player,build,eventID);
  assert.equal(catalog.scope,materialTicketScope);
  assert.deepEqual(catalog.banners.map(b=>[b.item_id,b.starts_at,b.expires_at,b.item_balance]),[
    [60051,'2026-12-03','2026-12-08',7],[60052,'2026-12-03','2026-12-08',0]]);
  assert.ok(catalog.banners.every(b=>b.approximate_odds&&!Object.hasOwn(b,'featured_character_ids')));
  r.config.dependencyOpen=false;
  assert.deepEqual((await readMaterialTicketScouts(r.sql,player,build,eventID)).banners,[]);
});

test('one ticket balance debit queues the native typed Gift Box reward and exact replay can cross the closing date',async () => {
  const r = repository(), input = request(60052);
  r.fund(player,60052,2);
  const draw = await drawMaterialTicketScout(r.sql,player,build,eventID,input,()=>0);
  assert.equal(draw.items_after,1);
  assert.deepEqual(draw.result,{reward_type:2,reward_id:1100754,amount:1,name:'Master 1100754',gift_id:1});
  assert.deepEqual(r.gift(player,input.request_key),{id:1,owner:player,reason_id:3001,reward_type:2,reward_id:1100754,amount:1});
  r.config.open=false;
  assert.deepEqual(await drawMaterialTicketScout(r.sql,player,build,eventID,input,()=>assert.fail('Replay rolled again')),draw);
  await assert.rejects(()=>drawMaterialTicketScout(r.sql,player,build,eventID+1,input),/already used/);
  await assert.rejects(()=>drawMaterialTicketScout(r.sql,player,build,eventID,{...input,expected_items:1}),/already used/);
  assert.deepEqual(r.count(),[1,1]);
  assert.equal(r.read(player,60052),1);
});

test('parallel, identical requests settle once, and typed material and Col prizes retain the correct native IDs',async () => {
  const r = repository();
  r.fund(player,60051,2);
  const results = await Promise.all([
    drawMaterialTicketScout(r.sql,player,build,eventID,request(60051),()=>2000),
    drawMaterialTicketScout(r.sql,player,build,eventID,request(60051),()=>assert.fail('duplicate roll')),
  ]);
  assert.deepEqual(results[0],results[1]);
  assert.equal(results[0].result.reward_type,1);
  assert.equal(results[0].result.reward_id,12050);
  const col = await drawMaterialTicketScout(r.sql,player,build,eventID,request(60051,'af9',1),()=>4700);
  assert.deepEqual(col.result,{reward_type:4,reward_id:0,amount:1000,name:'Col',gift_id:2});
  assert.equal(r.read(player,60051),0);
  assert.deepEqual(r.count(),[2,2]);
});

test('mismatched tickets, stale balances, missing masters and failed gift or receipt writes do not debit',async () => {
  const r = repository();
  r.fund(player,60051,2);
  r.fund(player,60062,2);
  await assert.rejects(()=>drawMaterialTicketScout(r.sql,player,build,eventID,request(60062)),/does not belong/);
  await assert.rejects(()=>drawMaterialTicketScout(r.sql,player,build,eventID,request(60051,'af8',1)),/balance changed/);
  r.config.failGift=true;
  await assert.rejects(()=>drawMaterialTicketScout(r.sql,player,build,eventID,request(60051),()=>0),/gift insert failed/);
  r.config.failGift=false;
  r.config.failReceipt=true;
  await assert.rejects(()=>drawMaterialTicketScout(r.sql,player,build,eventID,request(60051),()=>0),/receipt insert failed/);
  r.master.delete('1:12050');
  await assert.rejects(()=>drawMaterialTicketScout(r.sql,player,build,eventID,request(60051),()=>0),/pool unavailable/);
  assert.equal(r.read(player,60051),2);
  assert.equal(r.read(player,60062),2);
  assert.deepEqual(r.count(),[0,0]);
});
