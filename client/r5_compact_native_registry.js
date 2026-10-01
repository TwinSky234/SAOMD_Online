/* Process-local canonical compact native identity registry.
 *
 * One authority for the three identity namespaces:
 *   masterId        = original catalogue identity
 *   backendOwnedId  = Supabase ownership-row identity
 *   localId         = native UserCharacter+0x10 identity
 *
 * Native local IDs are compact and stable for an append-only owner set:
 * Kirito11001=1; non-starters sorted by immutable backendOwnedId => 2..N.
 * No network, native memory write, save write, Party write or Scout action.
 */
'use strict';
globalThis.SAOMDR5CompactNativeRegistry=(()=>{
 const STARTER=11001,MAX=4096;
 let generation=0,currentState=null;
 const integer=(n,max=0x7fffffff)=>Number.isSafeInteger(n)&&n>=1&&n<=max;
 function validate(entries){
  if(!Array.isArray(entries)||entries.length<1||entries.length>MAX)
   throw Error('compact registry owner set invalid');
  const masters=new Set(),backends=new Set(),locals=new Set(),rows=[];
  for(const row of entries){
   if(!row||!integer(row.masterId,0xffffffff)||
      !integer(row.backendOwnedId)||!integer(row.localId,MAX)||
      masters.has(row.masterId)||backends.has(row.backendOwnedId)||
      locals.has(row.localId))
    throw Error('compact registry row invalid');
   masters.add(row.masterId);backends.add(row.backendOwnedId);locals.add(row.localId);
   rows.push({masterId:row.masterId,backendOwnedId:row.backendOwnedId,
    localId:row.localId});
  }
  const starter=rows.find(r=>r.masterId===STARTER);
  if(!starter||starter.localId!==1)throw Error('compact registry starter invalid');
  const expected=new Map([[STARTER,1]]);
  rows.filter(r=>r.masterId!==STARTER)
   .sort((a,b)=>a.backendOwnedId-b.backendOwnedId)
   .forEach((r,i)=>expected.set(r.masterId,i+2));
  for(const row of rows)
   if(expected.get(row.masterId)!==row.localId)
    throw Error('compact registry mapping not canonical');
  // A backend identity must never be confused with another owner's compact
  // native ID. If such a collision ever occurs, fail closed instead of
  // guessing during formation migration.
  for(const row of rows)
   if(locals.has(row.backendOwnedId)&&row.backendOwnedId!==row.localId)
    throw Error('backend/native namespace numeric collision');
  return rows;
 }
 function publish(entries,source){
  if(typeof source!=='string'||source.length<1||source.length>48)
   throw Error('compact registry source invalid');
  const rows=validate(entries);
  if(currentState){
   if(rows.length<currentState.rows.length)
    throw Error('compact registry owner set regressed in-process');
   const prior=new Map(currentState.rows.map(r=>[r.masterId,r]));
   for(const row of rows){
    const old=prior.get(row.masterId);
    if(old&&(old.backendOwnedId!==row.backendOwnedId||old.localId!==row.localId))
     throw Error('compact registry preexisting identity changed');
   }
  }
  generation++;
  const byBackend=new Map(),byLocal=new Map(),byMaster=new Map();
  for(const row of rows){
   const frozen=Object.freeze({...row});
   byBackend.set(row.backendOwnedId,frozen);
   byLocal.set(row.localId,frozen);byMaster.set(row.masterId,frozen);
  }
  currentState=Object.freeze({generation,source,
   rows:Object.freeze(rows.map(r=>Object.freeze({...r}))),
   byBackend,byLocal,byMaster});
  return generation;
 }
 function translate(value){
  if(!Number.isSafeInteger(value)||value<0||value>0x7fffffff||!currentState)
   return null;
  if(value===0)return Object.freeze({value:0,changed:false,kind:'empty'});
  const native=currentState.byLocal.get(value);
  if(native)return Object.freeze({value,changed:false,kind:'compact',
   masterId:native.masterId});
  const legacy=currentState.byBackend.get(value);
  if(!legacy)return Object.freeze({value,changed:false,kind:'unknown'});
  return Object.freeze({value:legacy.localId,changed:true,kind:'legacy-backend-id',
   masterId:legacy.masterId,backendOwnedId:legacy.backendOwnedId});
 }
 function snapshot(){
  if(!currentState)return null;
  return Object.freeze({generation:currentState.generation,
   source:currentState.source,count:currentState.rows.length,
   rows:currentState.rows});
 }
 return Object.freeze({publish,translate,snapshot,status(){return Object.freeze({
  ready:!!currentState,generation,count:currentState?currentState.rows.length:0,
  source:currentState?currentState.source:null,policy:'compact-native-local-id-v1'
 });}});
})();