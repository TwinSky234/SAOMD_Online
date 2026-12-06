import {recordCrystalRules} from './crystal_scout_rules.mjs';

export const itemScoutScope = 'registered-item-scout';
export const firstVIPVariantBuild = 61104;

// The archive posters independently guarantee the named unit. Multiple
// posters for a currency are distinct player-selected draws, not a random
// pool. Normal and Plus tickets award materials/equipment and use no rule here.
const countdown = [
 {currency:60053,name:'Countdown Ticket VIP',packID:'countdown-ticket-scout-1',posters:[
  [130033,24046,4,'True Heart Yui'],
 ]},
 {currency:60183,name:'#2 Countdown Ticket VIP',packID:'countdown-ticket-scout-2',posters:[
  [130073,104032,4,'The Oracle Prophet Yui'],
 ]},
 {currency:61303,name:'#3 Countdown Ticket VIP',packID:'countdown-ticket-scout-3',posters:[
  [130123,185017,5,'Seaside Daughter Yui'],
 ]},
];

export const anniversaryTicketCampaigns = [
 {currency:60063,name:'Anniversary Ticket VIP',family:'anniversary-1',events:[405801,405901],posters:[
  [130043,194001,4,'Holy Sword Heathcliff'],
 ]},
 {currency:60203,name:'2nd Anniversary Ticket VIP',family:'anniversary-2',events:[410701,410801],posters:[
  [130093,25038,5,'Another Justice Makoto'],
  [130094,165012,5,'Navigation Pixie Thokk'],
 ]},
 {currency:61403,name:'3rd Anniversary Ticket VIP',family:'anniversary-3',events:[415201,415301],posters:[
  [130133,165019,5,'Creator of the New World Thokk'],
  [130134,25055,5,'Time Traveler Makoto'],
 ]},
 {currency:62703,name:'4th Anniversary Ticket VIP',family:'anniversary-4',events:[420701,420801],posters:[
  [130163,86020,6,'Friendly Beast Tamer Silica'],
  [130164,106012,6,'Friendly Master Blacksmith Lisbeth'],
 ]},
];

export const globalTicketCampaigns = [
 {currency:60103,name:'Global Ticket VIP',family:'global-1',events:[407201,407701],posters:[
  [130053,14020,4,'Haiku Composer Kirito'],
  [130054,64035,4,'Stars and Stripes Asuna'],
  [130055,24048,4,'Splash in Dirndl Leafa'],
  [130056,84037,4,'Girl in Chinese Dress Silica'],
  [130057,144014,4,'Korean Dress in Breeze Sinon'],
 ]},
 {currency:60603,name:'2nd Global Ticket VIP',family:'global-2',events:[411901,412001],posters:[
  [130103,25045,5,'Walking Tactics Manual Sortiliena'],
 ]},
 {currency:61803,name:'3rd Global Ticket VIP',family:'global-3',events:[416401,416501],posters:[
  [130143,25056,5,"New Year's Dance Sortiliena"],
 ]},
 {currency:63103,name:'4th Global Ticket VIP',family:'global-4',events:[422201,422301],posters:[
  [130173,46018,6,'A New Year Just Begun Yui'],
 ]},
];

function vipTicketRules({currency,name,packID,family,events,posters}) {
 const eventPacks=events&&Object.fromEntries(events.map(eventID=>[eventID,`${family}-ticket-scout-event-${eventID}`]));
 return posters.map(([poster,id,rarity,character],index)=>({
  id:index===0?1700000000+currency:1800000000+currency*100+index+1,
  banner:index===0?`reconstructed-item-scout-${currency}`:`archived-item-scout-${currency}-${poster}`,
  currency,
  currencyName:name,
  name:`${name} Scout · ${character}`,
  cost:1,
  packID,
  eventPacks,
  minBuild:index===0?0:firstVIPVariantBuild,
  featuredCharacterIDs:[id],
  artwork:`${poster}_event_top.png`,
  approximateOdds:false,
  pool:[{id,rarity,weight:10000}],
 }));
}

const assaultTeamFeatured = [65001,35001,105003,85001];
const assaultTeamFourStars = [124009,24030,84028,24027,24019,84026];
// The original 140111 poster advertises a doubled 5-star rate and guarantees
// 4-star or better. Its baseline rate and complete pool were not preserved.
const assaultTeamPool = [
 ...assaultTeamFeatured.map(id=>({id,rarity:5,weight:150})),
 ...assaultTeamFourStars.map((id,index)=>({id,rarity:4,weight:1566+(index<4?1:0)})),
];
export const assaultTeamRecordCrystal = Object.freeze({
 anchor:139,lastBonus:149,firstBuild:61113,packID:'assault-team-record-crystal-scout',
 previewPackID:'preview-61106-assault-team-character-crystal',name:'Assault Team Record Crystal Scout',
});

export const characterRecordCrystalRules = [
 ...recordCrystalRules(firstVIPVariantBuild),
 {
  id:1700030006,banner:'reconstructed-item-scout-30006',currency:30006,
  name:assaultTeamRecordCrystal.name,currencyName:'Assault Team Record Crystal',
  packID:assaultTeamRecordCrystal.packID,cost:10,pool:assaultTeamPool,
  featuredCharacterIDs:assaultTeamFeatured,artwork:'140111_crystal_top.png',approximateOdds:true,
 },
].map(rule=>({...rule,currencyKind:'character-record-crystal',drawMode:rule.drawMode??'weighted-random'}));

export const itemScoutRules = [
 ...[...countdown,...anniversaryTicketCampaigns,...globalTicketCampaigns].flatMap(vipTicketRules),
 ...characterRecordCrystalRules,
];
