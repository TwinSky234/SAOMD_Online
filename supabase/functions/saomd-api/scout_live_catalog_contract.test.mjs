import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {DEFAULT_ID,DEFAULT_CLIENT_ID,defaultScoutCatalogFromRows,
 composeLiveScoutCatalog} from './scout_live_catalog_contract.mjs';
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
test('catalogue fails closed for duplicate/invalid master, absent banner or price overflow',()=>{
 const failures=[
  ()=>defaultScoutCatalogFromRows(banner({active:false}),entries()),
  ()=>defaultScoutCatalogFromRows(banner({provenance:'historical_verified'}),entries()),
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
