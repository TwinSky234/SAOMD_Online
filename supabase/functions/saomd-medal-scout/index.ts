import postgres from 'postgres';
import {drawItemScout,drawMedalScout,MedalScoutError,readCharacterRecordCrystals,readItemScouts,readLegacyMedalReceipt,readMedalScouts,scope} from './repository.mjs';
import {itemScoutScope} from './item_scout_rules.mjs';
import {drawMaterialTicketScout,firstMaterialTicketBuild,materialTicketScope,parseMaterialTicketRequest,readMaterialTicketScouts} from './material_ticket.mjs';
import {firstEventScoutBuild,medalRequestKey,recordCrystalCatalogRequestContext,scoutRequestContext} from './scout_context.mjs';
import {entryDecision,readEntryPolicy} from '../_shared/entry_policy.mjs';

const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,
 types:{bigint:{to:20,from:[20],serialize:String,parse:(v:string)=>{
  const n=Number(v);if(!Number.isSafeInteger(n))throw Error('Integer exceeds JSON range');return n;
 }}}});
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{
 'Content-Type':'application/json','Cache-Control':'no-store'
}});
const whole=(v:unknown,min:number)=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=min&&v<=2147483647;
const artwork = {
 '110085_medal_top.png': ['b6e41873768efc6e6dfa124e8b9ec31e22789279499f36993694dc63e92b2adf',259269],
 '110086_medal_top.png': ['cec9fe1e98989f1679a3799fa881ae8313d9c7351753261cca4baf87bc8c7389',255738],
 '110087_medal_top.png': ['2420c1834dba9bcf0a88d644cd60beb4a5b755286cc3ff24ea543ed52905c229',225882],
} as const;
async function readArtwork(url:URL) {
 const name=url.searchParams.get('name');
 if(url.searchParams.size!==1||!name||!Object.hasOwn(artwork,name))return reply({error:'Unknown artwork'},404);
 const [digest,size]=artwork[name as keyof typeof artwork];
 const storage=Deno.env.get('SUPABASE_URL'), key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
 if(!storage||!key)throw Error('Artwork storage unavailable');
 const asset=await fetch(`${storage}/storage/v1/object/authenticated/saomd-scout-archive/lottery/${digest}/medal/${name}`,{
  headers:{Authorization:`Bearer ${key}`,apikey:key},redirect:'error',signal:AbortSignal.timeout(10000),
 });
 if(!asset.ok||Number(asset.headers.get('Content-Length'))!==size){await asset.body?.cancel();throw Error('Missing pinned artwork');}
 const bytes=await asset.arrayBuffer();
 const checksum=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes))).map(n=>n.toString(16).padStart(2,'0')).join('');
 if(bytes.byteLength!==size||checksum!==digest)throw Error('Artwork integrity mismatch');
 return new Response(bytes,{headers:{'Content-Type':'image/png','Content-Length':String(size),'Cache-Control':'public, max-age=86400','X-Content-Type-Options':'nosniff'}});
}
async function requestBody(req:Request,itemScout:boolean,materialScout=false){
 const reader=req.body?.getReader();
 if(!reader)throw new MedalScoutError('Missing draw request');
 const bytes=new Uint8Array(512);let offset=0;
 while(true){
  const result=await reader.read();if(result.done)break;
  if(offset+result.value.length>bytes.length){await reader.cancel();throw new MedalScoutError('Draw request too large');}
  bytes.set(result.value,offset);offset+=result.value.length;
 }
 let body;
 try{body=JSON.parse(new TextDecoder().decode(bytes.subarray(0,offset)));}
 catch{throw new MedalScoutError('Invalid draw request');}
 if(materialScout)return parseMaterialTicketRequest(body);
 const balance=itemScout?'expected_items':'expected_medals';
 const keyPattern=itemScout?/^item_scout_[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/:medalRequestKey;
 if(!body||Object.keys(body).sort().join(',')!==`banner_id,${balance},request_key,revision`||
  !whole(body.banner_id,1)||!whole(body[balance],0)||!whole(body.revision,1)||
  typeof body.request_key!=='string'||!keyPattern.test(body.request_key))
  throw new MedalScoutError('Invalid draw request');
 return body;
}
Deno.serve(async req=>{
 try{
  const url=new URL(req.url),path=url.pathname.split('/saomd-medal-scout').pop();
  if(path==='/art'&&req.method==='GET')return await readArtwork(url);
  const catalog=(path==='/catalog'||path==='/item-catalog'||path==='/material-catalog')&&req.method==='GET';
  const draw=(path==='/draw'||path==='/item-draw'||path==='/material-draw')&&req.method==='POST';
  const legacyReceipt=path==='/legacy-draw'&&req.method==='GET';
  const recordCrystalCatalog=path==='/record-crystal-catalog'&&req.method==='GET';
  if(!catalog&&!draw&&!legacyReceipt&&!recordCrystalCatalog)return reply({error:'Unknown route'},404);
  const itemScout=path==='/item-catalog'||path==='/item-draw';
  const materialScout=path==='/material-catalog'||path==='/material-draw';
  const token=req.headers.get('Authorization')??'';
  if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(token))return reply({error:'Registered account required'},401);
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(token.slice(7)))))
   .map(n=>n.toString(16).padStart(2,'0')).join('');
  const [player]=await sql`select id from saomd.players where token_sha256=${hash} and player_code is not null`;
  if(!player)return reply({error:'Registered account required'},401);
  const context=recordCrystalCatalog?recordCrystalCatalogRequestContext(url.searchParams):scoutRequestContext(url.searchParams,legacyReceipt);
  if(!context)return reply({error:'Invalid build or event'},422);
  const {build,buildText,eventID}=context;
  const clientBuild=req.headers.get('X-SAOMD-Client-Build');
  if((itemScout||materialScout||eventID!==null||legacyReceipt||recordCrystalCatalog||Number(clientBuild)>=firstEventScoutBuild)&&clientBuild!==buildText)
   return reply({error:'Build does not match client'},422);
  if(materialScout&&(build<firstMaterialTicketBuild||eventID===null))return reply({error:'Material Ticket Scout requires an updated client'},422);
  if(itemScout||materialScout||eventID!==null||legacyReceipt||recordCrystalCatalog){
   const entry=entryDecision(req.headers,await readEntryPolicy(sql,Deno.env.get('SAOMD_ENTRY_POLICY')));
   if(entry.status!==200)return reply(entry,entry.status);
  }
  if(recordCrystalCatalog)return reply(await readCharacterRecordCrystals(sql,player.id,build));
  if('requestKey' in context){
   const receipt=await readLegacyMedalReceipt(sql,player.id,context.requestKey);
   return receipt?reply(receipt):reply({error:'No legacy Medal Scout receipt'},404);
  }
  if(materialScout&&eventID!==null){
   if(catalog)return reply(await readMaterialTicketScouts(sql,player.id,build,eventID));
   const request=await requestBody(req,false,true);
   try{return reply(await drawMaterialTicketScout(sql,player.id,build,eventID,request));}
   catch(e){
    if(e instanceof MedalScoutError)return reply({scope:materialTicketScope,player_id:player.id,event_id:eventID,
     declined:true,request_key:request.request_key,error:e.message});
    throw e;
   }
  }
  if(catalog)return reply(await (itemScout?readItemScouts:readMedalScouts)(sql,player.id,build,eventID));
  const request=await requestBody(req,itemScout);
  try{return reply(await (itemScout?drawItemScout:drawMedalScout)(sql,player.id,build,request,undefined,eventID));}
  catch(e){
   if(e instanceof MedalScoutError)return reply({scope:itemScout?itemScoutScope:scope,player_id:player.id,
    ...(eventID===null?{}:{event_id:eventID}),
    declined:true,request_key:request.request_key,error:e.message});
   throw e;
  }
 }catch(e){
  if(e instanceof MedalScoutError)return reply({error:e.message},409);
  console.warn('Medal Scout operation failed');
  return reply({error:'Medal Scout unavailable'},503);
 }
});
