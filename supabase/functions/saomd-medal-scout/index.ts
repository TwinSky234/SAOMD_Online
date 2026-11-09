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
