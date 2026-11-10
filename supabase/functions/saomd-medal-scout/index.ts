import postgres from 'postgres';
import {drawMedalScout,MedalScoutError,readMedalScouts} from './repository.mjs';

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
async function requestBody(req:Request){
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
 if(!body||Object.keys(body).sort().join(',')!=='banner_id,expected_medals,request_key,revision'||
  !whole(body.banner_id,1)||!whole(body.expected_medals,0)||!whole(body.revision,1)||
  typeof body.request_key!=='string'||!/^medal_[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(body.request_key))
  throw new MedalScoutError('Invalid draw request');
 return body;
}
Deno.serve(async req=>{
 try{
  const url=new URL(req.url),path=url.pathname.split('/saomd-medal-scout').pop();
  if(path==='/art'&&req.method==='GET')return await readArtwork(url);
  if(!((path==='/catalog'&&req.method==='GET')||(path==='/draw'&&req.method==='POST')))return reply({error:'Unknown route'},404);
  const token=req.headers.get('Authorization')??'';
  if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(token))return reply({error:'Registered account required'},401);
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(token.slice(7)))))
   .map(n=>n.toString(16).padStart(2,'0')).join('');
  const [player]=await sql`select id from saomd.players where token_sha256=${hash} and player_code is not null`;
  if(!player)return reply({error:'Registered account required'},401);
  const build=url.searchParams.get('build');
  if(!build||url.searchParams.size!==1||!/^\d{1,8}$/.test(build)||Number(build)<1)return reply({error:'Invalid build'},422);
  if(path==='/catalog')return reply(await readMedalScouts(sql,player.id,Number(build)));
  const request=await requestBody(req);
  try{return reply(await drawMedalScout(sql,player.id,Number(build),request));}
  catch(e){
   if(e instanceof MedalScoutError)return reply({scope:'registered-medal-scout',player_id:player.id,
    declined:true,request_key:request.request_key,error:e.message});
   throw e;
  }
 }catch(e){
  if(e instanceof MedalScoutError)return reply({error:e.message},409);
  console.warn('Medal Scout operation failed');
  return reply({error:'Medal Scout unavailable'},503);
 }
});
