import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {DEFAULT_ID,DEFAULT_CLIENT_ID,defaultScoutCatalogFromRows,
 scheduledScoutCatalogFromRows,composeLiveScoutCatalog,composeLiveScoutMenu}
 from './scout_live_catalog_contract.mjs';
const banner=(values={})=>({id:DEFAULT_ID,active:true,provenance:'personal',
 name:'Default Character Scout',cost:25,registered_live_draw_enabled:false,
 draw_options:null,step_rules:null,...values});
const entries=()=>[
 {character_id:12001,rarity:4,weight:2},
 {character_id:13001,rarity:5,weight:3}
];
const sha=s=>createHash('sha256').update(JSON.stringify(s)).digest('hex');
test('default banner is first and immediately displayable via original client banner ID',()=>{
 const b=defaultScoutCatalogFromRows(banner(),entries());
 const out=composeLiveScoutCatalog(b,sha(b.canonical));
 assert.equal(out.defaultBannerId,DEFAULT_ID);
 assert.equal(out.defaultClientId,DEFAULT_CLIENT_ID);
 assert.equal(out.banners.length,1);
 assert.equal(out.banners[0].displayOrder,0);
 assert.equal(out.banners[0].isDefault,true);
 assert.equal(out.banners[0].clientId,555001);
 assert.equal(out.banners[0].name,'Default Character Scout');
 assert.deepEqual(out.banners[0].prices,[{count:1,cost:25},{count:11,cost:275}]);
 assert.equal(out.refresh,'on-every-scout-open');
 assert.equal(out.drawsEnabled,false,'read-only preview is the safe migration default');
 assert.equal(out.banners[0].drawsEnabled,false);
 assert.equal(out.cachePolicy,'no-store');
 assert.equal(out.pool.length,2);
});
test('catalogue digest is deterministic over pool ordering but changes after Supabase admin updates',()=>{
 const a=defaultScoutCatalogFromRows(banner(),entries());
 const reversed=defaultScoutCatalogFromRows(banner(),entries().reverse());
 assert.equal(sha(a.canonical),sha(reversed.canonical));
 const changedName=defaultScoutCatalogFromRows(banner({name:'Reopened Scout'}),entries());
 const changedPrice=defaultScoutCatalogFromRows(banner({cost:20}),entries());
 const switched=defaultScoutCatalogFromRows(
  banner({registered_live_draw_enabled:true}),entries());
 assert.notEqual(sha(a.canonical),sha(switched.canonical));
 assert.equal(switched.display.drawsEnabled,true);
 const changedWeight=defaultScoutCatalogFromRows(banner(),[
  {character_id:12001,rarity:4,weight:4},{character_id:13001,rarity:5,weight:3}
 ]);
 for(const update of [changedName,changedPrice,changedWeight])
  assert.notEqual(sha(a.canonical),sha(update.canonical));
 assert.deepEqual(changedPrice.display.prices,[{count:1,cost:20},{count:11,cost:220}]);
});
test('scheduled normal banner projects into fixed client slot with independent 11x price and original art',()=>{
 const scheduled={
  id:'historical-start-dash-20011-v1',active:true,provenance:'historical_verified',
  name:'Start Dash Scout',historical_source_id:20011,cost:25,registered_live_draw_enabled:false,
  step_rules:null,historical_art_file:'20011_scout_top.png',
  starts_at:'2026-10-01T00:00:00Z',ends_at:'2026-10-08T00:00:00Z',
  draw_options:{revision:3,options:[{count:1,cost:25},{count:11,cost:250}]}
 };
 const b=defaultScoutCatalogFromRows(
  banner({registered_live_draw_enabled:true}),entries(),scheduled);
 const out=composeLiveScoutCatalog(b,sha(b.canonical));
 assert.equal(out.defaultBannerId,DEFAULT_ID);
 assert.equal(out.scheduledSourceBannerId,scheduled.id);
 assert.equal(out.banners[0].backendBannerId,DEFAULT_ID);
 assert.equal(out.banners[0].scheduledSourceBannerId,scheduled.id);
 assert.deepEqual(out.banners[0].prices,[{count:1,cost:25},{count:11,cost:250}]);
 assert.deepEqual(out.banners[0].art,{kind:'scheduled-original',key:'20011_scout_top.png'});
 assert.equal(out.banners[0].startsAt,Date.parse(scheduled.starts_at)/1000);
 assert.equal(out.banners[0].endsAt,Date.parse(scheduled.ends_at)/1000);
 assert.ok(!Object.hasOwn(defaultScoutCatalogFromRows(banner(),entries()).display,'endsAt'));
 const extended=defaultScoutCatalogFromRows(banner({registered_live_draw_enabled:true}),entries(),
  {...scheduled,ends_at:'2026-10-10T08:00:00+08:00'});
 assert.equal(extended.display.endsAt,Date.parse('2026-10-10T00:00:00Z')/1000);
 assert.equal(sha(extended.canonical),sha(b.canonical),'Display-only dates preserve in-flight draw digests');
 const malformed=defaultScoutCatalogFromRows(banner({registered_live_draw_enabled:true}),entries(),
  {...scheduled,ends_at:'invalid'});
 assert.ok(!Object.hasOwn(malformed.display,'endsAt'));
 assert.equal(sha(malformed.canonical),sha(b.canonical));
 assert.equal(out.drawsEnabled,true);
 assert.equal(b.canonical.selectedSourceBannerId,scheduled.id);
});
test('catalogue fails closed for duplicate/invalid master, absent banner or price overflow',()=>{
 const failures=[
  ()=>defaultScoutCatalogFromRows(banner({active:false}),entries()),
  ()=>defaultScoutCatalogFromRows(banner({provenance:'historical_verified'}),entries()),
  ()=>defaultScoutCatalogFromRows(banner(),entries(),{
    id:'bad-scheduled',active:true,provenance:'historical_verified',name:'Bad',
    historical_source_id:20011,cost:25,step_rules:null,historical_art_file:'../bad.png',
    starts_at:'2026-10-01T00:00:00Z',ends_at:'2026-10-02T00:00:00Z',
    draw_options:{revision:1,options:[{count:1,cost:25},{count:11,cost:250}]}
   }),
  ()=>defaultScoutCatalogFromRows(banner({step_rules:{revision:1}}),entries()),
  ()=>defaultScoutCatalogFromRows(banner({cost:2147483647}),entries()),
  ()=>defaultScoutCatalogFromRows(banner(),[]),
  ()=>defaultScoutCatalogFromRows(banner(),[entries()[0],entries()[0]]),
  ()=>defaultScoutCatalogFromRows(banner(),[{character_id:952,weight:0,rarity:4}]),
  ()=>defaultScoutCatalogFromRows(banner(),[{character_id:12001,weight:1,rarity:7}])
 ];
 for(const make of failures)assert.throws(make,/Invalid default Scout catalogue/);
 assert.throws(()=>composeLiveScoutCatalog(defaultScoutCatalogFromRows(banner(),entries()),'bad'),
  /Invalid default Scout catalogue/);
});

test('live menu keeps Dream Stage first and exposes every supplied scheduled normal banner',()=>{
 const gate=banner({registered_live_draw_enabled:true});
 const scheduled=(id,name)=>({
  id:'historical-'+id+'-v1',active:true,provenance:'historical_verified',
  name,historical_source_id:id,cost:25,registered_live_draw_enabled:false,
  step_rules:null,historical_art_file:id+'_scout_top.png',
  starts_at:'2026-10-01T00:00:00Z',ends_at:'2026-10-08T00:00:00Z',
  draw_options:{revision:1,options:[{count:1,cost:25},{count:11,cost:250}]}
 });
 const fallback=defaultScoutCatalogFromRows(gate,entries());
 const a=scheduledScoutCatalogFromRows(gate,entries(),scheduled(20011,'Start Dash'));
 const rateUp=scheduled(20012,'SAO Rate-Up');
 rateUp.draw_options.featured_character_ids=[13001];
 const b=scheduledScoutCatalogFromRows(gate,entries(),rateUp);
 const records=[fallback,a,b].map(bundle=>({bundle,digest:sha(bundle.canonical)}));
 const out=composeLiveScoutMenu(records,sha(records.map(x=>x.bundle.canonical)));
 assert.equal(out.banners.length,3);
 assert.deepEqual(out.banners.map(x=>x.clientId),[555001,720011,720012]);
 assert.deepEqual(out.banners.map(x=>x.isDefault),[true,false,false]);
 assert.deepEqual(out.scheduledSourceTargetIds,[20011,20012]);
 assert.equal(out.banners[1].catalogDigest,records[1].digest);
 assert.equal(out.banners[2].art.key,'20012_scout_top.png');
 assert.deepEqual(out.banners[2].featuredCharacterIds,[13001]);
 rateUp.draw_options.featured_character_ids=[99999];
 assert.throws(()=>scheduledScoutCatalogFromRows(gate,entries(),rateUp),/outside the configured pool/);
});
import {readFileSync} from 'node:fs';
import {registeredStepUpCatalogFromRows,STEP_UP_CLIENT_BASE,STEP_UP_PILOT_ID}
 from './scout_live_catalog_contract.mjs';
import {slotPool} from './step_up.mjs';

test('archive Step-Up offers eleven pulls, advances quotes, and guarantees only the featured pair',()=>{
 const fixture=JSON.parse(readFileSync(new URL(
  '../../../catalog/step_up_pilot/promised_sword_21181_personal_v2.json',import.meta.url)));
 const {side_options,...step_rules}=fixture.step_rules;
 const source=banner({id:STEP_UP_PILOT_ID,registered_live_draw_enabled:true,step_rules});
 const fallback=banner({registered_live_draw_enabled:true});
 const pool=fixture.pool.map(row=>({...row,character_id:row.id}));
 const plans=Array.from({length:7},(_,i)=>registeredStepUpCatalogFromRows(fallback,source,pool,i));
 assert.deepEqual(plans.map(x=>x.display.prices),[125,250,200,250,250,250,250].map(cost=>[{count:11,cost}]));
 assert.deepEqual(plans.map(x=>x.display.stepUp.step),[1,2,3,4,5,6,6]);
 assert.deepEqual(plans.map(x=>x.display.clientId),[1,2,3,4,5,6,7].map(i=>STEP_UP_CLIENT_BASE+i));
 assert.equal(new Set(plans.map(x=>sha(x.canonical))).size,plans.length);
 assert.equal(plans[4].plan.guaranteed_count,1);
 assert.equal(slotPool(plans[4].plan,9).length,591);
 assert.deepEqual(slotPool(plans[4].plan,10).map(row=>row.character_id),[16005,26006]);
 const percent=plan=>100*plan.pool.reduce((sum,row)=>sum+(row.rarity===6?row.weight:0),0)/
  plan.pool.reduce((sum,row)=>sum+row.weight,0);
 assert.ok(Math.abs(percent(plans[0].plan)-3)<0.001);
 assert.ok(Math.abs(percent(plans[2].plan)-4.5)<0.001);
 assert.ok(Math.abs(percent(plans[5].plan)-6)<0.001);
 assert.throws(()=>registeredStepUpCatalogFromRows(banner(),source,pool,0));
});
