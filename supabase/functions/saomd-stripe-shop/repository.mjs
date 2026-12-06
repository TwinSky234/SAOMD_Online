import {confirmedFreeOrder} from './contract.mjs';

export async function isBundleExhausted(sql,player,pack,requestKey){
 if(!pack.limit)return false;
 const [row]=await sql`select exists(select 1 from saomd.currency_ledger
  where player_id=${player} and reason=${'stripe-zero:'+pack.id}
   and request_key is distinct from ${'stripe-zero:'+requestKey}
  offset ${pack.limit-1}) as exhausted`;
 return row.exhausted;
}

export function exhaustedBundle(player,pack){
 return {player_id:player,product_id:pack.id,status:'exhausted',credited:false};
}

export async function creditConfirmedOrder(sql,session,expectedOwner=null){
 const order=confirmedFreeOrder(session,expectedOwner);
 return sql.begin(async tx=>{
  // Shared player lock serializes against Scout and existing free Shop claims.
  const rows=await tx`select diamonds from saomd.players where id=${order.player} and player_code is not null for update`;
  if(rows.length!==1)throw Error('Registered account unavailable');const balance=Number(rows[0].diamonds);
  if(!Number.isSafeInteger(balance)||balance<0||balance>2147483647)throw Error('Invalid wallet');
  // Request identity survives both webhook retries and Stripe's 24h session
  // creation idempotency retention. A replacement session cannot grant twice.
  const key='stripe-zero:'+order.requestKey,reason='stripe-zero:'+order.pack.id;
  const prior=await tx`select id,delta,reason from saomd.currency_ledger where player_id=${order.player} and request_key=${key}`;
  if(prior.length){
   if(prior.length!==1||prior[0].reason!==reason||Number(prior[0].delta)!==order.pack.diamonds)throw Error('Order identity conflict');
   return {player_id:order.player,product_id:order.pack.id,diamonds:balance,credited:order.pack.diamonds,receipt_id:prior[0].id,replayed:true};
  }
  if(await isBundleExhausted(tx,order.player,order.pack,order.requestKey))return exhaustedBundle(order.player,order.pack);
  const after=balance+order.pack.diamonds;if(after>2147483647)throw Error('Wallet capacity reached');
  const receipt=crypto.randomUUID();
  await tx`update saomd.players set diamonds=${after} where id=${order.player}`;
  await tx`insert into saomd.currency_ledger(id,player_id,delta,balance_after,reason,request_key)
   values(${receipt},${order.player},${order.pack.diamonds},${after},${reason},${key})`;
  // Reason 1 is the original English Scouted/Purchased label. Gift rows
  // commit alongside the wallet and share the same owner/request lock.
  for(const [item,amount] of order.pack.bonus??[])
   await tx`insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
    values(${order.player},${key+':'+item},1,1,${item},${amount})`;
  return {player_id:order.player,product_id:order.pack.id,diamonds:after,credited:order.pack.diamonds,receipt_id:receipt,replayed:false};
 });
}
