// A single MVCC snapshot of earned item balances. No grants or formation writes.
export async function readDeliveryInventory(sql, user) {
 const rows=await sql`select jsonb_build_object(
  'player_id',p.id,'native_user_id',m.native_user_id::text,
  'item_source_sha256',(select source_sha256 from saomd.asset_sources where name='item'),
  'items',(select coalesce(jsonb_agg(jsonb_build_object('item_id',i.item_id,'amount',i.amount) order by i.item_id),'[]'::jsonb)
    from (select item_id,amount from saomd.item_inventory where player_id=${user} order by item_id limit 4097) i)
 ) as snapshot from saomd.players p join saomd.multiplayer_identities m on m.player_id=p.id where p.id=${user} and p.player_code is not null`;
 return deliveryInventory(rows[0]?.snapshot);
}
export function deliveryInventory(snapshot){
 const integer=(n,min,max)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
 if(!snapshot||typeof snapshot.player_id!=='string'||!/^[a-f0-9-]{36}$/.test(snapshot.player_id)||
  typeof snapshot.native_user_id!=='string'||!/^[1-9][0-9]{8,9}$/.test(snapshot.native_user_id)||
  !integer(Number(snapshot.native_user_id),100000000,2147483647)||
  !/^[a-f0-9]{64}$/.test(snapshot.item_source_sha256??'')||
  !Array.isArray(snapshot.items)||snapshot.items.length>4096)throw Error('Inventory snapshot unavailable');
 let previous=0;
 for(const row of snapshot.items){
  if(!row||Object.keys(row).sort().join(',')!=='amount,item_id'||!integer(row.item_id,previous+1,2147483647)||!integer(row.amount,0,2147483647))throw Error('Invalid item snapshot');
  previous=row.item_id;
 }
 return {version:1,build:555,scope:'registered-earned-item-inventory',complete:true,
  player_id:snapshot.player_id,native_user_id:snapshot.native_user_id,item_source_sha256:snapshot.item_source_sha256,
  items:snapshot.items.map(row=>({...row})),formation_changes:false,rewards_granted:false};
}
