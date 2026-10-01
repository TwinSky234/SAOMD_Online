import test from 'node:test';
import assert from 'node:assert/strict';
import {validateInGameScoutPreview,reconcileInGameScoutDraw} from
 '../client/r5_scout_in_game_gateway_contract.mjs';
import {prepareR5ScoutNativeDelivery} from
 '../client/r5_registered_scout_delivery.mjs';

const ORIGINAL=[11001,12001,13001,14001];
const CODE='SAO-'+'A'.repeat(20),UUID='00000000-0000-4000-8000-000000000001';
const D='a'.repeat(64);
const row=(id,native,copies,level=1,rarity=4)=>({
 character_id:id,backend_owned_id:native,copies,level,rarity,
 name:'Original master '+id,sprite_image:'native-catalogue/'+id
});
function profile(inventory,diamonds=100){
 return {version:1,build:555,scope:'registered-owned-profile',complete:true,
  formation_revision:1,player:{id:UUID,player_code:CODE,
   display_name:'Registered',diamonds,rank:1,rank_exp:0},
  inventory,party:[{slot:1,character_id:11001,backend_owned_id:5}],
  favorite_character_id:11001};
}
const first=()=>profile([row(11001,5,1,1,1)],100);
const second=()=>profile([row(11001,5,1,1,1),row(12001,9,1,1,4)],75);
function preview({digest=D,name='Default Character Scout',price=25,elevenPrice=11*price,
 pool=[12001,13001],pending=false,owned=first(),maxCount=1,
 scheduledSourceBannerId=null,art={kind:'bundled-default',key:'dream_stage_default.jpg'}}={}){
 const total=pool.length;
 return {scope:'r5-in-game-scout-preview',
  pendingDrawRequiresReconciliation:pending,ownedProfile:owned,
  catalog:{version:1,build:555,scope:'registered-live-scout-catalog',
   refresh:'on-every-scout-open',cachePolicy:'no-store',
   defaultBannerId:'personal-client555',defaultClientId:555001,catalogDigest:digest,
   drawsEnabled:true,pilotMaxCount:maxCount,scheduledSourceBannerId,
   banners:[{clientId:555001,backendBannerId:'personal-client555',displayOrder:0,
    isDefault:true,mode:'normal',name,drawsEnabled:true,
    description:scheduledSourceBannerId?'Scheduled character Scout':'Permanent personal character Scout',
    art,scheduledSourceBannerId,
    prices:[{count:1,cost:price},{count:11,cost:elevenPrice}],
    poolCount:total,totalWeight:total}],
   pool:pool.map(characterId=>({characterId,weight:1,rarity:4}))}
 };
}
function gateway({before=first(),after=second(),count=1,replayedIntent=false,
 attempted=false,digest=D}={}){
 let rows=[{character_id:12001,copies:1,rarity:4,is_new:true,
  replace_item_id:0,replace_item_amount:0}];
 if(count===11){
  rows=Array.from({length:11},(_,i)=>({
   character_id:12001,copies:i+1,rarity:4,is_new:i===0,
   replace_item_id:i===0?0:2003,replace_item_amount:i===0?0:50
  }));
  after=profile([row(11001,5,1,1,1),row(12001,9,11,1,4)],-175);
  before=profile([row(11001,5,1,1,1)],100);
 }
 return {scope:'r5-in-game-scout-prepared-pending-native-readback',
  catalogDigest:digest,requestKey:'scout_'+'A'.repeat(24),replayedIntent,
  nativeDeliveryAttempted:attempted,before,after,
  draw:{draw_id:'draw001',banner_id:'personal-client555',
   expected_catalog_digest:digest,
   cost:count===1?25:275,balance:after.player.diamonds,results:rows}};
}
test('genuine in-app Java preview displays default first with server-driven metadata',()=>{
 const out=validateInGameScoutPreview(preview(),ORIGINAL);
 assert.equal(out.bannerId,'personal-client555');
 assert.equal(out.bannerEntries[0].clientId,555001);
 assert.equal(out.bannerEntries[0].displayOrder,0);
 assert.equal(out.singleCost,25);
 assert.equal(out.elevenCost,275);
 assert.equal(out.pilotMaxCount,1);
 assert.equal(out.registeredOwnedCount,1);
 assert.equal(out.availableMasterCount,2);
 assert.equal(out.drawSubmitted,false);
});
test('next menu open reflects changed Supabase title/cost/rates without an APK reload',()=>{
 const a=validateInGameScoutPreview(preview(),ORIGINAL);
 const b=validateInGameScoutPreview(preview({digest:'b'.repeat(64),
  name:'Updated Default',price:20,pool:[13001]}),ORIGINAL);
 assert.notEqual(a.catalogDigest,b.catalogDigest);
 assert.equal(b.bannerEntries[0].name,'Updated Default');
 assert.equal(b.singleCost,20);assert.equal(b.elevenCost,220);
 assert.equal(b.availableMasterCount,1);
});
test('scheduled Supabase banner can quote 11x independently and preserves fixed client slot',()=>{
 const out=validateInGameScoutPreview(preview({
  maxCount:11,elevenPrice:250,scheduledSourceBannerId:'historical-start-dash-20011-v1',
  art:{kind:'scheduled-original',key:'20011_scout_top.png'}
 }),ORIGINAL);
 assert.equal(out.pilotMaxCount,11);
 assert.equal(out.elevenCost,250);
 assert.equal(out.scheduledSourceBannerId,'historical-start-dash-20011-v1');
 assert.equal(out.bannerEntries[0].clientId,555001);
 assert.deepEqual(out.bannerEntries[0].art,{kind:'scheduled-original',key:'20011_scout_top.png'});
});
test('one new pull reconciles trusted Java before/draw/after to actual original native owned ID',()=>{
 const quote=validateInGameScoutPreview(preview(),ORIGINAL);
 const result=reconcileInGameScoutDraw(gateway(),1,quote,ORIGINAL);
 assert.deepEqual(result.newMasterIds,[12001]);
 assert.deepEqual(result.nativeOwnedPlan.map(x=>[x.masterId,x.localId]),
  [[11001,1],[12001,2]]);
 assert.equal(result.nativeResponse.data.items[0].user_data_id,2);
 assert.equal(result.nativeResponse.data.items[0].is_new,true);
 assert.equal(result.replayed,false);
 const native=prepareR5ScoutNativeDelivery(result);
 assert.equal(native.expectedNativeCount,2);
 assert.equal(native.nativeHydrationProven,false);
});
test('one eleven Scout maps same newly acquired master to ONE native character and 11 copies',()=>{
 const quote=validateInGameScoutPreview(preview({maxCount:11}),ORIGINAL);
 // Rich fixture uses enough wallet for the 275-diamond case.
 const before=profile([row(11001,5,1,1,1)],1000);
 const after=profile([row(11001,5,1,1,1),row(12001,9,11,1,4)],725);
 const x=gateway({before,after});
 x.draw.cost=275;x.draw.balance=725;
 x.draw.results=Array.from({length:11},(_,i)=>({
  character_id:12001,copies:i+1,rarity:4,is_new:i===0,
  replace_item_id:i===0?0:2003,replace_item_amount:i===0?0:50
 }));
 const result=reconcileInGameScoutDraw(x,11,quote,ORIGINAL);
 assert.equal(result.afterOwnedCount,2);
 assert.equal(result.nativeResponse.data.items.length,11);
 assert.equal(result.nativeResponse.data.items.at(-1).total,11);
 assert.deepEqual(result.newMasterIds,[12001]);
});
test('pending result is recovery-only and forbids an automatic second native event',()=>{
 const quote=validateInGameScoutPreview(preview(),ORIGINAL);
 const x=reconcileInGameScoutDraw(gateway({attempted:true,replayedIntent:true}),1,quote,ORIGINAL);
 assert.equal(x.replayed,true);
});
test('recovered same-key committed draw can emit ONCE when Java journal says event never attempted',()=>{
 const quote=validateInGameScoutPreview(preview({digest:'b'.repeat(64)}),ORIGINAL);
 const x=gateway({replayedIntent:true,attempted:false});
 const result=reconcileInGameScoutDraw(x,1,quote,ORIGINAL);
 assert.equal(result.recoveredIntent,true);
 assert.equal(result.replayed,false,'fresh atomic claim is permitted');
 const guarded=prepareR5ScoutNativeDelivery(result);
 assert.equal(guarded.nativeHydrationProven,false);
});
test('11x reconciliation is blocked while server rollout is still max_count=1',()=>{
 const quote=validateInGameScoutPreview(preview({maxCount:1}),ORIGINAL);
 const before=profile([row(11001,5,1,1,1)],1000);
 const after=profile([row(11001,5,1,1,1),row(12001,9,11,1,4)],725);
 const x=gateway({before,after});
 x.draw.cost=275;x.draw.balance=725;
 x.draw.results=Array.from({length:11},(_,i)=>({
  character_id:12001,copies:i+1,rarity:4,is_new:i===0,
  replace_item_id:i===0?0:2003,replace_item_amount:i===0?0:50
 }));
 assert.throws(()=>reconcileInGameScoutDraw(x,11,quote,ORIGINAL),/rejected/);
});
test('remote rollout false still displays default menu but prohibits an unconfirmed/new draw plan',()=>{
 const raw=preview();
 raw.catalog.drawsEnabled=false;
 raw.catalog.pilotMaxCount=0;
 raw.catalog.banners[0].drawsEnabled=false;
 const quoted=validateInGameScoutPreview(raw,ORIGINAL);
 assert.equal(quoted.drawsEnabled,false);
 assert.equal(quoted.bannerEntries[0].clientId,555001);
 assert.throws(()=>reconcileInGameScoutDraw(gateway(),1,quoted,ORIGINAL),/rejected/);
});
test('committed recovery remains valid after live draw gate is closed',()=>{
 const raw=preview();
 raw.catalog.drawsEnabled=false;
 raw.catalog.pilotMaxCount=0;
 raw.catalog.banners[0].drawsEnabled=false;
 const quoted=validateInGameScoutPreview(raw,ORIGINAL);
 const recovered=gateway({replayedIntent:true,attempted:true});
 const result=reconcileInGameScoutDraw(recovered,1,quoted,ORIGINAL);
 assert.equal(result.recoveredIntent,true);
 assert.equal(result.replayed,true);
 assert.deepEqual(result.newMasterIds,[12001]);
 const plan=prepareR5ScoutNativeDelivery(result);
 assert.equal(plan.expectedNativeCount,2);
});
test('gateway rejects offline/extra/forged master in catalogue before exposing native buttons',()=>{
 assert.throws(()=>validateInGameScoutPreview(preview({pool:[952]}),ORIGINAL),/rejected/);
 assert.throws(()=>validateInGameScoutPreview(preview({pending:true}),ORIGINAL),/rejected/);
 assert.throws(()=>validateInGameScoutPreview(preview({digest:'unsafe'}),ORIGINAL),/rejected/);
});
test('gateway rejects wrong account, stale quote, wallet manipulation and forged newness',()=>{
 const quote=validateInGameScoutPreview(preview(),ORIGINAL);
 for(const change of [
  x=>{x.after.player.id='00000000-0000-4000-8000-000000000009';},
  x=>{x.draw.expected_catalog_digest='b'.repeat(64);},
  x=>{x.draw.balance=76;},
  x=>{x.draw.results[0].is_new=false;},
  x=>{x.draw.results[0].character_id=952;},
  x=>{x.after.inventory[1].backend_owned_id=5;}
 ]){
  const x=gateway();change(x);
  assert.throws(()=>reconcileInGameScoutDraw(x,1,quote,ORIGINAL),/rejected/);
 }
});
test('no catalogue response or draw result can silently introduce server-side executable code',()=>{
 const quote=validateInGameScoutPreview(preview(),ORIGINAL);
 const x=gateway();
 const native=reconcileInGameScoutDraw(x,1,quote,ORIGINAL);
 assert.equal(native.offlineDummyDriverMergeUsed,false);
 assert.equal(native.nativeRosterActuallyHydrated,false);
 assert.equal(native.nativeDrawDeliveryAcknowledged,false);
 assert.equal(JSON.stringify(native).includes('Bearer '),false);
});

test('multi-banner preview exposes all scheduled entries and reconciles selected digest',()=>{
 const raw=preview();
 const D2='b'.repeat(64);
 raw.catalog.catalogDigest='f'.repeat(64);
 raw.catalog.banners[0].catalogDigest=D;
 raw.catalog.banners[0].pool=raw.catalog.pool.map(x=>({...x}));
 raw.catalog.banners.push({
  clientId:720011,backendBannerId:'personal-client555',displayOrder:1,
  isDefault:false,mode:'normal',name:'Start Dash Scout',drawsEnabled:true,
  description:'Scheduled character Scout',
  art:{kind:'scheduled-original',key:'20011_scout_top.png'},
  scheduledSourceBannerId:'historical-start-dash-20011-v1',
  scheduledSourceTargetId:20011,catalogDigest:D2,
  prices:[{count:1,cost:25},{count:11,cost:250}],
  poolCount:1,totalWeight:1,pool:[{characterId:12001,weight:1,rarity:4}]
 });
 const quote=validateInGameScoutPreview(raw,ORIGINAL);
 assert.equal(quote.bannerEntries.length,2);
 assert.equal(quote.quotes[1].clientId,720011);
 assert.equal(quote.quotes[1].catalogDigest,D2);
 const result=reconcileInGameScoutDraw(gateway({digest:D2}),1,quote,ORIGINAL);
 assert.equal(result.presentationClientId,720011);
 assert.equal(result.catalogDigest,D2);
});
