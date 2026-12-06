import {test} from 'node:test';import assert from 'node:assert/strict';
import restoredOffers from './restored-diamond-shop-offers.json' with {type:'json'};
import {PACKS,checkoutParameters,checkoutURL,confirmedFreeOrder,parseSelection} from './contract.mjs';
import {creditConfirmedOrder,isBundleExhausted} from './repository.mjs';
const alice='11111111-1111-4111-8111-111111111111',bob='22222222-2222-4222-8222-222222222222';
const key='33333333-3333-4333-8333-333333333333';
const origin='https://example123.supabase.co/functions/v1/saomd-stripe-shop';
function order(){return {object:'checkout.session',id:'cs_live_abcdefghijklmnop',livemode:true,mode:'payment',status:'complete',payment_status:'no_payment_required',amount_total:0,currency:'sgd',payment_intent:null,
 client_reference_id:alice,metadata:{saomd_flow:'free-diamonds-v1',player_id:alice,product_id:'md-25',request_key:key},
 line_items:{object:'list',has_more:false,data:[{quantity:1,amount_subtotal:0,amount_total:0,currency:'sgd',price:{unit_amount:0,currency:'sgd',type:'one_time'}}]}};}
test('all pack prices are fixed at zero by the server',()=>{
 for(const pack of PACKS){const p=checkoutParameters(alice,{product_id:pack.id,request_key:key},origin);
  assert.equal(p.params.line_items[0].price_data.unit_amount,0);assert.equal(p.params.line_items[0].quantity,1);
  assert.equal(p.params.mode,'payment');assert.equal(p.params.metadata.product_id,pack.id);
  assert.equal(p.params.client_reference_id,alice);assert.equal(p.params.success_url,origin+'/complete?session_id={CHECKOUT_SESSION_ID}');
  assert.equal(p.idempotencyKey,`saomd-zero:${alice}:${key}`);
  assert.equal(p.params.payment_intent_data,undefined);assert.equal(p.params.customer_email,undefined);
 }
});
test('clients cannot override amount, currency, quantity, owner or return URLs',()=>{
 for(const [field,v] of Object.entries({amount:0,currency:'usd',quantity:2,player_id:bob,success_url:'https://example.com'}))
  assert.throws(()=>parseSelection({product_id:'md-25',request_key:key,[field]:v}));
 for(const v of [{product_id:'md-999',request_key:key},{product_id:'md-5',request_key:'arbitrary'},null,[]])assert.throws(()=>parseSelection(v));
 for(const url of ['http://example123.supabase.co/functions/v1/saomd-stripe-shop','https://example.com/functions/v1/saomd-stripe-shop',origin+'?redirect=evil',origin+'#x','https://user:pass@example123.supabase.co/functions/v1/saomd-stripe-shop'])
  assert.throws(()=>checkoutParameters(alice,{product_id:'md-5',request_key:key},url));
});
test('only authoritative complete live free sessions can be fulfilled',()=>{
 assert.equal(confirmedFreeOrder(order(),alice).pack.diamonds,25);
 for(const [field,value] of Object.entries({livemode:false,mode:'setup',status:'open',payment_status:'unpaid',amount_total:1,currency:'usd',payment_intent:'pi_example',client_reference_id:bob,id:'cs_test_abcdefghijklmnop'})){
  const s=order();s[field]=value;assert.throws(()=>confirmedFreeOrder(s,alice),field);
 }
 assert.throws(()=>confirmedFreeOrder(order(),bob));
 for(const [field,value] of Object.entries({saomd_flow:'another-shop',player_id:bob,product_id:'md-999',request_key:'bad'})){
  const s=order();s.metadata[field]=value;assert.throws(()=>confirmedFreeOrder(s,alice),field);
 }
});
test('completed paid-status zero orders require null payment intent and zero line amounts',()=>{
 const s=order();s.payment_status='paid';assert.equal(confirmedFreeOrder(s).pack.diamonds,25);
 s.amount_total=1;assert.throws(()=>confirmedFreeOrder(s));s.amount_total=0;s.payment_intent='pi_example';assert.throws(()=>confirmedFreeOrder(s));
});
test('line-item amount, quantity, completeness and currency are independently checked',()=>{
 for(const change of [s=>s.line_items.has_more=true,s=>s.line_items.data=[],s=>s.line_items.data.push(s.line_items.data[0]),
  s=>s.line_items.data[0].quantity=2,s=>s.line_items.data[0].amount_total=1,s=>s.line_items.data[0].price.unit_amount=1,
  s=>s.line_items.data[0].price.type='recurring',s=>s.line_items.data[0].currency='usd']){
  const s=order();change(s);assert.throws(()=>confirmedFreeOrder(s));
 }
});
test('checkout URL must use the actual Stripe-hosted HTTPS origin',()=>{
 assert.equal(checkoutURL('https://checkout.stripe.com/c/pay/cs_live_example#details'),'https://checkout.stripe.com/c/pay/cs_live_example#details');
 for(const url of ['https://checkout.stripe.com.evil.test/c/pay/x','http://checkout.stripe.com/c/pay/x','https://user:pass@checkout.stripe.com/c/pay/x','https://checkout.stripe.com:444/c/pay/x','https://checkout.stripe.com/other'])assert.throws(()=>checkoutURL(url));
});
function database(){
 const data={wallet:10,ledger:[],gifts:[],otherWallet:70,formation:{selected:2,members:[1,2,0]}};let tail=Promise.resolve();let writes=0;
 return {data,failGift:false,get writes(){return writes;},begin(fn){const job=tail.then(async()=>{
  const before=structuredClone(data);
  const tx=async(parts,...v)=>{const q=parts.join('?').replace(/\s+/g,' ').trim();
   if(q.startsWith('select diamonds')){assert.match(q,/for update$/);assert.equal(v[0],alice);return [{diamonds:data.wallet}];}
   if(q.startsWith('select id,delta,reason'))return data.ledger.filter(x=>x.player===v[0]&&x.key===v[1]);
   if(q.startsWith('select exists(select 1 from saomd.currency_ledger')){
    const purchases=data.ledger.filter(x=>x.player===v[0]&&x.reason===v[1]&&x.key!==v[2]);
    return [{exhausted:purchases.length>v[3]}];
   }
   if(q.startsWith('update saomd.players set diamonds=')){assert.equal(v[1],alice);data.wallet=v[0];++writes;return [];}
   if(q.startsWith('insert into saomd.currency_ledger')){data.ledger.push({id:v[0],player:v[1],delta:v[2],balance_after:v[3],reason:v[4],key:v[5]});return [];}
   if(q.startsWith('insert into saomd.gifts')){if(this.failGift)throw Error('Gift write failed');data.gifts.push({player:v[0],key:v[1],item:v[2],amount:v[3]});return [];}
   throw Error('Unexpected SQL');
  };
  try{return await fn(tx);}catch(e){Object.assign(data,before);throw e;}
 });tail=job.catch(()=>{});return job;}};
}
test('concurrent webhook/status fulfillment credits only once and preserves formation',async()=>{
 const db=database(),formation=structuredClone(db.data.formation);
 const replies=await Promise.all(Array.from({length:8},()=>creditConfirmedOrder(db,order(),alice)));
 assert.equal(db.data.wallet,35);assert.equal(db.data.ledger.length,1);assert.equal(db.writes,1);
 assert.equal(replies.filter(r=>!r.replayed).length,1);assert.deepEqual(db.data.formation,formation);assert.equal(db.data.otherWallet,70);
});
test('original bundle bonus and diamonds commit together and replay only once',async()=>{
 const db=database(),session=order();session.metadata.product_id='bundle-9500901';
 db.failGift=true;await assert.rejects(creditConfirmedOrder(db,session,alice),/Gift write failed/);
 assert.equal(db.data.wallet,10);assert.deepEqual(db.data.ledger,[]);assert.deepEqual(db.data.gifts,[]);
 db.failGift=false;await Promise.all([creditConfirmedOrder(db,session,alice),creditConfirmedOrder(db,session,alice)]);
 assert.equal(db.data.wallet,185);assert.equal(db.data.ledger.length,1);
 assert.deepEqual(db.data.gifts.map(x=>[x.player,x.item,x.amount]),[[alice,20002,10],[alice,21001,10]]);
});
test('replacement session after Stripe idempotency expiry still cannot double-grant',async()=>{
 const db=database();await creditConfirmedOrder(db,order());db.data.wallet=12;
 const next=order();next.id='cs_live_anotherabcdefghijk';const replay=await creditConfirmedOrder(db,next,alice);
 assert.equal(replay.diamonds,12);assert.equal(replay.replayed,true);assert.equal(db.data.ledger.length,1);
 next.metadata.product_id='md-700';await assert.rejects(()=>creditConfirmedOrder(db,next));assert.equal(db.data.wallet,12);
});
test('limited restored bundles award only their allowed purchases despite parallel sessions',async()=>{
 for(const limit of [1,2,3]){
  const pack=PACKS.find(pack=>pack.limit===limit);
  assert.ok(pack,`Missing archived bundle with limit ${limit}`);
  const db=database();
  const orders=Array.from({length:limit+3},()=>{
   const session=order();
   session.metadata={...session.metadata,product_id:pack.id,request_key:crypto.randomUUID()};
   return session;
  });
  const before=await db.begin(tx=>isBundleExhausted(tx,alice,pack,orders[0].metadata.request_key));
  assert.equal(before,false);
  const receipts=await Promise.all(orders.map(session=>creditConfirmedOrder(db,session,alice)));
  assert.equal(receipts.filter(receipt=>receipt.credited===pack.diamonds).length,limit);
  assert.equal(db.data.wallet,10+limit*pack.diamonds);
  assert.deepEqual(receipts.at(-1),{player_id:alice,product_id:pack.id,status:'exhausted',credited:false});
  const [first]=orders;
  assert.equal(await db.begin(tx=>isBundleExhausted(tx,alice,pack,first.metadata.request_key)),false);
  assert.equal(await db.begin(tx=>isBundleExhausted(tx,alice,pack,orders.at(-1).metadata.request_key)),true);
  assert.equal((await creditConfirmedOrder(db,first,alice)).replayed,true);
  assert.equal((await creditConfirmedOrder(db,orders.at(-1),alice)).status,'exhausted');
  assert.equal(db.data.ledger.length,limit);
  assert.equal(db.data.gifts.length,limit*pack.bonus.length);
 }
});
test('restored orders credit the verified Diamond amount and preserve item gifts',async()=>{
 for(const offer of restoredOffers){
  const db=database(),session=order();
  session.metadata.product_id=offer.id;
  assert.equal((await creditConfirmedOrder(db,session,alice)).credited,offer.diamonds);
  assert.deepEqual(db.data.gifts.map(gift=>[gift.key,gift.item,gift.amount]),
   offer.bonus.map(([,item,amount])=>[`stripe-zero:${key}:${item}`,item,amount]));
 }
});
test('unverified/cross-owner sessions and wallet overflow never grant',async()=>{
 const db=database();await assert.rejects(()=>creditConfirmedOrder(db,order(),bob));assert.equal(db.writes,0);
 const incomplete=order();incomplete.status='open';await assert.rejects(()=>creditConfirmedOrder(db,incomplete));assert.equal(db.writes,0);
 db.data.wallet=2147483640;await assert.rejects(()=>creditConfirmedOrder(db,order()));assert.equal(db.data.wallet,2147483640);assert.equal(db.data.ledger.length,0);
});
