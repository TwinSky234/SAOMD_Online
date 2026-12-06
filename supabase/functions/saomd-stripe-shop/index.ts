import Stripe from 'stripe';
import postgres from 'postgres';
import {checkoutParameters,checkoutURL,validSessionID,parseSelection} from './contract.mjs';
import {creditConfirmedOrder,exhaustedBundle,isBundleExhausted} from './repository.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60});
const json=(value:unknown,status=200)=>new Response(JSON.stringify(value),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
async function body(req:Request,limit:number){
 const reader=req.body?.getReader();if(!reader)throw Error('Body required');const chunks=[];let size=0;
 while(true){const next=await reader.read();if(next.done)break;size+=next.value.length;if(size>limit){await reader.cancel();throw Error('Body too large');}chunks.push(next.value);}
 const bytes=new Uint8Array(size);let at=0;for(const chunk of chunks){bytes.set(chunk,at);at+=chunk.length;}return new TextDecoder('utf-8',{fatal:true}).decode(bytes);
}
function stripeClient(){
 const key=(Deno.env.get('STRIPE_SECRET_KEY')??'').trim();if(!/^(?:rk|sk)_live_[A-Za-z0-9_]+$/.test(key))throw Error('Live Stripe is not configured');
 return new Stripe(key,{httpClient:Stripe.createFetchHttpClient(),timeout:15000,maxNetworkRetries:1});
}
async function owner(req:Request){
 const auth=req.headers.get('Authorization')??'';if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(auth))return null;
 const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(auth.slice(7))))).map(v=>v.toString(16).padStart(2,'0')).join('');
 const rows=await sql`select id from saomd.players where token_sha256=${hash} and player_code is not null`;return rows.length===1?rows[0].id:null;
}
async function fetchOrder(stripe:Stripe,id:string){
 if(!validSessionID(id))throw Error('Invalid session');return await stripe.checkout.sessions.retrieve(id,{expand:['line_items']});
}
Deno.serve(async(req:Request)=>{
 const url=new URL(req.url),route=url.pathname.split('/saomd-stripe-shop').pop();
 if(req.method==='GET'&&route==='/health'&&!url.search){
  // Configuration presence only, never a secret echo or claim of a completed
  // live Checkout test. Do not issue Stripe API requests from a public probe.
  const key=(Deno.env.get('STRIPE_SECRET_KEY')??'').trim();
  const configured={stripe_live_key_configured:/^(?:rk|sk)_live_[A-Za-z0-9_]+$/.test(key),
   webhook_secret_configured:/^whsec_[A-Za-z0-9]+$/.test((Deno.env.get('STRIPE_WEBHOOK_SECRET')??'').trim())};
  return json({scope:'saomd-stripe-zero-checkout-health',version:1,...configured,stripe_key_present:!!key,
   stripe_test_key_configured:/^(?:rk|sk)_test_[A-Za-z0-9_]+$/.test(key)},Object.values(configured).every(Boolean)?200:503);
 }
 if(req.method==='GET'&&(route==='/complete'||route==='/cancel'))return new Response(
  '<!doctype html><html><head><meta name="viewport" content="width=device-width"><title>SAOMD Shop</title></head><body><h1>'+
  (route==='/complete'?'Order received':'Checkout cancelled')+'</h1><p>'+(route==='/complete'?'Return to the game to check your free order.':'No charge was made. You can return to the game.')+'</p></body></html>',
  {headers:{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store','Content-Security-Policy':"default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'",'X-Content-Type-Options':'nosniff'}});
 if(req.method!=='POST'||!['/start','/status','/webhook'].includes(route??''))return json({error:'Not found'},404);
 try{
  const stripe=stripeClient();
  if(route==='/webhook'){
   const secret=(Deno.env.get('STRIPE_WEBHOOK_SECRET')??'').trim();if(!secret.startsWith('whsec_'))return json({error:'Webhook is not configured'},503);
   let event;try{event=await stripe.webhooks.constructEventAsync(await body(req,262144),req.headers.get('stripe-signature')??'',secret,300,Stripe.createSubtleCryptoProvider());}catch{return json({error:'Invalid webhook'},400);}
   if(event.type!=='checkout.session.completed'&&event.type!=='checkout.session.async_payment_succeeded')return json({received:true});
   if(event.livemode!==true)return json({error:'Live order required'},400);
   const session=await fetchOrder(stripe,(event.data.object as {id:string}).id);
   // Ignore unrelated legitimate checkout sessions on a shared Stripe account.
   if(session.metadata?.saomd_flow!=='free-diamonds-v1')return json({received:true});
   await creditConfirmedOrder(sql,session);return json({received:true});
  }
  if(url.search)return json({error:'Unexpected query'},422);
  const player=await owner(req);if(!player)return json({error:'Registered account required'},401);
  let value;try{value=JSON.parse(await body(req,1024));}catch{return json({error:'Invalid request'},422);}
  if(route==='/start'){
   let product,selected;try{product=parseSelection(value);selected=checkoutParameters(player,value,new URL(Deno.env.get('SUPABASE_URL')!).origin+'/functions/v1/saomd-stripe-shop');}catch{return json({error:'Invalid selection or return origin'},422);}
   if(await isBundleExhausted(sql,player,product.pack,product.requestKey))
    return json({scope:'registered-live-zero-checkout-status',...exhaustedBundle(player,product.pack)});
   const session=await stripe.checkout.sessions.create(selected.params as Stripe.Checkout.SessionCreateParams,{idempotencyKey:selected.idempotencyKey});
   if(session.livemode!==true||!validSessionID(session.id)||session.amount_total!==0||session.metadata?.player_id!==player)throw Error('Unexpected order');
   return json({scope:'registered-live-zero-checkout',player_id:player,product_id:value.product_id,session_id:session.id,checkout_url:checkoutURL(session.url),amount:0,currency:'sgd'});
  }
  if(!value||Object.keys(value).join(',')!=='session_id'||!validSessionID(value.session_id))return json({error:'Invalid session request'},422);
  const session=await fetchOrder(stripe,value.session_id);
  if(session.metadata?.saomd_flow!=='free-diamonds-v1'||session.metadata?.player_id!==player||session.client_reference_id!==player)return json({error:'Order not found'},404);
  if(session.status!=='complete')return json({scope:'registered-live-zero-checkout-status',player_id:player,status:session.status,credited:false});
  const receipt=await creditConfirmedOrder(sql,session,player);
  return json({scope:receipt.credited===false?'registered-live-zero-checkout-status':'registered-live-zero-diamond-claim',...receipt});
 }catch{return json({error:'Checkout unavailable; keep the same request identity and retry'},503);}
});
