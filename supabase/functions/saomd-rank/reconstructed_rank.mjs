// User-authorized PRIVATE reconstruction. Not an original SAOMD rank table.
// Keep this version fixed for an enrolled account; revisions require migration.
export const RANK_POLICY='private-rank-estimate-v1';
export const MAX_RANK=255;
export const RANK_ANCHORS=Object.freeze([[1,90],[10,900],[50,6000],[100,18000],[200,55000],[254,85000]].map(Object.freeze));
const requireValue=(ok,message)=>{if(!ok)throw Error(message);};
const integer=(x,min,max=Number.MAX_SAFE_INTEGER)=>Number.isSafeInteger(x)&&x>=min&&x<=max;
export function rankCost(rank){
 requireValue(integer(rank,1,MAX_RANK),'Invalid rank');
 if(rank===MAX_RANK)return null;
 for(let i=1;i<RANK_ANCHORS.length;++i){
  const [a,x]=RANK_ANCHORS[i-1],[b,y]=RANK_ANCHORS[i];
  if(rank<=b)return Math.ceil((x+(y-x)*(rank-a)/(b-a))/10)*10;
 }
 throw Error('Rank curve incomplete');
}
export function beginRankState(existingRank,existingRankExp){
 requireValue(integer(existingRank,1,MAX_RANK)&&integer(existingRankExp,0),'Invalid existing rank state');
 // Existing native rank_point semantics have not been recovered. Preserve the
 // old value verbatim; do not reinterpret it as EXP into this estimated curve.
 return Object.freeze({policy:RANK_POLICY,rank:existingRank,exp_into_rank:0,total_new_exp:0,legacy_rank_exp:existingRankExp});
}
export function validateRankState(s){
 requireValue(s&&Object.keys(s).sort().join(',')==='exp_into_rank,legacy_rank_exp,policy,rank,total_new_exp'&&s.policy===RANK_POLICY&&
  integer(s.rank,1,MAX_RANK)&&integer(s.exp_into_rank,0)&&integer(s.total_new_exp,0)&&integer(s.legacy_rank_exp,0)&&
  (s.rank===MAX_RANK?s.exp_into_rank===0:s.exp_into_rank<rankCost(s.rank)),'Invalid reconstructed rank state');
 return s;
}
export function advanceRank(state,earned){
 validateRankState(state);requireValue(integer(earned,0,1000000000),'Invalid rank award');
 requireValue(Number.isSafeInteger(state.total_new_exp+earned)&&Number.isSafeInteger(state.exp_into_rank+earned),'Rank EXP overflow');
 let rank=state.rank,exp=state.exp_into_rank+earned;
 while(rank<MAX_RANK&&exp>=rankCost(rank)){exp-=rankCost(rank);++rank;}
 return Object.freeze({...state,rank,exp_into_rank:rank===MAX_RANK?0:exp,total_new_exp:state.total_new_exp+earned});
}
