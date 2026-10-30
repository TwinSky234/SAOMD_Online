import Stripe from 'stripe';
const stripe=new Stripe('sk_test_fixture_not_a_real_key',{httpClient:Stripe.createFetchHttpClient()});
const secret='whsec_synthetic_fixture_not_a_real_secret';
const payload=JSON.stringify({id:'evt_synthetic',object:'event',type:'checkout.session.completed',livemode:true,data:{object:{id:'cs_live_syntheticfixture'}}});
const verify=(text:string,header:string,key=secret)=>stripe.webhooks.constructEventAsync(text,header,key,300,Stripe.createSubtleCryptoProvider());
function requireValue(ok:boolean){if(!ok)throw Error('Webhook fixture failed');}
Deno.test('Stripe SDK verifies the exact original payload bytes',async()=>{
 const header=await stripe.webhooks.generateTestHeaderStringAsync({payload,secret,timestamp:Math.floor(Date.now()/1000)});
 const event=await verify(payload,header);requireValue(event.id==='evt_synthetic'&&event.livemode===true);
 for(const [body,signature,key] of [[payload+' ',header,secret],[payload,header,secret+'wrong'],[payload,'',secret]]){
  let rejected=false;try{await verify(body,signature,key);}catch{rejected=true;}requireValue(rejected);
 }
});
Deno.test('Stripe SDK rejects stale webhook signatures',async()=>{
 const header=await stripe.webhooks.generateTestHeaderStringAsync({payload,secret,timestamp:Math.floor(Date.now()/1000)-600});
 let rejected=false;try{await verify(payload,header);}catch{rejected=true;}requireValue(rejected);
});
