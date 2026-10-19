// Historical standard amounts; the exact 2.4.0 server SKU catalog is unavailable.
export const CATALOG=Object.freeze([5,25,50,125,250,360,700].map(n=>Object.freeze({
 id:`md-${n}`,name:`Memory Diamonds x${n}`,diamonds:n,cost:0,price_label:'FREE'
})));
export function parseClaim(value){
 if(!value||typeof value!=='object'||Array.isArray(value)||Object.keys(value).length!==4||
    value.protocol!==1||value.client_build!==555||typeof value.product_id!=='string'||
    !CATALOG.some(p=>p.id===value.product_id)||typeof value.request_key!=='string'||
    !/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(value.request_key)||
    Object.keys(value).some(k=>!['protocol','client_build','product_id','request_key'].includes(k)))
  throw Error('Invalid free Shop claim');
 return {product:CATALOG.find(p=>p.id===value.product_id),requestKey:'free-shop:'+value.request_key.toLowerCase()};
}
export async function claimFreePack(sql,player,request){
 const {product,requestKey}=parseClaim(request);
 return sql.begin(async tx=>{
  // Same row lock as Scout: concurrent claims and draws cannot lose a balance update.
  const rows=await tx`select diamonds from saomd.players where id=${player} and player_code is not null for update`;
  if(rows.length!==1)throw Error('Registered account unavailable');
  const balance=Number(rows[0].diamonds),reason='free-shop:'+product.id;
  if(!Number.isSafeInteger(balance)||balance<0)throw Error('Invalid wallet');
  const prior=await tx`select id,delta,balance_after,reason from saomd.currency_ledger where player_id=${player} and request_key=${requestKey}`;
  if(prior.length){
   if(prior.length!==1||prior[0].reason!==reason||Number(prior[0].delta)!==product.diamonds)throw Error('Claim key conflict');
   return {player_id:player,product_id:product.id,credited:product.diamonds,diamonds:balance,
    request_key:request.request_key.toLowerCase(),receipt_id:prior[0].id,replayed:true};
  }
  const after=balance+product.diamonds;
  if(after>2147483647)throw Error('Wallet capacity reached');
  const receipt=crypto.randomUUID();
  await tx`update saomd.players set diamonds=${after} where id=${player}`;
  await tx`insert into saomd.currency_ledger(id,player_id,delta,balance_after,reason,request_key)
    values(${receipt},${player},${product.diamonds},${after},${reason},${requestKey})`;
  return {player_id:player,product_id:product.id,credited:product.diamonds,diamonds:after,
   request_key:request.request_key.toLowerCase(),receipt_id:receipt,replayed:false};
 });
}
