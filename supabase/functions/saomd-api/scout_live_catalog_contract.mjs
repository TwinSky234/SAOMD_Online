import {stepPlan} from "./step_up.mjs";
import {scoutDisplayWindow} from "../_shared/scout_display_window.mjs";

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

function normalScheduledOptions(source){
 if(source==null)return null;
 if(!['historical_verified','personal_standard_fallback'].includes(source.provenance)||
    source.active!==true||source.step_rules!=null||
    !source.draw_options||typeof source.draw_options!=='object')
  fail('unsupported scheduled banner');
 const rules=source.draw_options;
 if(!int(rules.revision,1,0x7fffffff)||!Array.isArray(rules.options))
  fail('invalid scheduled normal rules');
 const byCount=new Map();
 for(const option of rules.options){
  if(!option||![1,11].includes(option.count)||
     !int(option.cost,1,0x7fffffff)||byCount.has(option.count))
   fail('invalid scheduled normal option');
  byCount.set(option.count,option.cost);
 }
 if(byCount.size!==2||!byCount.has(1)||!byCount.has(11))
  fail('scheduled banner needs exact 1x/11x options');
 if(!exactText(source.historical_art_file,128)||
    !/^[A-Za-z0-9_.-]+\.png$/.test(source.historical_art_file))
  fail('scheduled banner artwork unavailable');
 return {revision:rules.revision,single:byCount.get(1),eleven:byCount.get(11)};
}
export function defaultScoutCatalogFromRows(banner,pool,scheduled=null){
 if(!banner||banner.id!==DEFAULT_ID||banner.active!==true||
    banner.provenance!=='personal'||banner.step_rules!=null||
    banner.draw_options!=null||!exactText(banner.name,96)||
    !int(banner.cost,1,195225786))fail('unavailable/unsupported default banner');
 const scheduledOptions=normalScheduledOptions(scheduled);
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
 const selected=scheduled??banner;
 const featured=scheduled?.draw_options?.featured_character_ids;
 if(featured!==undefined&&(!Array.isArray(featured)||featured.length>24||
    new Set(featured).size!==featured.length||featured.some(id=>!seen.has(id))))
  fail('featured character is outside the configured pool');
 const singleCost=scheduledOptions?scheduledOptions.single:banner.cost;
 const elevenCost=scheduledOptions?scheduledOptions.eleven:banner.cost*11;
 const scheduledSourceBannerId=scheduled?scheduled.id:null;
 const scheduledSourceTargetId=scheduled?
  (int(scheduled.historical_source_id,1,0x7fffffff)?
   scheduled.historical_source_id:null):null;
 const canonical={
  schema:2,build:555,bannerId:DEFAULT_ID,clientId:DEFAULT_CLIENT_ID,
  selectedSourceBannerId:scheduledSourceBannerId,
  selectedSourceTargetId:scheduledSourceTargetId,
  selectedRulesRevision:scheduledOptions?scheduledOptions.revision:null,
  name:selected.name,costPerPull:singleCost,elevenCost,
  artKey:scheduled?scheduled.historical_art_file:'dream_stage_default.jpg',
  drawsEnabled:banner.registered_live_draw_enabled===true,
  totalWeight,pool:rows
 };
 return {
  canonical,
  display:{
   clientId:DEFAULT_CLIENT_ID,backendBannerId:DEFAULT_ID,
   scheduledSourceBannerId,scheduledSourceTargetId,
   displayOrder:0,isDefault:true,mode:'normal',
   drawsEnabled:canonical.drawsEnabled,
   name:selected.name,
   description:scheduled?'Scheduled Supabase character Scout':
    'Permanent personal character Scout',
   art:scheduled?
    {kind:'scheduled-original',key:scheduled.historical_art_file}:
    {kind:'bundled-default',key:'dream_stage_default.jpg'},
   prices:[{count:1,cost:singleCost},{count:11,cost:elevenCost}],
   poolCount:rows.length,totalWeight,
   ...scoutDisplayWindow(scheduled?.starts_at,scheduled?.ends_at),
   ...(featured!==undefined?{featuredCharacterIds:[...featured]}:{})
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
  scheduledSourceBannerId:bundle.canonical.selectedSourceBannerId,
  scheduledSourceTargetId:bundle.canonical.selectedSourceTargetId,
  banners:[bundle.display],pool:bundle.canonical.pool
 });
}
export const SCHEDULED_CLIENT_BASE=700000;
export function scheduledScoutClientId(sourceTargetId){
 if(!int(sourceTargetId,1,0x7fffffff))fail('scheduled source target id missing');
 const value=SCHEDULED_CLIENT_BASE+sourceTargetId;
 if(!int(value,1,0xffffffff)||value===DEFAULT_CLIENT_ID)
  fail('scheduled client id overflow/collision');
 return value;
}
export function scheduledScoutCatalogFromRows(banner,pool,scheduled){
 if(!scheduled)fail('scheduled source required');
 const bundle=defaultScoutCatalogFromRows(banner,pool,scheduled);
 const clientId=scheduledScoutClientId(scheduled.historical_source_id);
 return {canonical:{...bundle.canonical,clientId},
  display:{...bundle.display,clientId,isDefault:false}};
}
// Separate from ordinary rotations. The ID changes with each confirmed
// step, so an old native price button cannot select the next quote by accident.
export const STEP_UP_PILOT_ID='personal-stepup-archive-21181-v3';
export const STEP_UP_CLIENT_BASE=1_600_000_000;
export function registeredStepUpCatalogFromRows(fallback, banner, pool, completed){
 if(banner?.id!==STEP_UP_PILOT_ID||banner.active!==true||banner.provenance!=='personal'||
    banner.registered_live_draw_enabled!==true||fallback.registered_live_draw_enabled!==true||
    !exactText(banner.name,96)||!int(completed,0,99999))
  fail('step-up pilot unavailable');
 const plan=stepPlan(banner.step_rules,completed,pool);
 if(!plan||plan.count!==11||plan.side_options.length||!int(plan.cost,1,0x7fffffff))
  fail('unsupported step-up layout');
 const base=defaultScoutCatalogFromRows(fallback,plan.pool,null);
 const clientId=STEP_UP_CLIENT_BASE+plan.sequence;
 const prices=[{count:plan.count,cost:plan.cost}];
 const stepUp={step:plan.step,sequence:plan.sequence,revision:plan.revision,
  guaranteedCount:plan.guaranteed_count,guaranteedIds:plan.guaranteed.map(row=>row.character_id).sort((a,b)=>a-b)};
 return {
  canonical:{...base.canonical,clientId,name:banner.name,selectedSourceBannerId:banner.id,
   selectedSourceTargetId:21181,selectedRulesRevision:plan.revision,costPerPull:null,
   elevenCost:plan.cost,artKey:'21181_scout_top_s.png',stepUp},
  display:{...base.display,clientId,isDefault:false,mode:'step_up',name:banner.name,
   scheduledSourceBannerId:banner.id,scheduledSourceTargetId:21181,stepUp,prices,
   ...scoutDisplayWindow(banner.starts_at,banner.ends_at),
   description:'Archive test. Reopen Scout after each draw to load the next step.',
   art:{kind:'scheduled-original',key:'21181_scout_top_s.png'}},
  plan
 };
}
export function composeLiveScoutMenu(records,menuDigest){
 if(!Array.isArray(records)||records.length<1||records.length>128||
    typeof menuDigest!=='string'||!/^[0-9a-f]{64}$/.test(menuDigest))
  fail('live Scout menu unavailable');
 const ids=new Set(),digests=new Set();
 const banners=records.map((record,index)=>{
  const bundle=record?.bundle,digest=record?.digest;
  if(!bundle?.canonical||!bundle.display||
     typeof digest!=='string'||!/^[0-9a-f]{64}$/.test(digest)||
     ids.has(bundle.display.clientId)||digests.has(digest)||
     bundle.display.backendBannerId!==DEFAULT_ID||
     bundle.display.drawsEnabled!==records[0]?.bundle?.display?.drawsEnabled)
   fail('live Scout menu entry invalid');
  ids.add(bundle.display.clientId);digests.add(digest);
  return {...bundle.display,displayOrder:index,isDefault:index===0,
   catalogDigest:digest,pool:bundle.canonical.pool.map(row=>({...row}))};
 });
 if(banners[0].clientId!==DEFAULT_CLIENT_ID||
    banners[0].backendBannerId!==DEFAULT_ID)
  fail('permanent default must remain first');
 return Object.freeze({
  version:1,build:555,scope:'registered-live-scout-catalog',
  refresh:'on-every-scout-open',cachePolicy:'no-store',
  defaultBannerId:DEFAULT_ID,defaultClientId:DEFAULT_CLIENT_ID,
  catalogDigest:menuDigest,drawsEnabled:records[0].bundle.canonical.drawsEnabled,
  scheduledSourceBannerId:null,
  scheduledSourceBannerIds:banners.slice(1).map(b=>b.scheduledSourceBannerId),
  scheduledSourceTargetIds:banners.slice(1).map(b=>b.scheduledSourceTargetId),
  banners,pool:records[0].bundle.canonical.pool
 });
}
