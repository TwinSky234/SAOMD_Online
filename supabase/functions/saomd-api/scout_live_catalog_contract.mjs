/* Stable build-555 in-game Scout catalogue v1.
 *
 * The FIRST and ONLY enabled first-milestone banner is personal-client555.
 * It is sorted first and fetched from Supabase at every Scout-menu open,
 * never compiled into a new APK for routine name/price/pool updates.
 * This module is pure; the server SHA-256 hashes canonical below to bind a
 * user's displayed quote to the exact banner/pool in POST /v1/gacha/draw.
 */
export const DEFAULT_ID='personal-client555';
export const DEFAULT_CLIENT_ID=555001;
const fail=(why)=>{throw new Error('Invalid default Scout catalogue: '+why);};
const int=(v,lo,hi)=>Number.isSafeInteger(v)&&v>=lo&&v<=hi;
const exactText=(s,max)=>typeof s==='string'&&s.length>0&&s.length<=max&&
 !/[\u0000-\u001f\u007f]/.test(s);
export function defaultScoutCatalogFromRows(banner,pool){
 if(!banner||banner.id!==DEFAULT_ID||banner.active!==true||
    banner.provenance!=='personal'||banner.step_rules!=null||
    banner.draw_options!=null||!exactText(banner.name,96)||
    !int(banner.cost,1,195225786))fail('unavailable/unsupported default banner');
 if(!Array.isArray(pool)||pool.length<1||pool.length>4096)
  fail('missing or oversized original character pool');
 const seen=new Set();
 const rows=pool.map(r=>{
  if(!r||!int(r.character_id,1,0xffffffff)||
     !int(r.weight,1,0x7fffffff)||!int(r.rarity,1,6)||
     seen.has(r.character_id))fail('duplicate or malformed original master');
  seen.add(r.character_id);
  return {characterId:r.character_id,weight:r.weight,rarity:r.rarity};
 }).sort((a,b)=>a.characterId-b.characterId);
 const totalWeight=rows.reduce((n,r)=>n+r.weight,0);
 if(!Number.isSafeInteger(totalWeight)||totalWeight<1||
    totalWeight>0x7fffffff)fail('weight overflow');
 // Stable byte-for-byte JSON.stringify input for SHA-256, independent of DB
 // row order or player identity. Changing any name/cost/master/weight/rarity
 // changes the digest. No appearance of user credentials in catalogue.
 const canonical={
  schema:1,build:555,bannerId:DEFAULT_ID,clientId:DEFAULT_CLIENT_ID,
  name:banner.name,costPerPull:banner.cost,elevenCost:banner.cost*11,
  drawsEnabled:banner.registered_live_draw_enabled===true,
  totalWeight,pool:rows
 };
 return {
  canonical,
  display:{
   clientId:DEFAULT_CLIENT_ID,backendBannerId:DEFAULT_ID,
   displayOrder:0,isDefault:true,mode:'normal',
   drawsEnabled:canonical.drawsEnabled,
   name:banner.name,description:'Permanent personal character Scout',
   art:{kind:'bundled-default',key:'dream_stage_default.jpg'},
   prices:[{count:1,cost:banner.cost},{count:11,cost:banner.cost*11}],
   poolCount:rows.length,totalWeight
  }
 };
}
export function composeLiveScoutCatalog(bundle,digest){
 if(!bundle?.canonical||!bundle.display||
    typeof digest!=='string'||!/^[0-9a-f]{64}$/.test(digest))
  fail('digest unavailable');
 return Object.freeze({
  version:1,build:555,scope:'registered-live-scout-catalog',
  refresh:'on-every-scout-open',cachePolicy:'no-store',
  defaultBannerId:DEFAULT_ID,defaultClientId:DEFAULT_CLIENT_ID,
  catalogDigest:digest,drawsEnabled:bundle.canonical.drawsEnabled,
  // Future fully quoted normal banners can be added under a new independently
  // reviewed server display catalogue; no historical unverified pool is shown.
  banners:[bundle.display],
  pool:bundle.canonical.pool
 });
}
