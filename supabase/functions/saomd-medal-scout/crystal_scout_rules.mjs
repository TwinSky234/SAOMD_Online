import {firstShopCrystalBuild} from './shop_crystal_schedule.mjs';

// These roster entries match the pictured original IPA character artwork.
// Each poster says it shows part of the historical roster. The unpictured
// entries and original random weights are not available in the archive.
const dreamingCity = [
 [66027,'Divine Flash Makoto'],
 [66025,'Integrity Knight Lightning Flash Asuna'],
 [26039,'Linking Feelings Sword God Yuuki'],
 [86014,'Prayers for Good Heath Alice'],
 [186012,'Rejoice the New Year Tiese'],
 [26037,'Mentee in Love Ronie'],
 [66022,'Feelings Under the Helmet Fanatio'],
 [16021,'Future-Slicing Knight Bercouli'],
 [36008,'Black Sword Integrity Knight Kirito'],
 [106007,'Rescuing A Friend Lisbeth'],
 [146009,'Divine Bow of Benevolence Silica'],
];

const julyAugust = [
 [86028,'THE EMPRESS Asuna'],
 [146029,'Carefree Bride Eydis'],
 [186026,'Determined Bride Alice'],
 [46020,'THE MAGICIAN Seven'],
 [186025,'Healing Caretaker Maid Asuna'],
 [46019,'Diligent Subculture Maid Rain'],
 [86027,'Cute Baby Sister Maid Silica'],
 [36016,'Diligent Gentleman Eugeo'],
 [216003,'Cheerful Young Man Kirito'],
 [106014,'Vivacious Girl Yuuki'],
];

// The April 2020 campaign offered separate Lisbeth and Silica pools.
// Reconstruct their rarity rates at 60% R4, 30% R5, 10% R6, distributed
// equally across the corresponding pictured characters.
const moreDeban2020 = [
 {name:'Lisbeth',artwork:'141111_crystal_top.png',pictured:[
  [106002,6],[226006,6],[106007,6],[106003,6],
  [104029,4],[105003,5],[105011,5],[24040,4],
 ]},
 {name:'Silica',artwork:'141121_crystal_top.png',pictured:[
  [126001,6],[26021,6],[86011,6],[86005,6],
  [84034,4],[85001,5],[25020,5],[84030,4],
 ]},
];

// The 2021 posters require the character-specific 4-star floor and show
// eight featured units each. Earlier confirmed variants fill the lower tiers.
const moreDeban2021 = [
 {name:'Lisbeth',artwork:'141501_crystal_top.png',pictured:[
  [106002,6],[226006,6],[106007,6],[106003,6],[106009,6],[106010,6],[105011,5],[66004,6],
 ],extra:[[104029,4],[24040,4],[105003,5]]},
 {name:'Silica',artwork:'141511_crystal_top.png',pictured:[
  [126001,6],[26021,6],[86011,6],[86005,6],[146009,6],[86016,6],[86006,6],[226007,6],
 ],extra:[[84034,4],[84030,4],[85001,5],[25020,5]]},
];

function moreDebanRules(minBuild,year,currency,event,lanes) {
 return lanes.map(({name,artwork,pictured,extra=[]},index)=>{
  const members=[...pictured,...extra];
  const tiers=new Map([4,5,6].map(rarity=>[rarity,members.filter(member=>member[1]===rarity)]));
  const weights={4:6000,5:3000,6:1000};
  const pool=members.map(([id,rarity])=>{
   const tier=tiers.get(rarity);
   const position=tier.findIndex(member=>member[0]===id);
   return {id,rarity,weight:Math.floor(weights[rarity]/tier.length)+(position<weights[rarity]%tier.length?1:0)};
  });
  return {
   currency,currencyName:`MORE DEBAN Record Crystal ${year}`,cost:10,minBuild,artwork,
   eventPacks:{[event]:`more-deban-${year}-character-crystal-scout-${event}`},
   id:index===0?1700000000+currency:1800000000+currency*100+index+1,
   banner:index===0?'reconstructed-item-scout-'+currency:'archived-item-scout-'+currency+'-silica',
   name:`MORE DEBAN ${year} Record Crystal Scout · ${name}`,
   featuredCharacterIDs:pictured.map(([id])=>id),approximateOdds:true,pool,
  };
 });
}

export const recordCrystalCampaigns = [
 {currency:30094,name:'Event ★6 Character Record Crystal',prefix:'event-character-record-crystal-scout',
  events:[417901],artwork:'141141_crystal_top.png',pictured:dreamingCity},
 {currency:30122,name:'July 2021 ★6 Character Record Crystal',prefix:'july-2021-character-crystal-scout',
  events:[423501,423601],artwork:'141541_crystal_top.png',pictured:julyAugust},
 {currency:30124,name:'August 2021 Selectable ★6 Character Record Crystal',prefix:'august-2021-character-crystal-scout',
  events:[423801,423901],artwork:'151561_selection_scout_top.png',pictured:julyAugust,selectable:true},
];

// The original store packs each granted ten crystals for these Scouts.
// The archive preserves guarantee, featured artwork, and the 2018 cap.
// Remaining unpictured units and original weights are unavailable.
export const shopCrystalCampaigns = [
 {anchor:9500201,currency:30012,name:'Christmas Record Crystal',packID:'shop-crystal-scout-30012',
  path:'crystal/140101_crystal_top.png',sha256:'d673961d9181aeac38e6e5164a2ea4a541e7e9bedb69a21c44714fac449e9786',bytes:266229,
  // The poster guarantees at least four stars and advertises a five-star rate-up.
  // The reconstructed distribution gives the five pictured R5 units 40%.
  tiers:[{rarity:4,weight:6000,ids:[184003,24044,14008,144013,104020,104016]},
   {rarity:5,weight:4000,ids:[25002,35006,125002,65005,25006]}]},
 {anchor:9500301,currency:30013,name:'2018 Record Crystal',packID:'shop-crystal-scout-30013',
  path:'crystal/140121_crystal_top.png',sha256:'74d1f2c70c872455c21e805c609b0acf88fd7462ee68d2a7928cb87c928bc130',bytes:246845,
  limit:1,tiers:[{rarity:5,weight:10000,ids:[25007,65011,85004,125002,15006,15004,85003,15001,25004,185001,25012]}]},
 {anchor:9503101,currency:30098,name:"Beginners' Support! ★6 Character R. Crystal",packID:'shop-crystal-scout-30098',
  path:'crystal/141171_crystal_top.png',sha256:'532174c3b50fc7ed5a33a5b9c80c7398e6075aed82cab1efd73e1dc7ff36c840',bytes:283287,
  tiers:[{rarity:6,weight:10000,ids:[66022,16018,16015,16016,66024,166007,26035,26032,36006,26036,26037]}]},
];

function shopCrystalRules() {
 return shopCrystalCampaigns.map(({anchor,currency,name,packID,path,limit,tiers})=>{
  const pool=tiers.flatMap(({rarity,weight,ids})=>ids.map((id,index)=>({
   id,rarity,weight:Math.floor(weight/ids.length)+(index<weight%ids.length?1:0)
  })));
  return {
   id:1700000000+currency,banner:'archived-shop-crystal-'+currency,currency,currencyName:name,
   name:name+' Scout',artwork:path.split('/').at(-1),cost:10,minBuild:firstShopCrystalBuild,
   eventPacks:{[anchor]:packID},limit,featuredCharacterIDs:pool.map(row=>row.id),approximateOdds:true,pool,
  };
 });
}

export function recordCrystalRules(minBuild) {
 const campaigns=recordCrystalCampaigns.flatMap(({currency,name,prefix,events,artwork,pictured,selectable})=>{
  const common={currency,currencyName:name,cost:10,minBuild,artwork,
   eventPacks:Object.fromEntries(events.map(event=>[event,prefix+'-'+event]))};
  if(selectable)return pictured.map(([id,label],index)=>({
   ...common,drawMode:'selectable',id:index===0?1700000000+currency:1800000000+currency*100+index+1,
   banner:index===0?'reconstructed-item-scout-'+currency:'archived-item-scout-'+currency+'-character-'+id,
   name:name+' · '+label,featuredCharacterIDs:[id],approximateOdds:false,
   pool:[{id,rarity:6,weight:10000}],
  }));
  const baseWeight=Math.floor(10000/pictured.length);
  const remainder=10000%pictured.length;
  return [{
   ...common,id:1700000000+currency,banner:'reconstructed-item-scout-'+currency,
   name:name+' Scout',featuredCharacterIDs:pictured.map(([id])=>id),approximateOdds:true,
   pool:pictured.map(([id],index)=>({id,rarity:6,weight:baseWeight+(index<remainder?1:0)})),
  }];
 });
 const moreDebanBuild=Math.max(minBuild,61106);
 return [...campaigns,...shopCrystalRules(),...moreDebanRules(moreDebanBuild,2020,30090,905601,moreDeban2020),
  ...moreDebanRules(moreDebanBuild,2021,30120,906301,moreDeban2021)];
}
