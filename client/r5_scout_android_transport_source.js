/* SOURCE-ONLY Frida17/ARM64 bridge to the FUTURE in-game Java Scout gateway.
 *
 * This transport runs INSIDE SAOMD itself. It uses the already encrypted app
 * installation identity via Java, not a separate PC python/ADB/Frida listen
 * bridge and NEVER receives the bearer token.
 *
 * The first substantial signed BASE/ARM64 update will include the Java
 * gateway + reviewed original native Scout hooks. After that, the default
 * banner title/prices/weights are data fetched on EACH Scout screen open.
 * No downloaded JavaScript, DEX, ELF, APK or hook offsets are executed.
 *
 * Required preceding (baked once into the reviewed startup agent):
 * - Java=SAOMDM7Java.default (Frida17 Java bridge)
 * - validateInGameScoutPreview, reconcileInGameScoutDraw pure validators
 * - SAOMDR5OriginalMasterIds pinned original complete game master catalogue
 */
'use strict';
globalThis.SAOMDR5ScoutTransport=(()=>{
 const BANNER='personal-client555';
 let current=null,accountId=null,publicCode=null,seen=0;
 let currentOriginalEpoch=null,authenticatedPreviewOwner=null;
 function m8diag(event){
  try{
   if(globalThis.SAOMDM8ScoutEvent)globalThis.SAOMDM8ScoutEvent(event);
  }catch(_){}
 }
 let lastAuthenticatedOwnedProofEpoch=0;
 let pendingNativeRecovery=null;
 const sameProcessPresentationKeys=new Set();
 let cachedOwnedRestoreAttempted=false;
 function verifyOriginalResult(plan,scoutApi){
  if(!plan||plan.scope!=='r5-original-native-scout-delivery-plan'||
     !scoutApi||scoutApi.isNull())return false;
  const hydrator=globalThis.SAOMDR5OwnedNativeHydrator;
  if(!hydrator||typeof hydrator.verifyOriginalScoutResult!=='function')
   throw Error('Original Scout result verifier unavailable');
  const accepted=hydrator.verifyOriginalScoutResult(scoutApi,plan)===true;
  m8diag(accepted?'scout-r513-original-result-native-readback-accepted':
   'scout-r513-original-result-native-readback-pending');
  return accepted;
 }
 function deferNativeRecoveryUntilMemberSelection(plan,proofEpoch=lastAuthenticatedOwnedProofEpoch){
  if(!plan||plan.scope!=='r5-original-native-scout-delivery-plan'||
     !Number.isInteger(proofEpoch)||proofEpoch<=0)
   throw Error('Verified deferred Scout recovery plan/proof missing');
  pendingNativeRecovery=Object.freeze({
   plan,proofEpoch,deferredForMemberSelection:true,
   recoveryMode:'same-process-deferred'
  });
  m8diag('scout-r514-native-recovery-deferred-until-member-selection');
  return true;
 }
 globalThis.SAOMDR5ScoutDeferredRecoveryPending=()=>!!pendingNativeRecovery&&
  pendingNativeRecovery.deferredForMemberSelection===true;
 globalThis.SAOMDR5ScoutDeferredRecoveryProvider=siteRva=>{
  const state=pendingNativeRecovery;
  if(!state||state.deferredForMemberSelection!==true||siteRva!==0x11ac684)
   return false;
  const hydrator=globalThis.SAOMDR5OwnedNativeHydrator;
  if(!hydrator||typeof hydrator.publishScoutRecovery!=='function')
   throw Error('Deferred native owned recovery hydrator unavailable');
  if(hydrator.publishScoutRecovery(state.plan)!==true)
   throw Error('Deferred native owned recovery plan rejected');
  pendingNativeRecovery=Object.freeze({
   plan:state.plan,proofEpoch:state.proofEpoch,deferredForMemberSelection:false,
   recoveryMode:state.recoveryMode||'same-process-deferred'
  });
  m8diag('scout-r514-member-selection-recovery-plan-published');
  return true;
 };
 function beginNativeRecovery(plan,proofEpoch=lastAuthenticatedOwnedProofEpoch,scoutApi=null){
  if(!plan||plan.scope!=='r5-original-native-scout-delivery-plan'||
     !Number.isInteger(proofEpoch)||proofEpoch<=0)
   throw Error('Verified direct Scout recovery plan/proof missing');
  const hydrator=globalThis.SAOMDR5OwnedNativeHydrator;
  if(!hydrator||typeof hydrator.publishScoutRecovery!=='function')
   throw Error('Native owned recovery hydrator unavailable');
  pendingNativeRecovery=Object.freeze({
   plan,proofEpoch,recoveryMode:'process-restart'
  });
  if(hydrator.publishScoutRecovery(plan)!==true){
   pendingNativeRecovery=null;
   throw Error('Native owned recovery plan rejected');
  }
  m8diag('scout-r5-native-recovery-plan-published');
  if(scoutApi&&typeof hydrator.hydrateScoutRecovery==='function'){
   const completed=hydrator.hydrateScoutRecovery(scoutApi,plan.requestKey)===true;
   m8diag(completed?'scout-r5-confirmed-callback-recovery-complete':
    'scout-r5-confirmed-callback-recovery-pending');
  }
  return true;
 }
 globalThis.SAOMDR5ScoutCachedOwnedRecoveryProvider=()=>{
  if(cachedOwnedRestoreAttempted)return false;
  cachedOwnedRestoreAttempted=true;
  try{
   const raw=JSON.parse(jniCachedOwnedProfile());
   if(!raw||raw.cached!==true||!raw.ownedProfile)return false;
   const hydrator=globalThis.SAOMDR5OwnedNativeHydrator;
   if(!hydrator||typeof hydrator.publishCachedOwnedProfile!=='function')
    throw Error('Cached owned native hydrator unavailable');
   if(hydrator.publishCachedOwnedProfile(raw.ownedProfile)!==true)
    throw Error('Cached owned profile rejected');
   m8diag('scout-r5-cached-owned-restore-plan-published');
   return true;
  }catch(_){
   m8diag('scout-r5-cached-owned-restore-unavailable');
   return false;
  }
 };
  globalThis.SAOMDR5ScoutRecoveryNativeReadbackConsumer=readback=>{
  const state=pendingNativeRecovery;
  if(!state||!readback||
     readback.scope!=='r5-original-native-owned-vector-readback'||
     readback.authenticatedOwnedCount!==state.plan.expectedNativeCount||
     readback.nativeOwnedCount!==state.plan.expectedNativeCount||
     !Array.isArray(readback.nativeRows))
   return false;
  try{
   const check=Object.freeze({
    scope:'original-authenticated-native-owned-readback',
    originalV05aVerifierPassed:true,sameRegisteredAccount:true,
    requestKey:state.plan.requestKey,drawId:state.plan.drawId,
    authenticatedOwnedCount:state.plan.expectedNativeCount,
    nativeOwnedCount:readback.nativeOwnedCount,
    nativeRows:readback.nativeRows.map(row=>Object.freeze({...row})),
    newMasterIds:[...state.plan.newMasterIds]
   });
   verifyR5ScoutNativeReadback(state.plan,check);
   // Same-process deferred delivery already has the journaled post-draw
   // profile and complete native readback, so use the canonical Java ACK.
   // Process-restart recovery is stricter: it must bind the fresh recovery
   // proof epoch published by pendingRecoveryFromNative().
   let ok=false;
   m8diag('scout-r5-jni-recovery-ack-enter');
   if(state.recoveryMode==='same-process-deferred'){
    m8diag('scout-r519-same-process-canonical-ack');
    ok=jniAcknowledgeNativeReadback(
     state.plan.requestKey,JSON.stringify(check));
   }else{
    const receipt=Object.freeze({
     scope:'direct-jni-authenticated-native-owned-recovery',
     requestKey:state.plan.requestKey,drawId:state.plan.drawId,
     authenticatedOwnedProofEpoch:state.proofEpoch,
     authenticatedOwnedCount:state.plan.expectedNativeCount,
     nativeOwnedCount:readback.nativeOwnedCount,
     nativeRows:readback.nativeRows.map(row=>Object.freeze({...row})),
     newMasterIds:[...state.plan.newMasterIds]
    });
    m8diag('scout-r519-process-restart-epoch-ack');
    ok=jniAcknowledgeRecoveredNativeReadback(
     state.plan.requestKey,JSON.stringify(receipt));
   }
   m8diag(ok?'scout-r5-jni-recovery-acknowledged':
    'scout-r5-jni-recovery-ack-rejected');
   if(ok){
    const key=state.plan.requestKey;
    pendingNativeRecovery=null;
    try{
     jniRefreshPreviewCache();
     m8diag('scout-recovered-journal-cache-refresh-requested');
    }catch(_){m8diag('scout-recovered-journal-cache-refresh-deferred');}
    try{
     const present=globalThis.SAOMDR5ScoutPresentationConsumer;
     if(typeof present!=='function'){
      m8diag('scout-r5-post-ack-result-animation-consumer-unavailable');
     }else{
      const accepted=present({
       requestKey:key,source:'direct-jni-recovery-ack'
      })===true;
      m8diag(accepted?
       'scout-r5-post-ack-result-animation-dispatch-accepted':
       'scout-r5-post-ack-result-animation-dispatch-declined');
     }
    }catch(_){m8diag('scout-r5-post-ack-result-animation-dispatch-failed');}
    sameProcessPresentationKeys.delete(key);
   }
   return ok;
  }catch(_){
   m8diag('scout-r5-jni-recovery-ack-incomplete');
   return false;
  }
 };

 function probeNativeJni(){
  let modules=[];
  try{modules=Process.enumerateModules();}catch(_){
   m8diag('scout-r43-module-enumeration-failed');return;
  }
  const names=new Set(modules.map(m=>String(m.name)));
  if(names.has('libart.so'))m8diag('scout-r43-libart-present');
  else m8diag('scout-r43-libart-absent');
  if(names.has('libandroid_runtime.so'))m8diag('scout-r43-libandroid-runtime-present');
  else m8diag('scout-r43-libandroid-runtime-absent');
  let getCreated=null;
  try{getCreated=Module.getGlobalExportByName('JNI_GetCreatedJavaVMs');}
  catch(_){m8diag('scout-r43-jni-getcreatedvms-unavailable');return;}
  if(!getCreated||getCreated.isNull()){
   m8diag('scout-r43-jni-getcreatedvms-unavailable');return;
  }
  m8diag('scout-r43-jni-getcreatedvms-found');
  try{
   const outVm=Memory.alloc(Process.pointerSize),outCount=Memory.alloc(4);
   outVm.writePointer(ptr(0));outCount.writeU32(0);
   const fn=new NativeFunction(getCreated,'int',['pointer','int','pointer']);
   const rc=fn(outVm,1,outCount);
   const count=outCount.readU32(),vm=outVm.readPointer();
   if(rc!==0||count<1||vm.isNull()){
    m8diag('scout-r43-jni-vm-query-failed');return;
   }
   m8diag('scout-r43-jni-vm-found');
   const table=vm.readPointer();
   const getEnvPtr=table.add(Process.pointerSize*6).readPointer();
   if(getEnvPtr.isNull()){
    m8diag('scout-r43-jni-getenv-entry-missing');return;
   }
   const outEnv=Memory.alloc(Process.pointerSize);outEnv.writePointer(ptr(0));
   const getEnv=new NativeFunction(getEnvPtr,'int',['pointer','pointer','int']);
   const envRc=getEnv(vm,outEnv,0x00010006),env=outEnv.readPointer();
   if(envRc!==0||env.isNull()){
    m8diag('scout-r43-jni-current-thread-not-attached');return;
   }
   m8diag('scout-r43-jni-env-ready');
   const jni=env.readPointer();
   const findClassPtr=jni.add(Process.pointerSize*6).readPointer();
   const exceptionOccurredPtr=jni.add(Process.pointerSize*15).readPointer();
   const exceptionClearPtr=jni.add(Process.pointerSize*17).readPointer();
   if(findClassPtr.isNull()||exceptionOccurredPtr.isNull()||exceptionClearPtr.isNull()){
    m8diag('scout-r43-jni-class-api-missing');return;
   }
   const findClass=new NativeFunction(findClassPtr,'pointer',['pointer','pointer']);
   const exceptionOccurred=new NativeFunction(exceptionOccurredPtr,'pointer',['pointer']);
   const exceptionClear=new NativeFunction(exceptionClearPtr,'void',['pointer']);
   const gateway=findClass(env,Memory.allocUtf8String(
    'org/cocos2dx/lib/SaomdStandaloneScoutGateway'));
   if(!gateway.isNull()){
    m8diag('scout-r43-jni-gateway-class-found');return;
   }
   const pending=exceptionOccurred(env);
   if(!pending.isNull())exceptionClear(env);
   m8diag('scout-r43-jni-gateway-class-not-found');
  }catch(_){
   m8diag('scout-r43-native-jni-probe-failed');
  }
 }
 function currentJni(){
  const getCreated=Module.getGlobalExportByName('JNI_GetCreatedJavaVMs');
  const outVm=Memory.alloc(Process.pointerSize),outCount=Memory.alloc(4);
  outVm.writePointer(ptr(0));outCount.writeU32(0);
  const getCreatedFn=new NativeFunction(getCreated,'int',
   ['pointer','int','pointer']);
  const rc=getCreatedFn(outVm,1,outCount);
  const vm=outVm.readPointer();
  if(rc!==0||outCount.readU32()<1||vm.isNull())
   throw Error('JavaVM unavailable');
  const invoke=vm.readPointer();
  const getEnvPtr=invoke.add(Process.pointerSize*6).readPointer();
  if(getEnvPtr.isNull())throw Error('JNI GetEnv unavailable');
  const outEnv=Memory.alloc(Process.pointerSize);outEnv.writePointer(ptr(0));
  const getEnv=new NativeFunction(getEnvPtr,'int',
   ['pointer','pointer','int']);
  if(getEnv(vm,outEnv,0x00010006)!==0)
   throw Error('Current Scout thread not attached to JavaVM');
  const env=outEnv.readPointer();
  if(env.isNull())throw Error('JNIEnv unavailable');
  return {vm,env,jni:env.readPointer()};
 }
 function jniFn(jni,index,ret,args){
  const p=jni.add(Process.pointerSize*index).readPointer();
  if(p.isNull())throw Error('JNI function table entry missing');
  return new NativeFunction(p,ret,args);
 }
 function clearJniException(env,jni){
  const occurred=jniFn(jni,15,'pointer',['pointer']);
  const pending=occurred(env);
  if(pending.isNull())return false;
  jniFn(jni,17,'void',['pointer'])(env);
  return true;
 }
 function withGatewayClass(fn){
  const {env,jni}=currentJni();
  const findClass=jniFn(jni,6,'pointer',['pointer','pointer']);
  const clazz=findClass(env,Memory.allocUtf8String(
   'org/cocos2dx/lib/SaomdStandaloneScoutGateway'));
  const classException=clearJniException(env,jni);
  if(clazz.isNull()||classException)
   throw Error('JNI Scout gateway class unavailable');
  try{return fn(env,jni,clazz);}
  finally{try{jniFn(jni,23,'void',['pointer','pointer'])(env,clazz);}catch(_){}}
 }
 function jniStaticMethod(env,jni,clazz,name,sig){
  const getId=jniFn(jni,113,'pointer',
   ['pointer','pointer','pointer','pointer']);
  const id=getId(env,clazz,Memory.allocUtf8String(name),
   Memory.allocUtf8String(sig));
  const methodException=clearJniException(env,jni);
  if(id.isNull()||methodException)
   throw Error('JNI Scout gateway method unavailable');
  return id;
 }
 function jniRefreshPreviewCache(){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'refreshPreviewCacheAsync','()Z');
   const call=jniFn(jni,117,'uchar',['pointer','pointer','pointer']);
   const ok=call(env,clazz,id)!==0;
   const callException=clearJniException(env,jni);
   if(callException)throw Error('JNI preview refresh threw');
   return ok;
  });
 }
 function jniAwaitCachedPreview(timeoutMs){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'awaitCachedPreviewFromNative','(I)Ljava/lang/String;');
   const args=Memory.alloc(8);args.writeS32(timeoutMs);
   const call=jniFn(jni,116,'pointer',
    ['pointer','pointer','pointer','pointer']);
   const value=call(env,clazz,id,args);
   if(clearJniException(env,jni))
    throw Error('JNI bounded Scout cache wait threw');
   if(value.isNull())return null;
   return jniReadString(env,jni,value,'JNI bounded Scout cache wait');
  });
 }
 function jniRestoreCachedOwnedProofEpoch(){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'restoreCachedOwnedProofEpochFromNative','()I');
   const call=jniFn(jni,131,'int',
    ['pointer','pointer','pointer','pointer']);
   const value=call(env,clazz,id,ptr(0));
   if(clearJniException(env,jni))
    throw Error('JNI cached owned proof restore threw');
   if(!Number.isInteger(value)||value<0)
    throw Error('JNI cached owned proof epoch invalid');
   return value;
  });
 }
  function jniCachedPreview(){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'cachedPreview','()Ljava/lang/String;');
   const call=jniFn(jni,114,'pointer',
    ['pointer','pointer','pointer']);
   const value=call(env,clazz,id);
   const callException=clearJniException(env,jni);
   if(callException)throw Error('JNI cached preview getter threw');
   if(value.isNull())return null;
   const getUtf=jniFn(jni,169,'pointer',
    ['pointer','pointer','pointer']);
   const releaseUtf=jniFn(jni,170,'void',
    ['pointer','pointer','pointer']);
   const chars=getUtf(env,value,ptr(0));
   const utfException=clearJniException(env,jni);
   if(chars.isNull()||utfException){
    try{jniFn(jni,23,'void',['pointer','pointer'])(env,value);}catch(_){}
    throw Error('JNI cached preview UTF unavailable');
   }
   let result;
   try{result=chars.readUtf8String();}
   finally{
    releaseUtf(env,value,chars);
    try{jniFn(jni,23,'void',['pointer','pointer'])(env,value);}catch(_){}
   }
   if(typeof result!=='string'||result.length<2||
      result.length>4*1024*1024)
    throw Error('JNI cached preview bounds rejected');
   return result;
  });
 }
 function jniNewString(env,jni,text){
  if(typeof text!=='string')throw Error('JNI string argument invalid');
  const value=jniFn(jni,167,'pointer',['pointer','pointer'])(
   env,Memory.allocUtf8String(text));
  const failed=clearJniException(env,jni);
  if(value.isNull()||failed)throw Error('JNI string allocation failed');
  return value;
 }
 function jniReadString(env,jni,value,label){
  if(value.isNull())throw Error(label+' returned null');
  const getUtf=jniFn(jni,169,'pointer',
   ['pointer','pointer','pointer']);
  const releaseUtf=jniFn(jni,170,'void',
   ['pointer','pointer','pointer']);
  const chars=getUtf(env,value,ptr(0));
  const failed=clearJniException(env,jni);
  if(chars.isNull()||failed){
   try{jniFn(jni,23,'void',['pointer','pointer'])(env,value);}catch(_){}
   throw Error(label+' UTF unavailable');
  }
  let result;
  try{result=chars.readUtf8String();}
  finally{
   releaseUtf(env,value,chars);
   try{jniFn(jni,23,'void',['pointer','pointer'])(env,value);}catch(_){}
  }
  if(typeof result!=='string'||result.length<2||result.length>4*1024*1024)
   throw Error(label+' bounds rejected');
  return result;
 }
 function jniR5DrawMethodsReady(){
  return withGatewayClass((env,jni,clazz)=>{
   jniStaticMethod(env,jni,clazz,'confirmedDrawFromNative',
    '(ILjava/lang/String;)Ljava/lang/String;');
   jniStaticMethod(env,jni,clazz,'claimNativeDeliveryFromNative',
    '(Ljava/lang/String;)Z');
   jniStaticMethod(env,jni,clazz,'acknowledgeVerifiedNativeReadbackFromNative',
    '(Ljava/lang/String;Ljava/lang/String;)Z');
   jniStaticMethod(env,jni,clazz,'cachedOwnedProfileFromNative',
    '()Ljava/lang/String;');
   jniStaticMethod(env,jni,clazz,'pendingRecoveryFromNative',
    '()Ljava/lang/String;');
   jniStaticMethod(env,jni,clazz,'acknowledgeRecoveredNativeReadbackFromNative',
    '(Ljava/lang/String;Ljava/lang/String;)Z');
   jniStaticMethod(env,jni,clazz,'refreshOriginalVerifierAsyncFromNative','()Z');
   jniStaticMethod(env,jni,clazz,'authenticatedOwnedProofEpochFromNative','()I');
   return true;
  });
 }
 function jniConfirmedDraw(count,digest){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,'confirmedDrawFromNative',
    '(ILjava/lang/String;)Ljava/lang/String;');
   const jd=jniNewString(env,jni,digest),args=Memory.alloc(Process.pointerSize*2);
   args.writeU64(0);args.writeS32(count);args.add(Process.pointerSize).writePointer(jd);
   try{
    const call=jniFn(jni,116,'pointer',
     ['pointer','pointer','pointer','pointer']);
    const value=call(env,clazz,id,args);
    const failed=clearJniException(env,jni);
    if(failed)throw Error('JNI confirmed draw threw');
    return jniReadString(env,jni,value,'JNI confirmed draw');
   }finally{
    try{jniFn(jni,23,'void',['pointer','pointer'])(env,jd);}catch(_){}
   }
  });
 }
 function jniClaimNativeDelivery(key){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,'claimNativeDeliveryFromNative',
    '(Ljava/lang/String;)Z');
   const jk=jniNewString(env,jni,key),args=Memory.alloc(Process.pointerSize);
   args.writePointer(jk);
   try{
    const call=jniFn(jni,119,'uchar',
     ['pointer','pointer','pointer','pointer']);
    const ok=call(env,clazz,id,args)!==0;
    if(clearJniException(env,jni))throw Error('JNI native delivery claim threw');
    return ok;
   }finally{
    try{jniFn(jni,23,'void',['pointer','pointer'])(env,jk);}catch(_){}
   }
  });
 }
 function jniAcknowledgeNativeReadback(key,receiptJson){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'acknowledgeVerifiedNativeReadbackFromNative',
    '(Ljava/lang/String;Ljava/lang/String;)Z');
   const jk=jniNewString(env,jni,key),jr=jniNewString(env,jni,receiptJson);
   const args=Memory.alloc(Process.pointerSize*2);
   args.writePointer(jk);args.add(Process.pointerSize).writePointer(jr);
   try{
    const call=jniFn(jni,119,'uchar',
     ['pointer','pointer','pointer','pointer']);
    const ok=call(env,clazz,id,args)!==0;
    if(clearJniException(env,jni))throw Error('JNI native readback ACK threw');
    return ok;
   }finally{
    try{jniFn(jni,23,'void',['pointer','pointer'])(env,jk);}catch(_){}
    try{jniFn(jni,23,'void',['pointer','pointer'])(env,jr);}catch(_){}
   }
  });
 }
 function jniCachedOwnedProfile(){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'cachedOwnedProfileFromNative','()Ljava/lang/String;');
   const call=jniFn(jni,116,'pointer',
    ['pointer','pointer','pointer','pointer']);
   const value=call(env,clazz,id,ptr(0));
   if(clearJniException(env,jni)||value.isNull())
    throw Error('JNI cached owned profile unavailable');
   return jniReadString(env,jni,value,'JNI cached owned profile');
  });
 }
  function jniPendingRecovery(){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'pendingRecoveryFromNative','()Ljava/lang/String;');
   const call=jniFn(jni,116,'pointer',
    ['pointer','pointer','pointer','pointer']);
   const value=call(env,clazz,id,ptr(0));
   const thrown=jniFn(jni,15,'pointer',['pointer'])(env);
   if(!thrown.isNull()){
    jniFn(jni,17,'void',['pointer'])(env);
    let kind='unclassified',type=null;
    try{
     type=jniFn(jni,31,'pointer',['pointer','pointer'])(env,thrown);
     const method=jniFn(jni,33,'pointer',['pointer','pointer','pointer','pointer'])(
      env,type,Memory.allocUtf8String('getMessage'),Memory.allocUtf8String('()Ljava/lang/String;'));
     if(clearJniException(env,jni)||method.isNull())throw Error();
     const message=jniFn(jni,36,'pointer',['pointer','pointer','pointer','pointer'])(env,thrown,method,ptr(0));
     if(clearJniException(env,jni)||message.isNull())throw Error();
     const text=jniReadString(env,jni,message,'Recovery reason');
     // Emit fixed categories only. Never log server payloads or account values.
     if(text.includes('not an already-claimed'))kind='unclaimed-intent';
     else if(text.includes('master set changed'))kind='owned-set-changed';
     else if(text.includes('owned row changed'))kind='owned-row-changed';
     else if(text.includes('HTTP'))kind='network-or-server';
     else if(text.includes('Original')||text.includes('verifier'))kind='original-verifier';
    }catch(_){clearJniException(env,jni);}
    finally{
     if(type&&!type.isNull())jniFn(jni,23,'void',['pointer','pointer'])(env,type);
     jniFn(jni,23,'void',['pointer','pointer'])(env,thrown);
    }
    m8diag('scout-recovery-blocked-'+kind);
    throw Error('JNI pending Scout recovery unavailable');
   }
   if(value.isNull())
    throw Error('JNI pending Scout recovery unavailable');
   return jniReadString(env,jni,value,'JNI pending Scout recovery');
  });
 }
 function jniAcknowledgeRecoveredNativeReadback(key,receiptJson){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'acknowledgeRecoveredNativeReadbackFromNative',
    '(Ljava/lang/String;Ljava/lang/String;)Z');
   const jk=jniNewString(env,jni,key),jr=jniNewString(env,jni,receiptJson);
   const args=Memory.alloc(Process.pointerSize*2);
   args.writePointer(jk);args.add(Process.pointerSize).writePointer(jr);
   try{
    const call=jniFn(jni,119,'uchar',
     ['pointer','pointer','pointer','pointer']);
    const ok=call(env,clazz,id,args)!==0;
    if(clearJniException(env,jni))
     throw Error('JNI recovered native readback ACK threw');
    return ok;
   }finally{
    try{jniFn(jni,23,'void',['pointer','pointer'])(env,jk);}catch(_){}
    try{jniFn(jni,23,'void',['pointer','pointer'])(env,jr);}catch(_){}
   }
  });
 }
  function jniRefreshOriginalVerifierAsync(){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'refreshOriginalVerifierAsyncFromNative','()Z');
   const call=jniFn(jni,119,'uchar',
    ['pointer','pointer','pointer','pointer']);
   const ok=call(env,clazz,id,ptr(0))!==0;
   if(clearJniException(env,jni))
    throw Error('JNI original verifier async probe threw');
   return ok;
  });
 }
 function jniAuthenticatedOwnedProofEpoch(){
  return withGatewayClass((env,jni,clazz)=>{
   const id=jniStaticMethod(env,jni,clazz,
    'authenticatedOwnedProofEpochFromNative','()I');
   const call=jniFn(jni,131,'int',
    ['pointer','pointer','pointer','pointer']);
   const value=call(env,clazz,id,ptr(0));
   if(clearJniException(env,jni))
    throw Error('JNI authenticated owned proof epoch threw');
   if(!Number.isInteger(value)||value<0)
    throw Error('JNI authenticated owned proof epoch invalid');
   return value;
  });
 }
 function verifiedOriginalFor(profile){
  const bridge=globalThis.SAOMDR5OriginalVerifierBridge;
  if(!bridge||bridge.armed!==true||typeof bridge.current!=='function')return null;
  const live=bridge.current(),snap=live&&live.snapshot;
  if(!live||!Number.isSafeInteger(live.epoch)||!snap||
     snap.originalV05aVerifierPassed!==true||snap.build!==555||
     snap.count!==profile?.inventory?.length||
     !Array.isArray(snap.entries)||snap.entries.length!==snap.count)
   return null;
  const expected=new Map();
  for(const row of profile.inventory){
   if(!row||expected.has(row.character_id))return null;
   expected.set(row.character_id,row);
  }
  for(const row of snap.entries){
   const owner=expected.get(row.masterId);
   if(!owner||owner.backend_owned_id!==row.backendOwnedId||
      owner.level!==row.authoritativeLevel||
      owner.copies!==row.copies)return null;
  }
  return live;
 }
 const masters=globalThis.SAOMDR5OriginalMasterIds;
 if(!Array.isArray(masters)||masters.length<800||
    new Set(masters).size!==masters.length||
    typeof validateInGameScoutPreview!=='function'||
    typeof reconcileInGameScoutDraw!=='function')
  throw Error('Reviewed original master catalogue/gateway validators absent');
 if(typeof Java==='undefined'||typeof Java.performNow!=='function')
  throw Error('Private in-game Android Java gateway cannot attach');
 // All operations take place on the same original Cocos/native callback
 // thread, temporarily attached to JNI by performNow. Java's narrow
 // SaomdStandaloneScoutGateway methods alone handle HTTPS/credential/journal.
 function javaCall(method,args=[]){
  let output,failed=false;
  try{
   Java.performNow(()=>{
    const Gateway=Java.use('org.cocos2dx.lib.SaomdStandaloneScoutGateway');
    const Helper=Java.use('org.cocos2dx.lib.Cocos2dxHelper');
    const context=Helper.getActivity();
    if(context===null||context===undefined||
       (typeof context.isNull==='function'&&context.isNull()))
     throw Error('Activity not ready');
    output=Gateway[method](context,...args);
   });
  }catch(_){failed=true;}
  if(failed)throw Error('Restricted app-local Scout gateway unavailable');
  return output;
 }
 function jsonCall(method,args=[]){
  const result=String(javaCall(method,args));
  if(result.length<2||result.length>4*1024*1024)
   throw Error('Restricted Scout JSON response bounds rejected');
  try{return JSON.parse(result);}
  catch(_){throw Error('Restricted Scout JSON envelope invalid');}
 }
 function acceptPreview(raw,directAuthenticatedProofEpoch=0){
  current=null;accountId=null;publicCode=null;
  currentOriginalEpoch=null;authenticatedPreviewOwner=null;
  const verified=validateInGameScoutPreview(raw,masters);
  accountId=raw.ownedProfile.player.id;
  publicCode=raw.ownedProfile.player.player_code;
  const original=verifiedOriginalFor(raw.ownedProfile);
  if(original){
   currentOriginalEpoch=original.epoch;
   authenticatedPreviewOwner=raw.ownedProfile;
  }
  const directProofReady=Number.isInteger(directAuthenticatedProofEpoch)&&
    directAuthenticatedProofEpoch>0;
  if(directProofReady)
   lastAuthenticatedOwnedProofEpoch=directAuthenticatedProofEpoch;
  current=verified;seen++;
  return Object.freeze({...verified,
   originalV05aDrawReady:original!==null||directProofReady});
 }
 function pendingCatalogInput(raw){
  if(raw?.pendingDrawRequiresReconciliation!==true)return raw;
  if(!raw.catalog||!Array.isArray(raw.catalog.banners))throw Error('Pending catalog unavailable');
  return {...raw,pendingDrawRequiresReconciliation:false,catalog:{...raw.catalog,
   drawsEnabled:false,pilotMaxCount:0,
   banners:raw.catalog.banners.map(b=>({...b,drawsEnabled:false}))}};
 }
 function catalogAfterScoutRecovery(raw,completed,proofEpoch){
  if(completed!==true||!Number.isInteger(proofEpoch)||proofEpoch<=0)return null;
  return {...raw,pendingDrawRequiresReconciliation:false};
 }
 function selectedQuote(data){
  if(!current||!data)return null;
  const clientId=Number.isSafeInteger(data.clientId)?data.clientId:555001;
  const quotes=Array.isArray(current.quotes)&&current.quotes.length?current.quotes:
   [{clientId:555001,catalogDigest:current.catalogDigest}];
  return quotes.find(q=>q.clientId===clientId&&q.catalogDigest===data.catalogDigest)||null;
 }
 function request(action,data={}){
  if(pendingCallbacks.size!==0)
   throw Error('Background Scout operation in progress; synchronous gateway blocked');
  if(action==='init'){
   // Legacy direct Java path retained only for environments where the Frida
   // Java bridge is actually available. BlueStacks ARM64 uses the R4.4 JNI
   // cache path below instead.
   return acceptPreview(pendingCatalogInput(jsonCall('preview')));
  }
  if(action==='draw'){
   const selected=selectedQuote(data);
   if(!current||current.drawsEnabled!==true||
      typeof accountId!=='string'||!selected||
      !data||data.bannerId!==BANNER||
      data.source!=='original-native-character-scout-confirmed'||
      ![1,11].includes(data.count))
    throw Error('Original current character-Scout confirmation missing');
   // Gateway has already persisted the exact same-key intent BEFORE calling
   // Supabase draw. Its JSON response includes only profile+draw, no secret.
   const initial=authenticatedPreviewOwner&&
     verifiedOriginalFor(authenticatedPreviewOwner);
   if(!initial||currentOriginalEpoch===null||
      initial.epoch!==currentOriginalEpoch)
    throw Error('Original v0.5a owned verifier not ready; no Scout charge');
   const raw=jsonCall('confirmedDraw',[data.count,selected.catalogDigest]);
   if(raw.before?.player?.id!==accountId||
      raw.before?.player?.player_code!==publicCode)
    throw Error('Original registered Scout session changed');
   // The Java gateway calls the ORIGINAL INSTALLED readOnlySync after a draw,
   // whose original OwnedProfile success must publish a strictly NEW same-
   // thread generation. Java's claim it "attempted" refresh is NOT proof.
   const updated=verifiedOriginalFor(raw.after);
   if(raw.originalVerifierRefreshAttempted!==true||
      !updated||updated.epoch<=initial.epoch)
    throw Error('Charged Scout pending: fresh original verifier absent; do not deliver native event');
   currentOriginalEpoch=updated.epoch;
   authenticatedPreviewOwner=raw.after;
   return reconcileInGameScoutDraw(raw,data.count,current,masters);
  }
  throw Error('Unsupported private in-game Scout transport action');
 }

 // The native Scout handler is the original Cocos GL thread. Absolutely NO
 // HTTPS may run on it. Java Gateway.submitAsync uses a dedicated app-owned
 // worker then schedules this receiver back with the ORIGINAL pinned
 // Cocos2dxHelper.runOnGLThread(Runnable) ABI. Result receipt only is bridged;
 // the Android installation bearer remains Java/KeyStore-private.
 const pendingCallbacks=new Map();
 let receiverClass=null,nextAsyncId=1;
 function asyncReceiverClass(){
  if(receiverClass)return receiverClass;
  const Runnable=Java.use('java.lang.Runnable');
  receiverClass=Java.registerClass({
   name:'org.cocos2dx.lib.SaomdR5ScoutAsyncReceiver',
   implements:[Runnable],
   fields:{scoutRequestId:'int'},
   methods:{
    run(){
     const id=Number(this.scoutRequestId.value);
     const request=pendingCallbacks.get(id);
     if(!request)return;
     pendingCallbacks.delete(id);
     if(request.action==='init')m8diag('scout-r4-java-preview-gl-callback-enter');
     try{
      const Gateway=Java.use('org.cocos2dx.lib.SaomdStandaloneScoutGateway');
      const json=String(Gateway.takeAsyncResult(id));
      if(json.length<2||json.length>4*1024*1024)
       throw Error('Invalid bounded async Scout gateway reply');
      const raw=JSON.parse(json);
      if(raw.scope==='r5-scout-async-unavailable')
       throw Error('Restricted Scout worker unavailable; pending journal not retried');
      let verified;
      if(request.action==='init'){
       verified=validateInGameScoutPreview(pendingCatalogInput(raw),masters);
       current=null;accountId=null;publicCode=null;
       currentOriginalEpoch=null;authenticatedPreviewOwner=null;
       accountId=raw.ownedProfile.player.id;
       publicCode=raw.ownedProfile.player.player_code;
       const original=verifiedOriginalFor(raw.ownedProfile);
       if(original){
        currentOriginalEpoch=original.epoch;
        authenticatedPreviewOwner=raw.ownedProfile;
       }
       current=verified;seen++;
       verified=Object.freeze({...verified,originalV05aDrawReady:!!original});
       m8diag('scout-r4-java-preview-verified');
      }else if(request.action==='draw'){
       if(raw.before?.player?.id!==request.accountId||
          raw.before?.player?.player_code!==request.publicCode)
        throw Error('Original registered account changed while Scout HTTPS pending');
       const fresh=verifiedOriginalFor(raw.after);
       if(raw.originalVerifierRefreshAttempted!==true||
          !fresh||fresh.epoch<=request.originalEpoch)
        throw Error('Charged Scout pending without fresh original verifier; no native delivery');
       currentOriginalEpoch=fresh.epoch;
       authenticatedPreviewOwner=raw.after;
       verified=reconcileInGameScoutDraw(raw,request.count,request.preview,masters);
      }else{
       if(raw.scope!=='r5-scout-native-ack-result'||
          raw.acknowledged!==true||raw.requestKey!==request.requestKey)
        throw Error('Original native Scout ACK not confirmed');
       verified=true;
      }
      request.done(null,verified);
     }catch(_){
      if(request.action==='init')m8diag('scout-r4-java-preview-incomplete');
      try{request.done(Error('Restricted Scout operation incomplete; no automatic re-charge/native event'),null);}
      catch(_){}
     }
    }
   }
  });
  return receiverClass;
 }
 function primeReadiness(){
  let proofEpoch=0;
  try{
   proofEpoch=jniAuthenticatedOwnedProofEpoch();
   if(proofEpoch<=0){
    proofEpoch=jniRestoreCachedOwnedProofEpoch();
    if(proofEpoch>0){
     lastAuthenticatedOwnedProofEpoch=proofEpoch;
     m8diag('scout-r53-cached-owned-proof-restored');
    }
   }else lastAuthenticatedOwnedProofEpoch=proofEpoch;
  }catch(_){m8diag('scout-r53-cached-owned-proof-restore-unavailable');}
  try{
   const verifierStarted=jniRefreshOriginalVerifierAsync();
   m8diag(verifierStarted?'scout-r53-town-verifier-prime-started':
    'scout-r53-town-verifier-prime-already-running');
  }catch(_){m8diag('scout-r53-town-verifier-prime-unavailable');}
  try{
   const refreshStarted=jniRefreshPreviewCache();
   m8diag(refreshStarted?'scout-r53-town-cache-prime-started':
    'scout-r53-town-cache-prime-already-running');
  }catch(_){m8diag('scout-r53-town-cache-prime-unavailable');}
  return proofEpoch>0;
 }
  function requestAsync(action,data,done){
  if(typeof done!=='function'||!['init','draw'].includes(action)||
     pendingCallbacks.size!==0)
   throw Error('Exactly one pending in-game Scout worker operation allowed');
  if(nextAsyncId>=2147483647)throw Error('Scout callback sequence exhausted');
  const id=nextAsyncId++;

  let javaAvailable=false;
  try{javaAvailable=Java.available===true;}catch(_){javaAvailable=false;}
  const selected=action==='draw'?selectedQuote(data):null;

  // R4.3 real-device proof: this exact original Scout/Cocos thread has a
  // valid JNIEnv and can FindClass the app's gateway even though the bundled
  // Frida Java bridge reports Java.available=false. R4.4 therefore performs
  // ONLY a fast cached-preview JNI read on this GL thread; HTTPS remains on
  // the Java cache worker and the installation bearer never enters GumJS.
  if(action==='init'&&!javaAvailable){
   m8diag('scout-r44-jni-cache-path-enter');
   let directAuthenticatedProofEpoch=0;
   try{
    try{
     jniR5DrawMethodsReady();
     m8diag('scout-r5-jni-draw-methods-ready');
     try{
      directAuthenticatedProofEpoch=jniAuthenticatedOwnedProofEpoch();
      if(directAuthenticatedProofEpoch<=0){
       try{
        directAuthenticatedProofEpoch=jniRestoreCachedOwnedProofEpoch();
        if(directAuthenticatedProofEpoch>0)
         m8diag('scout-r53-cached-owned-proof-restored-on-first-open');
       }catch(_){m8diag('scout-r53-cached-owned-proof-restore-unavailable');}
      }
      lastAuthenticatedOwnedProofEpoch=directAuthenticatedProofEpoch;
      m8diag(directAuthenticatedProofEpoch>0?'scout-r5-authenticated-owned-proof-epoch-observed':
       'scout-r5-authenticated-owned-proof-epoch-zero');
     }catch(_){m8diag('scout-r5-authenticated-owned-proof-epoch-unavailable');}
     try{
      const verifierStarted=jniRefreshOriginalVerifierAsync();
      m8diag(verifierStarted?'scout-r5-original-verifier-probe-started':
       'scout-r5-original-verifier-probe-already-running');
     }catch(_){m8diag('scout-r5-original-verifier-probe-unavailable');}
    }catch(_){
     m8diag('scout-r5-jni-draw-methods-unavailable');
    }
    const cached=jniCachedPreview();
    m8diag(cached===null?'scout-r44-cache-miss':'scout-r44-cache-hit');
    try{
     const refreshStarted=jniRefreshPreviewCache();
     m8diag(refreshStarted?
      'scout-r44-cache-refresh-started':
      'scout-r44-cache-refresh-already-running');
    }catch(_){
     m8diag('scout-r44-cache-refresh-unavailable');
    }
    let firstOpenCached=cached;
    if(firstOpenCached===null){
     try{
      firstOpenCached=jniAwaitCachedPreview(1500);
      m8diag(firstOpenCached===null?
       'scout-r53-first-open-bounded-wait-miss':
       'scout-r53-first-open-bounded-wait-hit');
     }catch(_){m8diag('scout-r53-first-open-bounded-wait-unavailable');}
    }
    if(firstOpenCached===null){
     done(Error('Read-only Scout preview cache still not ready'),null);
     return id;
    }
    const rawCached=JSON.parse(firstOpenCached);
    if(rawCached&&rawCached.pendingDrawRequiresReconciliation===true){
     m8diag('scout-r5-pending-recovery-detected');
     const recoveryPreview=validateInGameScoutPreview(
      {...rawCached,pendingDrawRequiresReconciliation:false},masters);
     let recoveryPhase='journal',recoveryCompleted=false;
     try{
     const rawRecovery=JSON.parse(jniPendingRecovery());
     recoveryPhase='envelope';
     const count=rawRecovery&&rawRecovery.draw&&Array.isArray(rawRecovery.draw.results)?rawRecovery.draw.results.length:0;
     if(![1,11].includes(count)||
        rawRecovery.replayedIntent!==true||
        rawRecovery.nativeDeliveryAttempted!==true||
        !Number.isInteger(rawRecovery.authenticatedOwnedProofEpoch)||
        rawRecovery.authenticatedOwnedProofEpoch<=0)
      throw Error('Pending Scout recovery envelope invalid');
     recoveryPhase='receipt';
     const reconciled=reconcileInGameScoutDraw(
      rawRecovery,count,recoveryPreview,masters);
     recoveryPhase='native-plan';
     const plan=prepareR5ScoutNativeDelivery(reconciled);
     lastAuthenticatedOwnedProofEpoch=
      rawRecovery.authenticatedOwnedProofEpoch;
     if(sameProcessPresentationKeys.has(plan.requestKey)){
      try{
       const arm=globalThis.SAOMDR5ScoutRecoveryPresentationArm;
       const rearmed=typeof arm==='function'&&arm(plan)===true;
       m8diag(rearmed?
        'scout-r5-post-ack-presentation-rearmed-from-same-process-recovery':
        'scout-r5-post-ack-presentation-rearm-unavailable');
      }catch(_){
       m8diag('scout-r5-post-ack-presentation-rearm-failed');
      }
     }
     recoveryPhase='native-hydration';
     beginNativeRecovery(plan,rawRecovery.authenticatedOwnedProofEpoch,data?.scoutApi||null);
     recoveryCompleted=pendingNativeRecovery===null;
     m8diag('scout-r5-pending-recovery-ready-for-native-hydration');
     }catch(error){
      m8diag('scout-pending-recovery-blocked-at-'+recoveryPhase);
      const reasons=[['account/party/receipt/wallet changed during Scout','receipt-snapshot-mismatch'],
       ['unowned/newness/duplicate result differs from full backend','receipt-result-mismatch'],
       ['Native owned recovery hydrator unavailable','hydrator-unavailable'],
       ['Native owned recovery plan rejected','hydrator-rejected']];
      for(const [message,category] of reasons)if(String(error?.message).includes(message))
       m8diag('scout-pending-recovery-reason-'+category);
      m8diag('scout-pending-journal-retained-catalog-readable');
     }
     const recovered=catalogAfterScoutRecovery(rawCached,recoveryCompleted,lastAuthenticatedOwnedProofEpoch);
     if(recovered){
      const visible=acceptPreview(recovered,lastAuthenticatedOwnedProofEpoch);
      m8diag('scout-recovery-current-menu-ready');
      done(null,visible);return id;
     }
     const visible=acceptPreview(pendingCatalogInput(rawCached),directAuthenticatedProofEpoch);
     m8diag('scout-pending-full-catalog-readonly');
     done(null,Object.freeze({...visible,originalV05aDrawReady:false,
      pendingDrawRequiresReconciliation:true}));
     return id;
    }
    const verified=acceptPreview(rawCached,directAuthenticatedProofEpoch);
    m8diag(directAuthenticatedProofEpoch>0?
      'scout-r5-direct-jni-preview-draw-ready':
      'scout-r5-direct-jni-preview-readonly');
    m8diag('scout-r44-cached-preview-verified');
    done(null,verified);
    return id;
   }catch(_){
    m8diag('scout-r44-jni-cache-read-failed');
    try{done(Error('Restricted cached Scout preview unavailable'),null);}catch(_){}
    return id;
   }
  }

  if(action==='draw'&&!javaAvailable){
   if(!current||current.drawsEnabled!==true||!selected||
      !data||data.bannerId!==BANNER||
      data.source!=='original-native-character-scout-confirmed'||
      ![1,11].includes(data.count)||
      !Number.isInteger(current.pilotMaxCount)||
      data.count>current.pilotMaxCount)
    throw Error('R5 direct-JNI pilot count exceeds the current confirmed Scout rollout');
   let initialProofEpoch;
   try{initialProofEpoch=jniAuthenticatedOwnedProofEpoch();}
   catch(_){throw Error('Authenticated owned proof unavailable; no Scout charge');}
   if(!Number.isInteger(initialProofEpoch)||initialProofEpoch<=0)
    throw Error('Authenticated owned proof must precede charging');
   lastAuthenticatedOwnedProofEpoch=initialProofEpoch;
   m8diag('scout-r5-jni-precharge-authenticated-proof-ready');
   m8diag(data.count===11?'scout-r5-jni-eleven-draw-enter':
    'scout-r5-jni-single-draw-enter');
   try{
    const raw=JSON.parse(jniConfirmedDraw(data.count,selected.catalogDigest));
    if(raw.before?.player?.id!==accountId||
       raw.before?.player?.player_code!==publicCode)
     throw Error('Original registered account changed during direct-JNI Scout');
    const postProofEpoch=jniAuthenticatedOwnedProofEpoch();
    if(raw.originalVerifierRefreshAttempted!==true||
       !Number.isInteger(raw.authenticatedOwnedProofEpoch)||
       raw.authenticatedOwnedProofEpoch<=initialProofEpoch||
       postProofEpoch!==raw.authenticatedOwnedProofEpoch)
     throw Error('Charged Scout pending without fresh authenticated post-draw proof');
    lastAuthenticatedOwnedProofEpoch=postProofEpoch;
    authenticatedPreviewOwner=raw.after;
    const verified=reconcileInGameScoutDraw(raw,data.count,current,masters);
    if(verified.replayed!==true)
     sameProcessPresentationKeys.add(verified.requestKey);
    m8diag('scout-r5-jni-postdraw-authenticated-proof-observed');
    m8diag(data.count===11?'scout-r5-jni-eleven-draw-response-verified':
     'scout-r5-jni-single-draw-response-verified');
    done(null,verified);
   }catch(_){
    m8diag(data.count===11?'scout-r5-jni-eleven-draw-incomplete':
     'scout-r5-jni-single-draw-incomplete');
    try{done(Error('R5 Scout pending/rejected; do not press Scout again'),null);}catch(_){}
   }
   return id;
  }

  let initial=null;
  if(action==='draw'){
   if(!current||current.drawsEnabled!==true||!selected||
      !data||data.bannerId!==BANNER||
      data.source!=='original-native-character-scout-confirmed'||
      ![1,11].includes(data.count))
    throw Error('No current enabled default Scout confirmation');
   initial=authenticatedPreviewOwner&&
      verifiedOriginalFor(authenticatedPreviewOwner);
   if(!initial||currentOriginalEpoch===null||
      initial.epoch!==currentOriginalEpoch)
    throw Error('Original same-account v0.5a verifier must precede charging');
  }
  const state={
   action,done,preview:current,
   originalEpoch:initial?initial.epoch:null,
   accountId,publicCode,count:action==='draw'?data.count:0,
   catalogDigest:selected?selected.catalogDigest:'',callback:null
  };
  pendingCallbacks.set(id,state);
  try{
   Java.perform(()=>{
    if(!pendingCallbacks.has(id))return;
    try{
     const Gateway=Java.use('org.cocos2dx.lib.SaomdStandaloneScoutGateway');
     const Helper=Java.use('org.cocos2dx.lib.Cocos2dxHelper');
     const context=Helper.getActivity();
     if(context===null||context===undefined)
      throw Error('Original Android Cocos activity unavailable');
     const Callback=asyncReceiverClass(),receiver=Callback.$new();
     receiver.scoutRequestId.value=id;state.callback=receiver;
     const allowed=Boolean(Gateway.submitAsync(context,id,
      action==='init'?'preview':'draw',state.count,
      action==='draw'?state.catalogDigest:'',receiver));
     if(!allowed)throw Error('Original Android Scout HTTPS worker busy');
    }catch(_){
     pendingCallbacks.delete(id);
     try{done(Error('Restricted Scout worker setup incomplete'),null);}catch(_){}
    }
   });
  }catch(_){
   pendingCallbacks.delete(id);
   throw Error('Original Android Scout Java callback unavailable');
  }
  return id;
 }
 function acknowledgeAfterOriginalNativeReadbackAsync(key,receipt,done){
  if(typeof done!=='function'||pendingCallbacks.size!==0||
     !receipt||receipt.scope!=='original-authenticated-native-owned-readback'||
     receipt.originalV05aVerifierPassed!==true||
     receipt.sameRegisteredAccount!==true||
     receipt.requestKey!==key||
     typeof receipt.drawId!=='string'||!receipt.drawId)
   throw Error('Verified original native Scout ACK receipt missing');
  if(nextAsyncId>=2147483647)throw Error('Scout callback sequence exhausted');
  const id=nextAsyncId++;
  let javaAvailable=false;
  try{javaAvailable=Java.available===true;}catch(_){javaAvailable=false;}
  if(!javaAvailable){
   m8diag('scout-r5-jni-native-readback-ack-enter');
   try{
    const accepted=jniAcknowledgeNativeReadback(key,JSON.stringify(receipt));
    m8diag(accepted?'scout-r5-jni-native-readback-acknowledged':
     'scout-r5-jni-native-readback-ack-rejected');
    done(null,accepted);
   }catch(_){
    m8diag('scout-r5-jni-native-readback-ack-incomplete');
    try{done(Error('R5 native readback ACK incomplete; journal retained'),null);}catch(_){}
   }
   return id;
  }
  try{
   Java.performNow(()=>{
    const Gateway=Java.use('org.cocos2dx.lib.SaomdStandaloneScoutGateway');
    const Helper=Java.use('org.cocos2dx.lib.Cocos2dxHelper');
    const context=Helper.getActivity();
    if(context===null||context===undefined)
     throw Error('Original Android Cocos activity unavailable');
    const Callback=asyncReceiverClass(),receiver=Callback.$new();
    receiver.scoutRequestId.value=id;
    const state={action:'ack',done,requestKey:key,callback:receiver};
    pendingCallbacks.set(id,state);
    let allowed=false;
    try{
     allowed=Boolean(Gateway.submitAckAsync(
      context,id,key,JSON.stringify(receipt),receiver));
    }catch(_){
     pendingCallbacks.delete(id);
     throw Error('Original Android Scout ACK worker scheduling failed');
    }
    if(!allowed){
     pendingCallbacks.delete(id);
     throw Error('Original Android Scout ACK worker busy; journal retained');
    }
   });
  }catch(_){
   pendingCallbacks.delete(id);
   throw Error('Original Android Scout ACK worker could not be scheduled safely');
  }
  return id;
 }
 function claimNativeDelivery(requestKey){
  if(typeof requestKey!=='string'||!/^scout_[A-Za-z0-9_-]{24,64}$/.test(requestKey))
   throw Error('Original native Scout request key invalid');
  // AtomicFile native-event marker is persisted BEFORE original C++ event.
  let javaAvailable=false;
  try{javaAvailable=Java.available===true;}catch(_){javaAvailable=false;}
  if(!javaAvailable){
   m8diag('scout-r5-jni-native-delivery-claim-enter');
   const accepted=jniClaimNativeDelivery(requestKey);
   m8diag(accepted?'scout-r5-jni-native-delivery-claimed':
    'scout-r5-jni-native-delivery-already-claimed');
   return accepted;
  }
  return String(javaCall('claimNativeDelivery',[requestKey]))==='true';
 }
 return Object.freeze({
  request,requestAsync,claimNativeDelivery,verifyOriginalResult,
  deferNativeRecoveryUntilMemberSelection,beginNativeRecovery,primeReadiness,
  primeReadOnlyCache(){
   try{
    const started=jniRefreshPreviewCache();
    m8diag(started?'scout-r44-cache-prime-started':
     'scout-r44-cache-prime-already-running');
    return started;
   }catch(_){
    m8diag('scout-r44-cache-prime-unavailable');
    return false;
   }
  },
  acknowledgeAfterOriginalNativeReadbackAsync,
  status(){return {registered:true,defaultBannerFirst:true,
   inGameCatalogRefresh:true,previewGeneration:seen,
   activeCatalogDigest:current?current.catalogDigest:null,
   activeCatalogDigests:current&&Array.isArray(current.quotes)?
    current.quotes.map(q=>q.catalogDigest):[],
   originalVerifierReady:currentOriginalEpoch!==null,
   asynchronousInGameGateway:true,pendingAsyncOperations:pendingCallbacks.size,
   bearerInGumJS:false,pcListenGatewayNeeded:false,
   authenticatedOwnedProofEpoch:lastAuthenticatedOwnedProofEpoch,
   pendingNativeRecovery:pendingNativeRecovery?
    pendingNativeRecovery.plan.requestKey:null,
   cachedOwnedRestoreAttempted};}
 });
})();
