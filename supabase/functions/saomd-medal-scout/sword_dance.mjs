// IDs and featured units from archived posters 110085–110087. Lower-rarity
// pools, Bronze/Silver weights, and the equal Gold split are reconstructed.
const reward = (id, rarity, bronze, silver, gold = 0) => ({id,rarity,bronze,silver,gold});
const units = [
 reward(34004,4,50,200,5000), reward(64005,4,50,200,5000),
 reward(14006,4,150,200), reward(94003,4,150,200),
 reward(13002,3,625,625), reward(13003,3,625,625),
 reward(63001,3,625,625), reward(63002,3,625,625),
 reward(12001,2,1775,1675), reward(12002,2,1775,1675),
 reward(62001,2,1775,1675), reward(82001,2,1775,1675),
];
export const cost = 10;
export const rules = [
 {tier:'bronze',id:110085,medal:60021},
 {tier:'silver',id:110086,medal:60022},
 {tier:'gold',id:110087,medal:60023},
].map(row => ({
 ...row, banner:`sword-dance-medal-${row.tier}`, artwork:`${row.id}_medal_top.png`,
 pool:units.filter(u=>u[row.tier]>0).map(u=>({id:u.id,rarity:u.rarity,weight:u[row.tier]}))
}));
export const packID = 'sword-dance-medal-scout';
export const ruleset = 'sword-dance-reconstruction-v1';
export function pickMedalUnit(pool, ticket){
 if(!Number.isInteger(ticket)||ticket<0||ticket>=10000)throw Error('Medal draw ticket out of range');
 for(const row of pool){
  if(ticket<row.weight)return row;
  ticket-=row.weight;
 }
 throw Error('Incomplete Medal Scout pool');
}
export function randomTicket(){
 const value=new Uint32Array(1);
 do{crypto.getRandomValues(value);}while(value[0]>=4294960000);
 return value[0]%10000;
}
export function duplicate(row){
 return row.rarity===4?{id:2005,amount:50}:{id:2003,amount:row.rarity===3?2:1};
}
