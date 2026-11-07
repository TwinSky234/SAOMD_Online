// Prices are fixed at zero by the private server. Standard quantities come
// from the original English Diamond A–G cards. Promo amounts come from the
// matching original artwork and reward_content group in diamond_package.bin.
const standard=[5,25,50,125,250,360,700].map(diamonds=>Object.freeze({
 id:`md-${diamonds}`,name:`Memory Diamonds x${diamonds}`,diamonds,cost:0,currency:'sgd'
}));
const bundles=[
 {id:'bundle-9502901',name:'Rainbow Essence Pack',diamonds:75,bonus:[[12050,3]]},
 {id:'bundle-9500901',name:'New Year Great Pack Special',diamonds:175,bonus:[[20002,10],[21001,10]]},
 {id:'bundle-9502601',name:'Almighty S. H. Crystal 50 Pack',diamonds:450,bonus:[[2500,50]]}
].map(pack=>Object.freeze({...pack,cost:0,currency:'sgd',bonus:Object.freeze(pack.bonus.map(row=>Object.freeze(row)))}));
export const PACKS=Object.freeze([...standard,...bundles]);
const requireValue=(ok,message)=>{if(!ok)throw Error(message);};
export const validUUID=v=>typeof v==='string'&&/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/.test(v);
export const validSessionID=v=>typeof v==='string'&&/^cs_live_[A-Za-z0-9]{10,200}$/.test(v);
export function parseSelection(v){
 requireValue(v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).sort().join(',')==='product_id,request_key','Invalid selection');
 const pack=PACKS.find(p=>p.id===v.product_id);
 requireValue(pack&&validUUID(v.request_key),'Unknown product or request');return {pack,requestKey:v.request_key};
}
export function checkoutParameters(player,selection,returnBase){
 requireValue(validUUID(player),'Invalid owner');const {pack,requestKey}=parseSelection(selection);
 const base=new URL(returnBase);
 requireValue(base.protocol==='https:'&&!base.username&&!base.password&&!base.search&&!base.hash&&
  /^[a-z0-9]+\.supabase\.co$/.test(base.hostname)&&base.pathname==='/functions/v1/saomd-stripe-shop','Invalid return origin');
 return {idempotencyKey:`saomd-zero:${player}:${requestKey}`,params:{
  mode:'payment',client_reference_id:player,integration_identifier:'saomd_ios_zero_hkqptvaz',origin_context:'mobile_app',
  line_items:[{quantity:1,price_data:{currency:pack.currency,unit_amount:0,product_data:{name:pack.name}}}],
  metadata:{saomd_flow:'free-diamonds-v1',player_id:player,product_id:pack.id,request_key:requestKey},
  success_url:returnBase+'/complete?session_id={CHECKOUT_SESSION_ID}',cancel_url:returnBase+'/cancel'
 }};
}
// Input MUST be obtained from Stripe's server API, never an app return URL or
// unverified webhook body. Expanded line items independently bind the amount.
export function confirmedFreeOrder(session,expectedOwner=null){
 requireValue(session?.object==='checkout.session'&&validSessionID(session.id)&&session.livemode===true&&
  session.mode==='payment'&&session.status==='complete'&&['no_payment_required','paid'].includes(session.payment_status)&&
  session.amount_total===0&&session.currency==='sgd'&&session.payment_intent===null,'Order is not a completed live free order');
 const m=session.metadata;
 requireValue(m?.saomd_flow==='free-diamonds-v1'&&validUUID(m.player_id)&&session.client_reference_id===m.player_id&&
  (!expectedOwner||m.player_id===expectedOwner),'Order ownership mismatch');
 const selected=parseSelection({product_id:m.product_id,request_key:m.request_key});
 const lines=session.line_items;
 requireValue(lines?.object==='list'&&lines.has_more===false&&Array.isArray(lines.data)&&lines.data.length===1,'Incomplete order items');
 const line=lines.data[0];
 requireValue(line.quantity===1&&line.amount_subtotal===0&&line.amount_total===0&&line.currency==='sgd'&&
  line.price?.unit_amount===0&&line.price.currency==='sgd'&&line.price.type==='one_time','Non-free or changed order item');
 return {player:m.player_id,pack:selected.pack,requestKey:selected.requestKey,sessionID:session.id};
}
export function checkoutURL(value){
 const url=new URL(value);requireValue(url.protocol==='https:'&&url.hostname==='checkout.stripe.com'&&!url.username&&!url.password&&
  (!url.port||url.port==='443')&&url.pathname.startsWith('/c/pay/'),'Unexpected checkout URL');return url.href;
}
