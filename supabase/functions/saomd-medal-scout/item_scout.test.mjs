import assert from 'node:assert/strict';
import test from 'node:test';
import {drawItemScout,drawMedalScout,readCharacterRecordCrystals,readItemScouts,readLegacyMedalReceipt,readMedalScouts} from './repository.mjs';
import {anniversaryTicketCampaigns,assaultTeamRecordCrystal,globalTicketCampaigns,itemScoutRules} from './item_scout_rules.mjs';
import {shopCrystalCampaigns} from './crystal_scout_rules.mjs';
import {firstShopCrystalBuild} from './shop_crystal_schedule.mjs';
import {packID,rules} from './sword_dance.mjs';
import {recordCrystalCatalogRequestContext,scoutRequestContext} from './scout_context.mjs';

const player='4394d5cc-47d7-481a-bcb8-519b82f47e10';
const other='1341ed7d-d1c0-4a7e-9af9-da5fc8a617fb';
const ruleFor=currency=>itemScoutRules.find(rule=>rule.currency===currency);
const request=(currency,expected_items)=>({banner_id:ruleFor(currency).id,revision:2,expected_items,
 request_key:'item_scout_fd7847a9-15b0-4d32-9e22-afd91c6e1af8'});
const privatePreviews = new Map([
 [905601,{event:'preview-61106-april',scout:'preview-61106-april-crystal-scout',revision:61106}],
 [906301,{event:'preview-61106-lesson',scout:'preview-61106-lesson-crystal-scout',revision:61106}],
 [423901,{event:'preview-61106-august-event',scout:'preview-61106-august-character-crystal',revision:61113}],
]);

function repository() {
 const packs=new Set(), banners=new Set(), gates=new Set([player,other]), packEvents=new Map(), events=new Map(), titles=new Map();
 const previews=new Map([...privatePreviews.keys()].map(id=>[id,{
  owners:new Set(),open:true,starts_at:'2026-11-28T04:00:00Z',ends_at:'2026-11-28T06:00:00Z',
 }]));
 const assaultTeam={owners:new Set(),bonuses:new Set(),publicOpen:false,previewOpen:false,archiveVerified:true,artworkVerified:true};
 const shopCrystalWindows=new Map();
 const characters=new Map([...itemScoutRules,...rules].flatMap(rule=>rule.pool).map(row=>[row.id,row]));
 let balances=new Map(), draws=new Map(), owned=new Map();
 const inventoryKey=(owner,id)=>owner+':'+id;
 const read=(owner,id)=>balances.get(inventoryKey(owner,id))??0;
 const tx=async(strings,...values)=>{
  const statement=strings.join('?');
  if(statement.includes('select diamonds from'))return [{diamonds:11}];
  if(statement.includes('select enabled from'))return [{enabled:gates.has(values[0])}];
  if(statement.includes("m.payload->>'name' as title"))return values[1].map(record_key=>({record_key,title:titles.get(Number(record_key))}));
  if(statement.includes('original_days as')){
   const {anchor,lastBonus,packID,previewPackID,firstBuild}=assaultTeamRecordCrystal;
   assert.deepEqual(values.slice(0,4),[anchor,lastBonus,anchor,lastBonus]);
   assert.deepEqual(values.slice(6,9),[packID,previewPackID,anchor]);
   assert.match(statement,/login_bonus_campaign_schedule/);
   assert.match(statement,/s\.starts_at=b\.starts_at\+\(s\.campaign_id-\?\)\*interval '24 hours'/);
   assert.match(statement,/p\.ends_at>=b\.starts_at\+\?\*interval '24 hours'/);
   assert.match(statement,/count\(distinct id\)=\? from archive/);
   assert.match(statement,/\(f\.logical_path,f\.sha256,f\.byte_size\)=\(\?,\?,\?\)/);
   assert.match(statement,/pa\.pack_id=p\.id and pa\.player_id=\?/);
   const owner=values.find(value=>value===player||value===other);
   if(values[10]<firstBuild||!assaultTeam.archiveVerified||!assaultTeam.artworkVerified)return [];
   if(assaultTeam.publicOpen&&assaultTeam.bonuses.size===lastBonus-anchor+1)
    return [{revision:2,starts_at:'2027-01-01',ends_at:'2027-01-20'}];
   return assaultTeam.previewOpen&&assaultTeam.owners.has(owner)?
    [{revision:61113,starts_at:'2026-11-28T04:00:00Z',ends_at:'2026-11-28T06:00:00Z'}]:[];
  }
  if(statement.includes('join saomd.scout_archive_urls a')&&statement.includes('cardinality(p.dependencies)=0')){
   const [logical,sha256,bytes,path,,,pack,anchor,,build,,,currency,,,name]=values;
   assert.match(statement,/p\.status='published' and p\.enabled/);
   assert.match(statement,/p\.starts_at<=statement_timestamp\(\) and statement_timestamp\(\)<p\.ends_at/);
   assert.match(statement,/p\.revision=\(select max\(revision\)/);
   const campaign=shopCrystalCampaigns.find(row=>row.packID===pack);
   assert.deepEqual({anchor,currency,path,sha256,bytes,name},{
    anchor:campaign.anchor,currency:campaign.currency,path:campaign.path,
    sha256:campaign.sha256,bytes:campaign.bytes,name:campaign.name,
   });
   assert.equal(logical,'en/images/lottery/'+path);
   const row=shopCrystalWindows.get(pack);
   return row?.published&&row.archived&&build>=firstShopCrystalBuild?
    [{revision:2,starts_at:'2026-12-25',ends_at:'2027-01-03'}]:[];
  }
  if(statement.includes('select revision,starts_at,ends_at'))return packs.has(values[0])&&values[2]>=61095?
   [{revision:2,starts_at:'2027-01-01',ends_at:'2027-01-07',...packEvents.get(values[0])}]:[];
  if(statement.includes('join saomd.ios_preview_audience pa')){
   assert.match(statement,/pa\.player_id=\?/);
   assert.match(statement,/ea\.player_id=pa\.player_id/);
   assert.match(statement,/e\.id=\? and e\.id=any\(p\.dependencies\)/);
   const [eventPack,owner,scoutPack,revision,eventID,,,build]=values;
   assert.deepEqual({event:eventPack,scout:scoutPack,revision},privatePreviews.get(eventID));
   const preview=previews.get(eventID);
   return preview.open&&preview.owners.has(owner)&&build>=revision?
    [{revision,starts_at:preview.starts_at,ends_at:preview.ends_at}]:[];
  }
  if(statement.includes('from saomd.ios_content_packs e')){
   const [scoutStarts,scoutEnds,,,dependencies,eventID]=values;
   assert.match(statement,/e.revision=\(select max\(revision\)/);
   assert.match(statement,/e.status='published' and e.enabled and e.dependencies_verified/);
   assert.match(statement,/starts_at.*<=statement_timestamp\(\)/);
   assert.match(statement,/ends_at.*>statement_timestamp\(\)/);
   return dependencies.map(id=>events.get(id)).filter(row=>row?.id===eventID&&row.open).map(row=>({
    starts_at:[row.starts_at,scoutStarts].sort()[1],ends_at:[row.ends_at,scoutEnds].sort()[0],
   }));
  }
  if(statement.includes('select id from saomd.banners'))return banners.has(values[0])?[{id:values[0]}]:[];
  if(statement.includes('from saomd.characters'))return values[0].map(id=>characters.get(id)).filter(Boolean).map(row=>({...row,name:'Unit '+row.id,attribute:3}));
  if(statement.includes('select amount from'))return [{amount:read(...values)}];
  if(statement.includes('select banner_id,response'))return draws.has(inventoryKey(...values))?[draws.get(inventoryKey(...values))]:[];
  if(statement.includes('from saomd.draws d')&&statement.includes('as exhausted')){
   const [owner,banner,offset]=values;
   const count=[...draws].filter(([key,entry])=>key.startsWith(owner+':')&&entry.banner_id===banner).length;
   return [{exhausted:count>offset}];
  }
  if(statement.includes('select response from saomd.draws'))return draws.has(inventoryKey(...values))?[draws.get(inventoryKey(...values))]:[];
  if(statement.includes('update saomd.item_inventory')){
   const [cost,owner,id,expected]=values;
   assert.match(statement,/where player_id=\? and item_id=\? and amount=\?/);
   if(read(owner,id)!==expected)return [];
   balances.set(inventoryKey(owner,id),expected-cost);return [{amount:expected-cost}];
  }
  if(statement.includes('insert into saomd.inventory')){
   const key=inventoryKey(...values),copies=(owned.get(key)??0)+1;owned.set(key,copies);return [{copies}];
  }
  if(statement.includes('insert into saomd.item_inventory')){
   const [owner,id,amount]=values;balances.set(inventoryKey(owner,id),read(owner,id)+amount);return [];
  }
  if(statement.includes('insert into saomd.draws')){
   const [,owner,key,banner_id,response]=values;draws.set(inventoryKey(owner,key),{banner_id,response});return [];
  }
  assert.fail('Unexpected query: '+statement);
 };
 tx.json=value=>structuredClone(value);
 const sql=Object.assign(tx,{begin:async operation=>{
  const saved=[new Map(balances),new Map(draws),new Map(owned)];
  try{return await operation(tx);}catch(error){[balances,draws,owned]=saved;throw error;}
 }});
 return {sql,packs,banners,gates,characters,packEvents,events,titles,previews,assaultTeam,shopCrystalWindows,read,fund:(owner,id,amount)=>balances.set(inventoryKey(owner,id),amount),
  count:()=>draws.size};
}

test('original Shop Crystal guarantees and poster pins produce build-gated catalogue rows',async()=>{
 const r=repository();
 for(const {packID,currency} of shopCrystalCampaigns){
  r.shopCrystalWindows.set(packID,{published:true,archived:true});
  r.banners.add(ruleFor(currency).banner);
  r.fund(player,currency,10);
 }
 assert.deepEqual((await readCharacterRecordCrystals(r.sql,player,firstShopCrystalBuild-1)).catalogs,[]);
 const index=await readCharacterRecordCrystals(r.sql,player,firstShopCrystalBuild);
 assert.deepEqual(index.catalogs.map(row=>row.event_id),shopCrystalCampaigns.map(campaign=>campaign.anchor));
 const scheduled=index.catalogs.flatMap(catalog=>catalog.banners);
 assert.deepEqual(scheduled.map(banner=>banner.item_id),[30012,30013,30098]);
 assert.deepEqual(scheduled.map(banner=>[...new Set(banner.pool.map(row=>row.rarity))]),[[4,5],[5],[6]]);
 for(const offer of scheduled){
  assert.equal(offer.cost,10);
  assert.equal(offer.item_balance,10);
  assert.equal(offer.pool.reduce((sum,row)=>sum+row.weight,0),10000);
  assert.equal(offer.approximate_odds,true);
 }
 r.shopCrystalWindows.get(shopCrystalCampaigns[0].packID).archived=false;
 assert.equal((await readCharacterRecordCrystals(r.sql,player,firstShopCrystalBuild)).catalogs.length,2);
});

test('the original 2018 one-draw cap survives reopening and never credits a second draw',async()=>{
 const r=repository(),rule=ruleFor(30013),campaign=shopCrystalCampaigns.find(row=>row.currency===30013);
 r.shopCrystalWindows.set(campaign.packID,{published:true,archived:true});
 r.banners.add(rule.banner);
 r.fund(player,30013,20);
 const original=request(30013,20);
 const draw=await drawItemScout(r.sql,player,firstShopCrystalBuild,original,()=>0,campaign.anchor);
 assert.equal(draw.result.rarity,5);
 assert.equal(r.read(player,30013),10);
 assert.equal((await readCharacterRecordCrystals(r.sql,player,firstShopCrystalBuild)).catalogs.length,0);
 const second={...original,expected_items:10,request_key:'item_scout_d40e1153-9578-4f39-82b0-6a177ba391d9'};
 await assert.rejects(drawItemScout(r.sql,player,firstShopCrystalBuild,second,()=>0,campaign.anchor),/redemption limit reached/);
 assert.equal(r.read(player,30013),10);
 assert.equal(r.count(),1);
 r.shopCrystalWindows.get(campaign.packID).published=false;
 assert.deepEqual(await drawItemScout(r.sql,player,firstShopCrystalBuild,original,()=>0,campaign.anchor),draw);
});

function stageAssaultTeamBonus(r){
 const {anchor,lastBonus}=assaultTeamRecordCrystal;
 for(let campaign=anchor;campaign<=lastBonus;campaign++)r.assaultTeam.bonuses.add(campaign);
 r.assaultTeam.publicOpen=true;
 r.banners.add(ruleFor(30006).banner);
}

test('the character Crystal index uses owner-bound quotes and original event windows',async()=>{
 const r=repository(),build=61113,publicEvent=417901,previewEvent=905601,directEvent=assaultTeamRecordCrystal.anchor;
 const stage=(currency,event,open)=>{
  const rule=ruleFor(currency),pack=rule.eventPacks?.[event]??rule.packID,companion='event-'+event;
  r.packs.add(pack);r.banners.add(rule.banner);
  r.packEvents.set(pack,{original_content_id:event,dependencies:[companion]});
  r.events.set(companion,{id:event,open,starts_at:'2027-01-03',ends_at:'2027-01-05'});
 };
 stageAssaultTeamBonus(r);
 stage(30094,publicEvent,true);
 stage(30122,423501,false);
 stage(60053,publicEvent,true);
 r.titles.set(publicEvent,'Brilliant Bosses in the Dreaming City ~Part 2~');
 r.titles.set(previewEvent,'MORE DEBAN Special Quest');
 r.titles.set(423501,'Nostalgic Memories ~ SAO・ALO ~');
 r.previews.get(previewEvent).owners.add(player);
 for(const rule of itemScoutRules.filter(rule=>rule.currency===30090))r.banners.add(rule.banner);
 r.fund(player,30094,20);r.fund(other,30094,9);r.fund(player,30090,10);

 const indexed=await readCharacterRecordCrystals(r.sql,player,build);
 const publicCatalog=await readItemScouts(r.sql,player,build,publicEvent);
 assert.equal(publicCatalog.banners.find(banner=>banner.item_id===60053).currency_kind,undefined);
 assert.deepEqual(indexed,{version:1,build,scope:'registered-character-record-crystals',player_id:player,catalogs:[
  {event_id:directEvent,title:assaultTeamRecordCrystal.name,banners:(await readItemScouts(r.sql,player,build,directEvent)).banners},
  {event_id:publicEvent,title:r.titles.get(publicEvent),banners:publicCatalog.banners.filter(banner=>banner.item_id===30094)},
  {event_id:previewEvent,title:r.titles.get(previewEvent),banners:(await readItemScouts(r.sql,player,build,previewEvent)).banners},
 ]});
 assert.deepEqual(indexed.catalogs.map(catalog=>catalog.banners.map(banner=>[banner.item_id,banner.item_balance])),[
  [[30006,0]],[[30094,20]],[[30090,10],[30090,10]],
 ]);
 assert.ok(indexed.catalogs.flatMap(catalog=>catalog.banners).every(banner=>banner.currency_kind==='character-record-crystal'));
 assert.ok(indexed.catalogs.flatMap(catalog=>catalog.banners).every(banner=>banner.draw_mode==='weighted-random'));
 assert.equal(indexed.catalogs[1].banners[0].expires_at,'2027-01-05');
 const others=await readCharacterRecordCrystals(r.sql,other,build);
 assert.deepEqual(others.catalogs.map(catalog=>catalog.event_id),[directEvent,publicEvent]);
 assert.equal(others.catalogs[1].banners[0].item_balance,9);
 r.gates.delete(other);
 assert.deepEqual((await readCharacterRecordCrystals(r.sql,other,build)).catalogs,[]);
});

test('Assault Team uses the pinned login anchor, protects its preview, and replays only the original draw',async()=>{
 const r=repository(),{anchor,firstBuild:build,name}=assaultTeamRecordCrystal,currency=30006;
 stageAssaultTeamBonus(r);
 r.assaultTeam.previewOpen=true;
 r.assaultTeam.owners.add(player);
 r.assaultTeam.bonuses.delete(144);
 r.fund(player,currency,10);r.fund(other,currency,10);
 const previews=await readCharacterRecordCrystals(r.sql,player,build);
 assert.equal(previews.catalogs.length,1);
 const {event_id,title,banners}=previews.catalogs[0];
 const [quote]=banners;
 assert.equal(event_id,anchor);
 assert.equal(title,name);
 assert.equal(quote.artwork,'140111_crystal_top.png');
 assert.equal(quote.item_balance,10);
 assert.equal(quote.cost,10);
 assert.equal(quote.revision,61113);
 assert.equal(quote.draw_mode,'weighted-random');
 assert.deepEqual((await readItemScouts(r.sql,other,build,anchor)).banners,[]);
 assert.deepEqual((await readItemScouts(r.sql,player,build-1,anchor)).banners,[]);
 assert.deepEqual((await readItemScouts(r.sql,player,build,144)).banners,[]);
 const input={...request(currency,10),revision:quote.revision};
 await assert.rejects(()=>drawItemScout(r.sql,other,build,input,()=>0,anchor),/rotated/);
 await assert.rejects(()=>drawItemScout(r.sql,player,build,input,()=>0,144),/rotated/);
 const receipt=await drawItemScout(r.sql,player,build,input,()=>0,anchor);
 assert.equal(receipt.event_id,anchor);
 assert.equal(receipt.result.character_id,65001);
 assert.equal(receipt.items_after,0);
 assert.equal(receipt.diamonds,11);
 r.assaultTeam.previewOpen=false;
 assert.deepEqual(await drawItemScout(r.sql,player,build,input,()=>9999,anchor),receipt);
 assert.equal(r.count(),1);
 r.assaultTeam.bonuses.add(144);
 r.assaultTeam.archiveVerified=false;
 assert.deepEqual((await readItemScouts(r.sql,other,build,anchor)).banners,[]);
 r.assaultTeam.archiveVerified=true;
 r.assaultTeam.artworkVerified=false;
 assert.deepEqual((await readItemScouts(r.sql,other,build,anchor)).banners,[]);
 r.assaultTeam.artworkVerified=true;
 const [scheduled]=(await readItemScouts(r.sql,other,build,anchor)).banners;
 assert.equal(scheduled.revision,2);
 assert.equal(scheduled.expires_at,'2027-01-20');
 assert.equal(scheduled.item_balance,10);
});

test('the character Crystal index takes just a supported build and keeps normal quotes event-scoped',()=>{
 const context=value=>recordCrystalCatalogRequestContext(new URLSearchParams(value));
 assert.deepEqual(context('build=61108'),{build:61108,buildText:'61108',eventID:null});
 for(const value of ['','build=61107','build=061108','build=61108&build=61109','build=61108&event_id=417901']){
  assert.equal(context(value),null);
 }
 assert.equal(scoutRequestContext(new URLSearchParams('build=61108')),null);
});

test('August selectable Crystal exposes owner-scoped deterministic options and awards the chosen variant',async()=>{
 const r=repository(),event=423901,currency=30124,build=61113;
 const variants=itemScoutRules.filter(rule=>rule.currency===currency);
 for(const rule of variants)r.banners.add(rule.banner);
 r.titles.set(event,'August selectable Scout');
 r.previews.get(event).owners.add(player);
 r.fund(player,currency,10);
 const {catalogs}=await readCharacterRecordCrystals(r.sql,player,build);
 assert.equal(catalogs.length,1);
 assert.equal(catalogs[0].event_id,event);
 assert.equal(catalogs[0].banners.length,10);
 assert.ok(catalogs[0].banners.every(row=>row.draw_mode==='selectable'&&row.pool.length===1&&row.pool[0].weight===10000));
 assert.deepEqual((await readCharacterRecordCrystals(r.sql,other,build)).catalogs,[]);
 assert.deepEqual((await readCharacterRecordCrystals(r.sql,player,build-1)).catalogs,[]);
 const chosen=catalogs[0].banners[3];
 const receipt=await drawItemScout(r.sql,player,build,{...request(currency,10),banner_id:chosen.id,revision:chosen.revision},()=>9999,event);
 assert.equal(receipt.result.character_id,chosen.pool[0].id);
 assert.equal(receipt.items_after,0);
});

test('VIP is the only ticket tier that awards characters, with one exact reward for each archived poster',()=>{
 assert.deepEqual([...new Set(itemScoutRules.map(rule=>rule.currency).filter(currency=>currency>=60000))],[
  60053,60183,61303,60063,60203,61403,62703,60103,60603,61803,63103]);
 assert.equal(new Set(itemScoutRules.map(rule=>rule.id)).size,itemScoutRules.length);
 assert.equal(new Set(itemScoutRules.map(rule=>rule.banner)).size,itemScoutRules.length);
 for(const rule of itemScoutRules){
  assert.equal(rule.pool.reduce((total,row)=>total+row.weight,0),10000);
  assert.equal(new Set(rule.pool.map(row=>row.id)).size,rule.pool.length);
  if(rule.currency>=60000){
   assert.deepEqual(rule.pool.map(row=>row.id),rule.featuredCharacterIDs);
   assert.equal(rule.pool.length,1);
   assert.equal(rule.approximateOdds,false);
  }
 }
 assert.ok(ruleFor(60053).pool.every(row=>row.rarity===4));
 assert.ok(ruleFor(30006).pool.every(row=>row.rarity>=4));
 assert.deepEqual(ruleFor(30006).featuredCharacterIDs,[65001,35001,105003,85001]);
 assert.deepEqual(ruleFor(30006).pool.filter(row=>row.rarity===4).map(row=>row.id),[124009,24030,84028,24027,24019,84026]);
});

test('restored Character Crystal windows retain their pictured pools and selections',async()=>{
 const r=repository(),build=61104;
 const expected=[
  [30094,417901,11,1,'141141_crystal_top.png'],
  [30122,423501,10,1,'141541_crystal_top.png'],
  [30122,423601,10,1,'141541_crystal_top.png'],
  [30124,423801,1,10,'151561_selection_scout_top.png'],
  [30124,423901,1,10,'151561_selection_scout_top.png'],
 ];
 for(const [currency,event,poolCount,bannerCount,artwork] of expected){
  const pack=ruleFor(currency).eventPacks[event],companion='event-'+event;
  for(const rule of itemScoutRules.filter(rule=>rule.currency===currency))r.banners.add(rule.banner);
  r.packs.add(pack);
  r.packEvents.set(pack,{original_content_id:event,dependencies:[companion]});
  r.events.set(companion,{id:event,open:true,starts_at:'2027-01-03',ends_at:'2027-01-05'});
  const {banners}=await readItemScouts(r.sql,player,build,event);
  assert.equal(banners.length,bannerCount);
  for(const row of banners){
   assert.equal(row.artwork,artwork);
   assert.equal(row.pool.length,poolCount);
   assert.deepEqual(row.featured_character_ids,row.pool.map(unit=>unit.id));
   assert.ok(row.pool.every(unit=>unit.rarity===6));
   assert.equal(row.cost,10);
   assert.equal(row.approximate_odds,bannerCount===1);
  }
  assert.equal((await readItemScouts(r.sql,player,61103,event)).banners.length,0);
 }
 const event=423901,selected=itemScoutRules.find(rule=>rule.currency===30124&&rule.featuredCharacterIDs[0]===146029);
 const input={...request(30124,10),banner_id:selected.id};
 r.fund(player,30124,10);r.fund(other,30124,10);
 const receipt=await drawItemScout(r.sql,player,build,input,()=>9999,event);
 assert.equal(receipt.result.character_id,146029);
 assert.equal(receipt.items_after,0);
 assert.equal(r.read(other,30124),10);
 await assert.rejects(()=>drawItemScout(r.sql,player,build,{...input,banner_id:ruleFor(30124).id},()=>0,event),/request key already used/);
 assert.equal(r.count(),1);
});

test('MORE DEBAN 2020 keeps its two independent pictured pools and original event scope',async()=>{
 const r=repository(),currency=30090,event=905601,build=61106;
 const variants=itemScoutRules.filter(rule=>rule.currency===currency);
 const pack=variants[0].eventPacks[event],companion='event-905601-20270825';
 r.packs.add(pack);r.packEvents.set(pack,{original_content_id:event,dependencies:[companion]});
 r.events.set(companion,{id:event,open:true,starts_at:'2027-01-03',ends_at:'2027-01-05'});
 for(const rule of variants)r.banners.add(rule.banner);
 const {banners}=await readItemScouts(r.sql,player,build,event);
 assert.deepEqual(banners.map(row=>row.artwork),['141111_crystal_top.png','141121_crystal_top.png']);
 assert.ok(banners.every(row=>row.pool.length===8&&row.featured_character_ids.length===8&&row.approximate_odds));
 for(const banner of banners)assert.deepEqual(banner.pool.map(row=>row.id),banner.featured_character_ids);
 const selected={...request(currency,10),banner_id:variants[1].id};
 r.fund(player,currency,10);
 await assert.rejects(()=>drawItemScout(r.sql,player,build,selected,()=>0,903001),/rotated/);
 const receipt=await drawItemScout(r.sql,player,build,selected,()=>9999,event);
 assert.equal(receipt.result.character_id,84030);
 assert.equal(receipt.items_after,0);
 assert.deepEqual((await readItemScouts(r.sql,player,61105,event)).banners,[]);
});

test('MORE DEBAN 2021 includes every pictured Lisbeth and Silica above the original four-star floor',async()=>{
 const r=repository(),currency=30120,event=906301,build=61106;
 const variants=itemScoutRules.filter(rule=>rule.currency===currency);
 const pack=variants[0].eventPacks[event],companion='event-906301-20261209';
 r.packs.add(pack);r.packEvents.set(pack,{original_content_id:event,dependencies:[companion]});
 r.events.set(companion,{id:event,open:true,starts_at:'2027-01-03',ends_at:'2027-01-05'});
 for(const rule of variants)r.banners.add(rule.banner);
 const {banners}=await readItemScouts(r.sql,player,build,event);
 assert.deepEqual(banners.map(row=>row.artwork),['141501_crystal_top.png','141511_crystal_top.png']);
 assert.deepEqual(banners.map(row=>row.featured_character_ids),[
  [106002,226006,106007,106003,106009,106010,105011,66004],
  [126001,26021,86011,86005,146009,86016,86006,226007],
 ]);
 for(const banner of banners){
  assert.deepEqual(banner.pool.slice(0,8).map(row=>row.id),banner.featured_character_ids);
  assert.ok(banner.pool.every(row=>row.rarity>=4));
  assert.equal(banner.cost,10);
 }
 assert.deepEqual((await readItemScouts(r.sql,player,61105,event)).banners,[]);
});

for(const [event,currency] of [[905601,30090],[906301,30120]])test(`MORE DEBAN ${event} preview limits quotes to its owner and saves purchase identity across rotations`,async()=>{
 const r=repository(),build=61106;
 const variants=itemScoutRules.filter(rule=>rule.currency===currency);
 for(const rule of variants)r.banners.add(rule.banner);
 const preview=r.previews.get(event);
 preview.owners.add(player);
 r.fund(player,currency,10);r.fund(other,currency,10);
 const catalog=await readItemScouts(r.sql,player,build,event);
 const available=catalog.banners.find(banner=>banner.id===variants[0].id);
 assert.equal(catalog.banners.length,2);
 assert.equal(available.revision,61106);
 assert.equal(available.expires_at,preview.ends_at);
 assert.deepEqual((await readItemScouts(r.sql,other,build,event)).banners,[]);
 assert.deepEqual((await readItemScouts(r.sql,player,61105,event)).banners,[]);
 const input={...request(currency,10),revision:available.revision};
 await assert.rejects(()=>drawItemScout(r.sql,other,build,input,()=>0,event),/Scout has rotated/);
 const receipt=await drawItemScout(r.sql,player,build,input,()=>0,event);
 assert.equal(r.read(player,currency),0);
 assert.equal(r.read(other,currency),10);
 preview.open=false;
 const scheduled=variants[0].eventPacks[event],companion='event-'+event;
 r.packs.add(scheduled);r.packEvents.set(scheduled,{original_content_id:event,dependencies:[companion]});
 r.events.set(companion,{id:event,open:true,starts_at:'2027-01-03',ends_at:'2027-01-05'});
 r.fund(player,currency,10);
 assert.deepEqual(await drawItemScout(r.sql,player,build,input,()=>0,event),receipt);
 await assert.rejects(()=>drawItemScout(r.sql,player,build,{...input,request_key:input.request_key.replace('fd7847a9','aafc3271')},()=>0,event),/Scout has rotated/);
 assert.equal(r.read(player,currency),10);
 assert.equal((await readItemScouts(r.sql,other,build,event)).banners.length,2);
});

test('anniversary and global tickets redeem only inside their original event series',async()=>{
 const r=repository(),legacyBuild=61095,build=61104;
 const campaigns=[...anniversaryTicketCampaigns,...globalTicketCampaigns];
 for(const campaign of campaigns){
  for(const rule of itemScoutRules.filter(rule=>rule.currency===campaign.currency))r.banners.add(rule.banner);
  for(const event of campaign.events){
   const eventPack='ranking-'+event,pack=ruleFor(campaign.currency).eventPacks[event];
   r.packs.add(pack);
   r.packEvents.set(pack,{original_content_id:event,dependencies:[eventPack]});
   r.events.set(eventPack,{id:event,open:true,starts_at:'2027-01-03',ends_at:'2027-01-05'});
   const catalog=await readItemScouts(r.sql,player,build,event);
   assert.deepEqual(catalog.banners.map(row=>row.featured_character_ids[0]),campaign.posters.map(poster=>poster[1]));
   assert.ok(catalog.banners.every(row=>row.item_id===campaign.currency&&row.cost===1&&!row.approximate_odds));
   assert.equal((await readItemScouts(r.sql,player,61102,event)).banners.length,1);
  }
 }
 assert.deepEqual((await readItemScouts(r.sql,player,legacyBuild)).banners,[]);
 assert.deepEqual((await readItemScouts(r.sql,player,build,405002)).banners,[]);
 r.fund(player,62703,2);
 const input=request(62703,2);
 await assert.rejects(()=>drawItemScout(r.sql,player,build,input,()=>0,415201),/rotated/);
 const receipt=await drawItemScout(r.sql,player,build,input,()=>0,420701);
 assert.equal(receipt.item_id,62703);assert.equal(receipt.event_id,420701);assert.equal(receipt.items_after,1);
 await assert.rejects(()=>drawItemScout(r.sql,player,build,input,()=>0,420801),/request key already used/);
 assert.equal(r.read(player,62703),1);
 r.fund(player,63103,2);
 const globalVIP={...request(63103,2),request_key:'item_scout_global'};
 await assert.rejects(()=>drawItemScout(r.sql,player,build,globalVIP,()=>0,420701),/rotated/);
 assert.equal((await drawItemScout(r.sql,player,build,globalVIP,()=>0,422201)).items_after,1);
 assert.equal(r.read(player,62703),1);
});

test('alternate VIP banners require compatible clients and award the individually selected character',async()=>{
 const r=repository(),currency=62703,event=420701,build=61104;
 const alternate=itemScoutRules.find(rule=>rule.artwork==='130164_event_top.png');
 const pack=alternate.eventPacks[event];
 r.packs.add(pack);r.banners.add(alternate.banner);
 r.packEvents.set(pack,{original_content_id:event,dependencies:['ranking']});
 r.events.set('ranking',{id:event,open:true,starts_at:'2027-01-03',ends_at:'2027-01-05'});
 const input={...request(currency,2),banner_id:alternate.id};
 r.fund(player,currency,2);
 await assert.rejects(()=>drawItemScout(r.sql,player,61103,input,()=>0,event),/rotated/);
 const receipt=await drawItemScout(r.sql,player,build,input,()=>9999,event);
 assert.equal(receipt.result.character_id,106012);
 const second=await drawItemScout(r.sql,player,build,
  {...input,request_key:'item_scout_alternate_duplicate',expected_items:1},()=>0,event);
 assert.deepEqual([second.result.replace_item_id,second.result.replace_item_amount],[2503,100]);
});

test('catalog exposes only the selected active campaign to compatible accounts',async()=>{
 const r=repository();
 for(const rule of itemScoutRules)r.banners.add(rule.banner);
 r.packs.add('countdown-ticket-scout-2');r.fund(player,60183,3);r.fund(other,60183,9);
 const quoted=await readItemScouts(r.sql,player,61095);
 assert.deepEqual(quoted.banners.map(entry=>entry.item_id),[60183]);
 assert.equal(quoted.banners[0].artwork,'130073_event_top.png');
 assert.equal(quoted.banners[0].item_balance,3);
 assert.equal((await readItemScouts(r.sql,other,61095)).banners[0].item_balance,9);
 assert.deepEqual((await readItemScouts(r.sql,player,61094)).banners,[]);
 r.gates.delete(player);
 assert.deepEqual((await readItemScouts(r.sql,player,61095)).banners,[]);
 assert.deepEqual((await readMedalScouts(r.sql,other,61095)).banners,[]);
});

test('character crystal draw spends only that player’s crystals, and retries after close replay the original receipt',async()=>{
 const r=repository(),input=request(30006,15);
 r.packs.add(ruleFor(30006).packID);r.banners.add(ruleFor(30006).banner);
 r.fund(player,30006,15);r.fund(other,30006,15);
 const [banner]=(await readItemScouts(r.sql,player,61095)).banners;
 assert.equal(banner.artwork,'140111_crystal_top.png');
 assert.deepEqual(banner.featured_character_ids,[65001,35001,105003,85001]);
 const receipt=await drawItemScout(r.sql,player,61095,input,()=>0);
 assert.equal(receipt.item_id,30006);assert.equal(receipt.items_after,5);assert.equal(receipt.diamonds,11);
 assert.equal(receipt.result.character_id,65001);assert.equal(receipt.result.rarity,5);assert.ok(receipt.result.is_new);
 assert.equal(r.read(player,30006),5);assert.equal(r.read(other,30006),15);
 r.packs.clear();r.gates.delete(player);
 assert.deepEqual(await drawItemScout(r.sql,player,61095,input,()=>assert.fail('replay rolled again')),receipt);
 await assert.rejects(()=>drawItemScout(r.sql,player,61095,{...input,expected_items:5}),/request key already used/);
 assert.equal(r.count(),1);
});

test('a duplicate Assault Team featured five-star grants the standard five-star replacement',async()=>{
 const r=repository(),input=request(30006,20);
 r.packs.add(ruleFor(30006).packID);r.banners.add(ruleFor(30006).banner);
 r.fund(player,30006,20);
 await drawItemScout(r.sql,player,61095,input,()=>0);
 const second=await drawItemScout(r.sql,player,61095,{...input,expected_items:10,request_key:'item_scout_unique'},()=>0);
 assert.equal(second.result.character_id,65001);
 assert.deepEqual([second.result.replace_item_id,second.result.replace_item_amount],[2003,100]);
 assert.equal(r.read(player,2003),100);
});

test('stale balance, missing gate, or unfulfilled roll leave inventory and receipts untouched',async()=>{
 const r=repository(),input=request(60053,1);
 r.banners.add(ruleFor(60053).banner);r.fund(player,60053,2);
 await assert.rejects(()=>drawItemScout(r.sql,player,61095,input),/rotated/);
 r.packs.add(ruleFor(60053).packID);
 await assert.rejects(()=>drawItemScout(r.sql,player,61095,input),/balance changed/);
 await assert.rejects(()=>drawItemScout(r.sql,player,61095,{...input,expected_items:2},()=>10000),/out of range/);
 assert.equal(r.read(player,60053),2);assert.equal(r.count(),0);
});

test('existing medal draw keeps its own receipt fields and ten-medal price',async()=>{
 const r=repository(),gold=rules.find(rule=>rule.tier==='gold');
 r.packs.add('sword-dance-medal-scout');r.banners.add(gold.banner);
 r.fund(player,gold.medal,12);
 const result=await drawMedalScout(r.sql,player,61095,{banner_id:gold.id,revision:2,expected_medals:12,request_key:'medal_test'},()=>0);
 assert.equal(result.scope,'registered-medal-scout');assert.equal(result.medal_id,gold.medal);
 assert.equal(result.medals_after,2);assert.equal(result.cost,10);assert.equal(result.items_after,undefined);
 assert.equal(result.diamonds,11);
});

test('new clients require one native event ID while previous builds keep their original URL',()=>{
 const context=value=>scoutRequestContext(new URLSearchParams(value));
 assert.deepEqual(context('build=61098'),{build:61098,buildText:'61098',eventID:null});
 assert.deepEqual(context('build=61099&event_id=402702'),{build:61099,buildText:'61099',eventID:402702});
 for(const input of ['build=61099','build=61099&event_id=0','build=61099&event_id=4294967296',
  'build=61099&event_id=402702&event_id=402702','build=61099&build=61099','build=61098&event_id=402702']){
  assert.equal(context(input),null,input);
 }
});

test('event item quotes require exactly one published linked event and use the overlapping window',async()=>{
 const r=repository(),event=502701,rule=ruleFor(60053);
 r.packs.add(rule.packID);r.banners.add(rule.banner);
 await assert.rejects(()=>readItemScouts(r.sql,player,61099),/Invalid Scout event/);
 assert.deepEqual((await readItemScouts(r.sql,player,61099,event)).banners,[]);
 r.packEvents.set(rule.packID,{original_content_id:event,dependencies:['designated','ambiguous']});
 const window={id:event,open:true,starts_at:'2027-01-02',ends_at:'2027-01-05'};
 r.events.set('unlinked',window);
 assert.deepEqual((await readItemScouts(r.sql,player,61099,event)).banners,[]);
 r.events.set('designated',window);
 const catalog=await readItemScouts(r.sql,player,61099,event);
 assert.equal(catalog.event_id,event);
 assert.deepEqual(catalog.banners.map(banner=>[banner.item_id,banner.starts_at,banner.expires_at]),
  [[60053,'2027-01-02','2027-01-05']]);
 r.events.set('ambiguous',window);
 assert.deepEqual((await readItemScouts(r.sql,player,61099,event)).banners,[]);
 assert.deepEqual((await readItemScouts(r.sql,player,61099,event+1)).banners,[]);
});

test('event medal receipts remain replayable only for their own event after it ends',async()=>{
 const r=repository(),event=402702,gold=rules.find(rule=>rule.tier==='gold');
 const input={banner_id:gold.id,revision:2,expected_medals:12,request_key:'medal_event'};
 r.packs.add(packID);r.banners.add(gold.banner);r.fund(player,gold.medal,12);
 r.packEvents.set(packID,{original_content_id:event,dependencies:['season']});
 const window={id:event,open:true,starts_at:'2027-01-01',ends_at:'2027-01-05'};
 r.events.set('season',window);
 assert.equal((await readMedalScouts(r.sql,player,61099,event)).banners.length,3);
 await assert.rejects(()=>drawMedalScout(r.sql,player,61099,input,()=>0,event+1),/Scout has rotated/);
 assert.equal(r.read(player,gold.medal),12);
 const receipt=await drawMedalScout(r.sql,player,61099,input,()=>0,event);
 assert.equal(receipt.event_id,event);
 assert.equal(receipt.medals_after,2);
 r.events.set('season',{...window,open:false});
 assert.deepEqual((await readMedalScouts(r.sql,player,61099,event)).banners,[]);
 assert.deepEqual(await drawMedalScout(r.sql,player,61099,input,()=>assert.fail('replay rolled again'),event),receipt);
 await assert.rejects(()=>drawMedalScout(r.sql,player,61099,input,()=>0,event+1),/request key already used/);
 await assert.rejects(()=>drawMedalScout(r.sql,player,61098,input,()=>0),/request key already used/);
 assert.equal(r.count(),1);
});

test('legacy journal recovery reads only the requesting account’s already committed unscoped medal receipt',async()=>{
 const r=repository(),event=402702,gold=rules.find(rule=>rule.tier==='gold');
 const key='medal_8a126eba-7929-4f8d-9ae3-144806fd4978';
 const eventKey='medal_3e2b0c2d-6fa7-4f96-94b2-8b44efa0f9a5';
 const input={banner_id:gold.id,revision:2,expected_medals:12,request_key:key};
 r.packs.add(packID);r.banners.add(gold.banner);r.fund(player,gold.medal,12);
 const old=await drawMedalScout(r.sql,player,61098,input,()=>0);
 assert.deepEqual(scoutRequestContext(new URLSearchParams(`build=61099&request_key=${key}`),true),
  {build:61099,buildText:'61099',eventID:null,requestKey:key});
 assert.equal(scoutRequestContext(new URLSearchParams(`build=61098&request_key=${key}`),true),null);
 assert.equal(scoutRequestContext(new URLSearchParams(`build=61099&request_key=${key}&event_id=${event}`),true),null);
 assert.equal(await readLegacyMedalReceipt(r.sql,other,key),null);
 assert.equal(await readLegacyMedalReceipt(r.sql,player,eventKey),null);
 r.fund(player,gold.medal,12);
 r.packEvents.set(packID,{original_content_id:event,dependencies:['season']});
 r.events.set('season',{id:event,open:true,starts_at:'2027-01-01',ends_at:'2027-01-05'});
 await drawMedalScout(r.sql,player,61099,{...input,request_key:eventKey},()=>0,event);
 r.packs.clear();
 assert.equal(await readLegacyMedalReceipt(r.sql,player,eventKey),null);
 assert.deepEqual(await readLegacyMedalReceipt(r.sql,player,key),old);
 assert.equal(r.read(player,gold.medal),2);
 assert.equal(r.count(),2);
});
