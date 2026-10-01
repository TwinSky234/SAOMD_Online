/* Stable build-555 in-game Scout catalogue v2.
 *
 * One original client slot (555001) is populated from Supabase on EVERY Scout
 * menu open. If a scheduled, fully configured normal banner is active, its
 * name/art/prices/pool are projected into that slot. Otherwise the permanent
 * personal-client555 Dream Stage fallback is used.
 *
 * The client still submits banner_id=personal-client555. The canonical digest
 * binds that fixed client slot to the resolved source banner, exact schedule
 * window, prices and pool, so a rotation change between preview and confirm
 * fails BEFORE wallet/inventory mutation.
 */
export const DEFAULT_ID='personal-client555';
export const DEFAULT_CLIENT_ID=555001;
const fail=(why)=>{throw new Error('Invalid default Scout catalogue: '+why);};
const int=(v,lo,hi)=>Number.isSafeInteger(v)&&v>=lo&&v<=hi;
const exactText=(s,max)=>typeof s==='string'&&s.length>0&&s.length<=max&&
 !/[\u0000-\u001f\u007f]/.test(s);
const artFile=s=>typeof s==='string'&&/^[A-Za-z0-9_.-]+\.png$/.test(s);

function resolvedPresentation(banner){
 const scheduled=banner.id!==DEFAULT_ID;
 if(!banner||banner.active!==true||!exactText(banner.name,96)||
    banner.step_rules!=null)fail('unavailable/unsupported banner');
 if(!scheduled){
  if(banner.id!==DEFAULT_ID||banner.provenance!=='personal'||
     banner.draw_options!=null||!int(banner.cost,1,195225786))
   fail('invalid permanent fallback banner');
  return {
   scheduled:false,revision:0,
   prices:[{count:1,cost:banner.cost},{count:11,cost:banner.cost*11}],
   art:{kind:'bundled-default',key:'dream_stage_default.jpg'},
   description:'Permanent personal character Scout'
  };
 }
 if(!['historical_verified','personal_standard_fallback'].includes(banner.provenance)||
    !banner.draw_options||typeof banner.draw_options!=='object'||
    !int(banner.draw_options.revision,1,2147483647)||
    !Array.isArray(banner.draw_options.options)||
    !artFile(banner.historical_art_file)||
    banner.starts_at==null||banner.ends_at==null)
  fail('invalid scheduled normal banner');
 const options=banner.draw_options.options.map(x=>({
  count:x?.count,cost:x?.cost
 }));
 if(options.length!==2||
    options[0].count!==1||options[1].count!==11||
    !int(options[0].cost,1,2147483647)||
    !int(options[1].cost,1,2147483647))
  fail('scheduled banner requires exact 1x and 11x quotes');
 return {
  scheduled:true,revision:banner.draw_options.revision,prices:options,
  art:{kind:'scheduled-original',key:banner.historical_art_file},
  description:'Scheduled character Scout'
 };
}

export function defaultScoutCatalogFromRows(banner,pool,controls={}){
 const view=resolvedPresentation(banner);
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
 const drawsEnabled=controls.drawsEnabled===undefined?
  banner.registered_live_draw_enabled===true:controls.drawsEnabled===true;
 const canonical={
  schema:2,build:555,bannerId:DEFAULT_ID,clientId:DEFAULT_CLIENT_ID,
  sourceBannerId:banner.id,sourceRevision:view.revision,
  startsAt:view.scheduled?String(banner.starts_at):null,
  endsAt:view.scheduled?String(banner.ends_at):null,
  name:banner.name,prices:view.prices,art:view.art,
  drawsEnabled,totalWeight,pool:rows
 };
 return {
  canonical,
  display:{
   clientId:DEFAULT_CLIENT_ID,backendBannerId:DEFAULT_ID,
   scheduledSourceBannerId:view.scheduled?banner.id:null,
   displayOrder:0,isDefault:true,mode:'normal',
   drawsEnabled,name:banner.name,description:view.description,
   art:view.art,prices:view.prices,poolCount:rows.length,totalWeight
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
  scheduledSourceBannerId:bundle.display.scheduledSourceBannerId,
  catalogDigest:digest,drawsEnabled:bundle.canonical.drawsEnabled,
  banners:[bundle.display],pool:bundle.canonical.pool
 });
}
