/* R5 source-only: capture EXISTING v0.5a BASE verifier, no extra request,
 * no token persistence, no account write. Bundle after
 * r5_authenticated_snapshot_contract.mjs (with export removed by R5 builder).
 * NOT installed or tested in Android.
 */
'use strict';
globalThis.SAOMDR5OriginalVerifierBridge=(()=>{
 const URL='https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api/v1/owned-profile';
 const SUCCESS=/^v0\.5a owned-profile-verified inventoryCount=\d+ partyCount=\d+ native-save-unchanged$/;
 const frames=new Map();
 let snapshot=null,epoch=0,armed=false,disposed=false,invalidateListener=null;
 const tid=()=>Java.use('java.lang.Thread').currentThread().getId().toString();
 const invalidate=()=>{
   snapshot=null;epoch++;
   if(typeof invalidateListener==='function')invalidateListener();
 };
 function install(onInvalidate,log){
  if(disposed)throw Error('R5 verifier disposed: cannot rearm original Java wrappers');
  if(armed)throw Error('R5 original verifier already armed');
  if(typeof validateR5Snapshot!=='function')
   throw Error('R5 original v0.5a snapshot validator absent from source bundle');
  invalidateListener=onInvalidate;
  if(typeof Java==='undefined'||typeof Java.perform!=='function')
   throw Error('Java bridge unavailable');
  Java.perform(()=>{
   try {
   const Profile=Java.use('org.cocos2dx.lib.SaomdStandaloneProfile');
   const Owned=Java.use('org.cocos2dx.lib.SaomdStandaloneOwnedProfile');
   const originalGET=Profile.getJson.overload('java.lang.String','java.lang.String','int');
   const originalVerify=Owned.readOnly.overload('org.json.JSONObject','java.lang.String','java.lang.String','int');
   const originalLog=Owned.log.overload('java.lang.String');
   originalGET.implementation=function(url,secret,limit){
    if(disposed)return originalGET.call(this,url,secret,limit);
    const result=originalGET.call(this,url,secret,limit);
    // The ORIGINAL v0.5a HTTPS code handles the credential; R5 never sends,
    // stores, logs, returns or retries it. Capture ONLY returned profile JSON.
    if(String(url)===URL){
     const frame=frames.get(tid());
     if(frame){
      try{
       if(frame.raw!==null||result===null)throw Error('ambiguous JSON response');
       frame.raw=JSON.parse(String(result.toString()));
      }catch(_){frame.ambiguous=true;frame.raw=null;}
     }
    }
    return result;
   };
   originalLog.implementation=function(message){
    if(disposed)return originalLog.call(this,message);
    try{
     const frame=frames.get(tid()),msg=String(message);
     if(frame&&msg.startsWith('v0.5a owned-profile-verified')){
      if(frame.success!==null||!SUCCESS.test(msg))frame.ambiguous=true;
      else{frame.success=msg;frame.sameThreadVerified=true;}
     }
    }catch(_){}
    return originalLog.call(this,message);
   };
   originalVerify.implementation=function(me,code,secret,prior){
    if(disposed)return originalVerify.call(this,me,code,secret,prior);
    const key=tid();
    invalidate();
    // Each invocation retains its own generation. Another verification
    // (including an overlapping DIFFERENT Java thread) invalidates older
    // generations immediately. Older success/failure MUST NOT publish or
    // clear a newer complete authenticated snapshot.
    const frame={raw:null,success:null,sameThreadVerified:false,
      generation:epoch,
      previousInventoryCount:Number(prior),ambiguous:frames.has(key),
      verifiedPlayerId:null,verifiedPlayerCode:null};
    try{
     frame.verifiedPlayerId=String(me.getString('id'));
     frame.verifiedPlayerCode=String(code);
    }catch(_){frame.ambiguous=true;}
    frames.set(key,frame);
    let returned=false;
    try{
     const outcome=originalVerify.call(this,me,code,secret,prior);
     returned=true;
     return outcome;
    }finally{
     try{
      // Do not even VALIDATE an older response against current session state.
      // A more recent verification already reset the generation and may
      // have successfully published a newer Party/Favourite revision.
      if(disposed||frame.generation!==epoch)throw Error('obsolete verifier generation');
      if(!returned||frame.ambiguous||frame.raw===null||!frame.sameThreadVerified)
       throw Error('original v0.5a verifier was not successful/complete');
      const checked=validateR5Snapshot({
       sameThreadVerified:true,
       verifierSuccessLog:frame.success,
       previousInventoryCount:frame.previousInventoryCount,
       verifiedPlayerId:frame.verifiedPlayerId,
       verifiedPlayerCode:frame.verifiedPlayerCode
      },frame.raw);
      if(disposed||frame.generation!==epoch)throw Error('obsolete verifier generation'); // never publish
      snapshot=checked;
      if(typeof log==='function')log('validated-original-owned-snapshot',{
       ownedCount:checked.count,formationRevision:checked.formationRevision
      });
     }catch(_){
      if(!disposed&&frame.generation===epoch){
       snapshot=null;
       if(typeof log==='function')log('owned-snapshot-blocked');
      }
     }finally{
      // A nested same-thread call may replace the frame, so delete only
      // the actual frame belonging to this invocation.
      if(frames.get(key)===frame)frames.delete(key);
     }
    }
   };
   armed=true;
   if(typeof log==='function')log('original-v05a-readonly-verifier-bridge-armed');
   } catch (_) {
     // Java.perform() may run AFTER install() returns. Its original class
     // loader/hook errors cannot be caught by the outer K2 armBridge() call.
     // Never emit raw Java errors: they can contain player/session data.
     armed=false;snapshot=null;epoch++;
     if(typeof log==='function')log('original-v05a-bridge-java-class-hooks-unavailable');
   }
  });
 }
 function current(){
  // Does not expose the Java credential, code, UUID, raw response or frame.
  return disposed?null:(snapshot?Object.freeze({epoch,snapshot}):null);
 }
 function dispose(){
  // Method wrappers intentionally remain attached while original Java calls
  // finish. After disposal all hooks strictly delegate to the original
  // implementation and cannot republish a discarded R5 snapshot.
  if(disposed)return;
  disposed=true;
  invalidate();frames.clear();invalidateListener=null;
 }
 return Object.freeze({install,current,invalidate,dispose,
  get armed(){return armed&&!disposed;},get disposed(){return disposed;},
  get epoch(){return epoch;}});
})();
