import assert from 'node:assert/strict';
import test from 'node:test';
import {rankingEpExchangeStore, readRankingEpExchange, redeemRankingEpExchange} from './ranking-ep-exchange.mjs';

const request = {event_id:402702, pack_id:'season-one', revision:1, offer_id:'gold-medal'};
const offer = {offer_id:'gold-medal', label:'SD Gold Medal', item_id:60023, amount:1, cost_ep:500};
const owner = 'registered-player';

function fixture({earned = 550, granted = 0, open = true, enabled = true, failDelivery = false} = {}) {
 let state = {earned, granted, open, enabled, failDelivery, claims:{}, gifts:[]};
 let queue = Promise.resolve();
 const isClaimed = (copy, player, selection) =>
  copy.claims[[player,selection.pack_id,selection.revision,selection.offer_id].join(':')];
 return {
  state: () => state,
  close: () => { state.open = false; },
  transaction(work) {
   const running = queue.then(async () => {
    const copy = structuredClone(state);
    const window = {pack_id:request.pack_id, revision:request.revision, ends_at_unix:1800000000};
    const result = await work({
     lockRegisteredPlayer(player) { assert.equal(player, owner); },
     activeWindow(event) { return copy.open && event===request.event_id ? window : null; },
     lockedOffer(value, id) { return copy.enabled && id===offer.offer_id ? offer : null; },
     offers(player) { return copy.enabled ? [{...offer, redeemed:!!isClaimed(copy,player,request)}] : []; },
     balance(player, season) {
      const spent = Object.values(copy.claims).filter(claim => claim.player_id === player)
       .reduce((sum, claim) => sum + claim.spent_ep, 0);
      const grant = player === owner && season.revision === request.revision ? copy.granted : 0;
      return {earned_ep:copy.earned, spent_ep:spent, granted_ep:grant, available_ep:copy.earned+grant-spent};
     },
     previousClaim(player, selection) { return isClaimed(copy,player,selection); },
     saveClaim(player, value, wanted, claim) {
      copy.claims[[player,value.pack_id,value.revision,wanted.offer_id].join(':')]=claim;
     },
     queueGift(player, value, wanted) {
      if (copy.failDelivery) throw new Error('Gift temporarily unavailable');
      copy.gifts.push({player_id:player,item_id:wanted.item_id,amount:wanted.amount});
     },
    });
    state = copy;
    return result;
   });
   queue = running.catch(() => {});
   return running;
  },
 };
}

test('one redemption spends only the exchange balance and queues one gift across concurrent taps and season close', async () => {
 const store = fixture();
 const [first, repeat] = await Promise.all([
  redeemRankingEpExchange(store,owner,61094,request),
  redeemRankingEpExchange(store,owner,61094,request),
 ]);
 assert.equal(first.replayed,false);
 assert.equal(repeat.replayed,true);
 assert.equal(first.available_ep,50);
 assert.equal(first.earned_ep,550);
 assert.deepEqual(store.state().gifts,[{player_id:owner,item_id:60023,amount:1}]);
 assert.equal((await readRankingEpExchange(store,owner,request.event_id,61094)).offers[0].redeemed,true);
 store.close();
 assert.equal((await redeemRankingEpExchange(store,owner,61094,request)).replayed,true);
 assert.equal((await readRankingEpExchange(store,owner,request.event_id,61094)).window,null);
});

test('operator test credit can fund an exchange without increasing earned EP', async () => {
 const store = fixture({earned:0, granted:1000});
 const catalog = player => readRankingEpExchange(store,player,request.event_id,61098);
 const initial = await catalog(owner);
 assert.equal(initial.available_ep,1000);
 assert.equal(initial.earned_ep,0);
 assert.equal(initial.granted_ep,1000);
 assert.equal((await catalog('other-player')).available_ep,0);
 const claim = await redeemRankingEpExchange(store,owner,61098,request);
 assert.equal(claim.available_ep,500);
 assert.equal(claim.earned_ep,0);
 assert.equal(claim.granted_ep,1000);
 assert.equal((await catalog(owner)).spent_ep,500);
 assert.equal(store.state().earned,0);
 assert.equal((await redeemRankingEpExchange(store,owner,61098,request)).available_ep,500);
 assert.equal(store.state().gifts.length,1);
});

test('insufficient points, disabled offers, wrong seasons, and caller-supplied prices cannot spend EP', async () => {
 const low = fixture({earned:499});
 await assert.rejects(redeemRankingEpExchange(low,owner,61094,request),/Not enough event points/);
 const draft = fixture({enabled:false});
 assert.deepEqual((await readRankingEpExchange(draft,owner,request.event_id,61094)).offers,[]);
 await assert.rejects(redeemRankingEpExchange(draft,owner,61094,request),/offer unavailable/);
 const open = fixture();
 await assert.rejects(redeemRankingEpExchange(open,owner,61094,{...request,revision:2}),/season expired/);
 await assert.rejects(redeemRankingEpExchange(open,owner,61094,{...request,cost_ep:0}),/Invalid EP exchange selection/);
 await assert.rejects(redeemRankingEpExchange(fixture({open:false}),owner,61094,request),/season expired/);
 for (const store of [low,draft,open]) {
  assert.deepEqual(store.state().claims,{});
  assert.deepEqual(store.state().gifts,[]);
 }
});

test('a failed Gift insertion rolls back the entire exchange', async () => {
 const store = fixture({failDelivery:true});
 await assert.rejects(redeemRankingEpExchange(store,owner,61094,request),/Gift temporarily unavailable/);
 const state = await readRankingEpExchange(store,owner,request.event_id,61094);
 assert.equal(state.earned_ep,550);
 assert.equal(state.available_ep,550);
 assert.deepEqual(store.state().claims,{});
});

test('Chaos Drake uses its original regular-event window and keeps earned points separate from test credit', async () => {
 const window = {pack_id:'chaos-drake-black-dragon', revision:2, ends_at_unix:1800000000};
 const nativeOffer = {offer_id:'01-exp-x-potion',label:'EXP X-Potion',item_id:3003,amount:5,cost_ep:150,
  redeemed:false,native_offer_id:1500000001,native_reward_group_id:13305};
 const legacyOnlyOffer = {offer_id:'05-smile-crystal-large',label:'A Smile For You C.R. Crystal',
  item_id:30052,amount:15,cost_ep:750,redeemed:true,native_offer_id:1500000002,native_reward_group_id:null};
 const calls = [];
 const sql = {async begin(work) {
  return work(async (parts, ...values) => {
   const text = parts.join('?');
   calls.push({text, values});
   if (text.startsWith('with latest')) return values[0] === 412301 ? [{...window,kind:'event'}] : [];
   if (text.startsWith('select o.offer_id')) return [nativeOffer,legacyOnlyOffer];
   return [{earned_ep:150, spent_ep:0, granted_ep:1000}];
  });
 }};
 const store = rankingEpExchangeStore(sql);
 assert.equal((await readRankingEpExchange(store,owner,412301,61098)).window,null);
 assert.equal(calls.length,0);
 assert.equal((await readRankingEpExchange(store,owner,414201,61099)).window,null);
 assert.equal(calls.shift().values[0],414201);

 const catalog = await readRankingEpExchange(store,owner,412301,61099);
 assert.equal(catalog.earned_ep,150);
 assert.equal(catalog.granted_ep,1000);
 assert.equal(catalog.available_ep,1150);
 assert.deepEqual(catalog.window,{...window,market_kind:'event'});
 assert.deepEqual(catalog.offers,[nativeOffer,legacyOnlyOffer]);
 assert.deepEqual(calls[0].values.slice(0,2),[412301,61099]);
 assert(calls[0].values.includes('99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'));
 assert.match(calls[0].text,/saomd\.verified_event_ep_exchange_offers/);
 assert.match(calls[0].text,/saomd\.verified_event_ep_exchange_quest_rates/);
 assert.equal(calls[1].values[1],true);
 assert.equal(calls[2].values[0],true);
 assert.match(calls[2].text,/\(q\.quest_id,q\.difficulty\)=\(r\.quest_id,r\.difficulty\)/);
 assert.match(calls[2].text,/\(g\.player_id,g\.request_key\)=\(q\.player_id,q\.run_id\)/);
 assert.match(calls[2].text,/g\.acknowledged_at>=q\.completed_at and g\.acknowledged_at<p\.ends_at/);
 assert.match(calls[2].text,/saomd\.verified_event_ep_exchange_quest_rates/);
});

test('locked regular offers recheck the open event and build and ranking rates still use ranking attempts', async () => {
 const calls = [];
 const sql = {async begin(work) {
  return work(async (parts, ...values) => {
   const text = parts.join('?');
   calls.push({text, values});
   if (text.startsWith('select o.*')) return [offer];
   return [{earned_ep:70, spent_ep:0, granted_ep:0}];
  });
 }};
 const store = rankingEpExchangeStore(sql);
 await store.transaction(async tx => {
  assert.equal(await tx.lockedOffer({pack_id:'regular-market',revision:7,kind:'event'},
   offer.offer_id,414201,61101),offer);
  assert.equal((await tx.balance(owner,{pack_id:request.pack_id,revision:1,kind:'ranking'})).available_ep,70);
 });
 assert.deepEqual(calls[0].values,['regular-market',7,offer.offer_id,414201,61101]);
 assert.match(calls[0].text,/p\.original_content_id=\?/);
 assert.match(calls[0].text,/saomd\.verified_event_ep_exchange_offers/);
 assert.equal(calls[1].values[0],false);
 assert.match(calls[1].text,/saomd\.ranking_event_attempts/);
});

test('saved claims cannot be replayed with the ID of a different event', async () => {
 const store = fixture();
 await redeemRankingEpExchange(store,owner,61101,request);
 await assert.rejects(redeemRankingEpExchange(store,owner,61101,{...request,event_id:414201}),
  /belongs to another event/);
 assert.equal(store.state().gifts.length,1);
});
