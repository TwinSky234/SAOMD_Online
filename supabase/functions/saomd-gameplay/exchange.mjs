import {integer,need,validateWitness} from './contract.mjs';
import {GAMEPLAY_POLICY} from '../_shared/gameplay_economy.mjs';

// The original exchange_necessary_item table records group 13002010
// as 100 Stardust (Medium). The original item-exchange screen used this
// price for ten ordinary elemental medallions.
const material = {id:13002,name:'Stardust (Medium)',amount:100};
const elements = ['Void','Fire','Water','Wind','Holy','Dark','Earth'];
export const exchangeOffers = elements.map((element,index) => ({
 id:12001+index,
 reward:{id:12001+index,name:element+' Medallion',amount:10},
 cost:material
}));

// The original single Essence group is 910617. Its archived monthly price
// matches original cost group 13002100 (1,000 Stardust Medium).
export const rainbowEssenceOffer = {
 id:12050,
 reward:{id:12050,name:'Rainbow Essence',amount:1},
 cost:{...material,amount:1000}
};

// The archived shop guide lists 250 Stardust (Medium). Original cost
// group 13002025 and one-item reward group 9706801 agree with that offer.
export const expBoostOffer = {
 id:4001,
 reward:{id:4001,name:'EXP Boost (2x)',amount:1},
 cost:{...material,amount:250}
};

export const colBoostOffer = {
 id:5001,
 reward:{id:5001,name:'Col & Item Boost x 2',amount:1},
 cost:{...material,amount:250}
};

const supportedOffers = [...exchangeOffers,rainbowEssenceOffer,expBoostOffer,colBoostOffer];

export function planExchange(request){
 const offer=supportedOffers.find(row=>row.id===request.selection.offer_id);
 need(offer,'Unknown exchange offer');
 const {before}=request,after=structuredClone(before);
 const items=new Map(after.items.map(row=>[row.master_item_id,row.amount]));
 const remaining=(items.get(offer.cost.id)??0)-offer.cost.amount;
 need(remaining>=0,'Not enough Stardust (Medium)');
 const quantity=(items.get(offer.reward.id)??0)+offer.reward.amount;
 need(integer(quantity,1),'Exchange item inventory is full');
 if(remaining)items.set(offer.cost.id,remaining);else items.delete(offer.cost.id);
 items.set(offer.reward.id,quantity);
 after.items=[...items].sort((a,b)=>a[0]-b[0]).map(([master_item_id,amount])=>({master_item_id,amount}));
 validateWitness(after);
 return {before,after,awards:{offer},policy:GAMEPLAY_POLICY};
}
