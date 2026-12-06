/** Pure request planner for EXPLICIT user Party/Favourite actions.
 * Does not send HTTP or retain credentials. Only authenticated server-owned
 * master IDs may be selected. Caller must perform authenticated same-player
 * locked write, then re-fetch verified /v1/owned-profile before showing a
 * committed change. Never forces starter Kirito back into Party or Favourite.
 */
'use strict';
const reject=x=>{throw Error('R5 formation action STOP: '+x);};
const isInt=(n,min,max)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
function ownerState(snapshot,expectedRevision){
 if(!snapshot||snapshot.scope!=='r5-validated-in-process-owned-snapshot'||
    snapshot.originalV05aVerifierPassed!==true||snapshot.build!==555||
    !Array.isArray(snapshot.entries)||snapshot.count!==snapshot.entries.length||
    !isInt(snapshot.formationRevision,1,Number.MAX_SAFE_INTEGER-1)||
    !isInt(expectedRevision,1,Number.MAX_SAFE_INTEGER-1)||
    snapshot.formationRevision!==expectedRevision)
   reject('missing authenticated current formation revision');
 const owned=new Set(snapshot.entries.map(e=>e.masterId));
 if(owned.size!==snapshot.count||[...owned].some(id=>!isInt(id,1,0xffffffff)))
   reject('ambiguous owned master character catalogue');
 return owned;
}
export function planR5PartyChange(snapshot,expectedRevision,slots){
 const owned=ownerState(snapshot,expectedRevision);
 if(!Array.isArray(slots)||slots.length<1||slots.length>3)
   reject('Party must contain 1 to 3 slots');
 const position=new Set(),members=new Set(),body=[];
 for(const row of slots){
   if(!row||Object.keys(row).sort().join(',')!=='character_id,slot'||
      !isInt(row.slot,1,3)||!isInt(row.character_id,1,0xffffffff)||
      !owned.has(row.character_id)||position.has(row.slot)||members.has(row.character_id))
     reject('invalid, duplicate or unowned Party selection');
   position.add(row.slot);members.add(row.character_id);
   body.push(Object.freeze({slot:row.slot,character_id:row.character_id}));
 }
 if(!position.has(1))reject('Party needs an assigned first slot');
 return Object.freeze({intent:'explicit-user-party-change',method:'PUT',path:'/v1/party',
  expected_revision:expectedRevision,
  body:Object.freeze({expected_revision:expectedRevision,
    slots:Object.freeze(body.sort((a,b)=>a.slot-b.slot))}),
  dispatchImplemented:false,requiresSamePlayerTransaction:true,
  requiresFreshOwnedProfileAfterSuccess:true,backendWritten:false});
}
export function planR5FavoriteChange(snapshot,expectedRevision,masterOrNull){
 const owned=ownerState(snapshot,expectedRevision);
 if(masterOrNull!==null&&(!isInt(masterOrNull,1,0xffffffff)||!owned.has(masterOrNull)))
   reject('Favourite must be null or actually owned');
 return Object.freeze({intent:'explicit-user-favourite-change',method:'PUT',path:'/v1/favorite',
   expected_revision:expectedRevision,
   body:Object.freeze({expected_revision:expectedRevision,character_id:masterOrNull}),
   dispatchImplemented:false,requiresSamePlayerTransaction:true,
   requiresFreshOwnedProfileAfterSuccess:true,backendWritten:false});
}
