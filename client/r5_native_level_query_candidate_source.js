/* R5 ALTERNATIVE native authoritative Level query candidate, SOURCE ONLY.
 * Existing pinned build555 client/native_player_state.js calls:
 *   readLevel(character.add(0x70)) -> signed integer, RVA 0xB2D224.
 * This wrapper maps ONLY the exact same original game-owned character object
 * and address (owned.pointer + 0x70) to a freshly verified server Level.
 * It changes the return register of THAT getter invocation, not saved
 * native char+0x70, not the global GameApi+0xE0 roster, and not backend data.
 *
 * IMPORTANT: a generic getter hook may affect other original game systems.
 * It has NOT been installed, connected to the combined R5 source pilot,
 * or proven safe across inventory, Town, battle and Member Selection.
 */
'use strict';
globalThis.SAOMDR5NativeLevelQueryCandidate=(()=>{
 const GETTER_RVA=0x00b2d224;
 const stop=x=>{throw Error('R5 general Level getter candidate STOP: '+x);};
 const valid=x=>Number.isSafeInteger(x)&&x>=1&&x<=1000;
 /**
  * getAuthenticatedIndex() must return an in-process, same-session,
  * complete native index from makeAuthenticatedOwnerIndex(), or null.
  * A missing/currently invalid authenticated profile gives NO substitute.
  * Site bytecode pinning requires the original getter's actual source bytes
  * before this is even considered for an Android candidate release.
  */
 function makeCandidate(base,getAuthenticatedIndex,{originalGetterBytesPinned=false}={}){
  if(!base||typeof getAuthenticatedIndex!=='function')
   stop('pinned original library and account-scoped owner index needed');
  if(originalGetterBytesPinned!==true)
   stop('getter body provenance unverified; refuse global query hook');
  return Interceptor.attach(base.add(GETTER_RVA),{
   onEnter(args){
    this.r5ReturnLevel=null;
    try{
     const current=getAuthenticatedIndex();
     if(!current||!current.byLocalId||current.count<1||current.count>4096)
      return;
     const field=args[0];
     if(!field||field.isNull())return;
     const object=field.sub(0x70);
     const nativeId=object.add(0x10).readS32();
     const owned=current.byLocalId.get(nativeId);
     if(!owned||!valid(owned.authoritativeLevel)||
        !object.equals(owned.pointer)||!field.equals(owned.pointer.add(0x70)))
      return;
     this.r5ReturnLevel=owned.authoritativeLevel;
    }catch(_){this.r5ReturnLevel=null;}
   },
   onLeave(retval){
    if(valid(this.r5ReturnLevel))
     retval.replace(ptr(this.r5ReturnLevel));
    this.r5ReturnLevel=null;
   }
  });
 }
 return Object.freeze({GETTER_RVA,makeCandidate,
  sourceOnly:true,originalGetterBodyBytesInCurrentEvidence:false,
  safeToEnableInAndroid:false});
})();
