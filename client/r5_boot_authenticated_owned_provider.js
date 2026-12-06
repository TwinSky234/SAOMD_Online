/* P4.3: app-local cached-authenticated owned roster provider for the ORIGINAL
 * build555 DummyDriver bootstrap.
 *
 * No HTTPS, credential, wallet, draw or save write occurs here. Java's existing
 * P4.2 cachedOwnedProfileFromNative() performs the same-account/noBackup cache
 * validation. This bridge only returns a bounded master/local plan to the
 * already-pinned native boot filter.
 */
'use strict';
globalThis.SAOMDR5BootOwnedProfileProvider=(()=>{
 const SCOPE='registered-owned-profile',PLAN='r5-authenticated-original-boot-plan-v1';
 let cached=null,attempted=false;
 function jniFn(jni,index,ret,args){
  const p=jni.add(Process.pointerSize*index).readPointer();
  if(p.isNull())throw Error('JNI table entry missing');
  return new NativeFunction(p,ret,args);
 }
 function clearException(env,jni){
  const pending=jniFn(jni,15,'pointer',['pointer'])(env);
  if(pending.isNull())return false;
  jniFn(jni,17,'void',['pointer'])(env);return true;
 }
 function readString(env,jni,value){
  if(value.isNull())throw Error('cached owned JNI returned null');
  const get=jniFn(jni,169,'pointer',['pointer','pointer','pointer']);
  const release=jniFn(jni,170,'void',['pointer','pointer','pointer']);
  const chars=get(env,value,ptr(0));
  if(chars.isNull()||clearException(env,jni))throw Error('cached owned UTF unavailable');
  let out;
  try{out=chars.readUtf8String();}
  finally{
   release(env,value,chars);
   try{jniFn(jni,23,'void',['pointer','pointer'])(env,value);}catch(_){}
  }
  if(typeof out!=='string'||out.length<2||out.length>4*1024*1024)
   throw Error('cached owned JSON bounds rejected');
  return out;
 }
 function profileJson(){
  const getCreated=Module.getGlobalExportByName('JNI_GetCreatedJavaVMs');
  const outVm=Memory.alloc(Process.pointerSize),outCount=Memory.alloc(4);
  outVm.writePointer(ptr(0));outCount.writeU32(0);
  const rc=new NativeFunction(getCreated,'int',['pointer','int','pointer'])(
   outVm,1,outCount);
  const vm=outVm.readPointer();
  if(rc!==0||outCount.readU32()<1||vm.isNull())throw Error('JavaVM unavailable');
  const table=vm.readPointer(),getEnvPtr=table.add(Process.pointerSize*6).readPointer();
  if(getEnvPtr.isNull())throw Error('JNI GetEnv unavailable');
  const outEnv=Memory.alloc(Process.pointerSize);outEnv.writePointer(ptr(0));
  const getEnv=new NativeFunction(getEnvPtr,'int',['pointer','pointer','int']);
  if(getEnv(vm,outEnv,0x00010006)!==0)throw Error('boot thread not JVM-attached');
  const env=outEnv.readPointer();if(env.isNull())throw Error('JNIEnv unavailable');
  const jni=env.readPointer(),find=jniFn(jni,6,'pointer',['pointer','pointer']);
  const clazz=find(env,Memory.allocUtf8String(
   'org/cocos2dx/lib/SaomdStandaloneScoutGateway'));
  if(clazz.isNull()||clearException(env,jni))throw Error('Scout gateway class unavailable');
  try{
   const getId=jniFn(jni,113,'pointer',['pointer','pointer','pointer','pointer']);
   const id=getId(env,clazz,Memory.allocUtf8String('cachedOwnedProfileFromNative'),
    Memory.allocUtf8String('()Ljava/lang/String;'));
   if(id.isNull()||clearException(env,jni))throw Error('cached owned method unavailable');
   const call=jniFn(jni,116,'pointer',['pointer','pointer','pointer','pointer']);
   const value=call(env,clazz,id,ptr(0));
   if(clearException(env,jni))throw Error('cached owned method threw');
   return readString(env,jni,value);
  }finally{
   try{jniFn(jni,23,'void',['pointer','pointer'])(env,clazz);}catch(_){}
  }
 }
 function build(){
  const envelope=JSON.parse(profileJson());
  if(!envelope||envelope.cached!==true||!envelope.ownedProfile)
   throw Error('authenticated owned cache absent');
  const p=envelope.ownedProfile;
  if(p.scope!==SCOPE||p.version!==1||p.build!==555||p.complete!==true||
     !p.player||typeof p.player.id!=='string'||
     typeof p.player.player_code!=='string'||
     !Array.isArray(p.inventory)||p.inventory.length<1||p.inventory.length>4096)
   throw Error('authenticated owned cache invalid');
  const masters=new Set(),backend=new Set(),raw=[];
  for(const row of p.inventory){
   if(!row||!Number.isSafeInteger(row.character_id)||row.character_id<1||
      !Number.isSafeInteger(row.backend_owned_id)||row.backend_owned_id<1||
      row.backend_owned_id>0x7fffffff||masters.has(row.character_id)||
      backend.has(row.backend_owned_id))
    throw Error('authenticated owned identity invalid');
   masters.add(row.character_id);backend.add(row.backend_owned_id);
   raw.push({masterId:row.character_id,backendOwnedId:row.backend_owned_id});
  }
  if(!masters.has(11001))throw Error('starter missing from authenticated cache');
  // Native local-owned IDs are a compact game-local namespace, NEVER a
  // Supabase/backend identity.  Kirito is fixed at 1.  Every other currently
  // owned character is ordered by immutable acquisition/backend-owned ID and
  // assigned 2..N.  Inventory JSON reorder therefore cannot change IDs, and
  // later normal acquisitions append without renumbering existing owners.
  const nonStarter=raw.filter(x=>x.masterId!==11001)
   .sort((a,b)=>a.backendOwnedId-b.backendOwnedId);
  const localByMaster=new Map([[11001,1]]);
  nonStarter.forEach((row,i)=>localByMaster.set(row.masterId,i+2));
  const rows=raw.map(row=>({
   ...row,localId:localByMaster.get(row.masterId)
  }));
  const locals=new Set();
  for(const row of rows){
   if(!Number.isSafeInteger(row.localId)||row.localId<1||
      row.localId>4096||locals.has(row.localId))
    throw Error('boot local identity collision');
   locals.add(row.localId);
  }
  const frozenRows=Object.freeze(rows.map(Object.freeze));
  const registry=globalThis.SAOMDR5CompactNativeRegistry;
  if(registry&&typeof registry.publish==='function')
   registry.publish(frozenRows,'authenticated-boot-cache');
  return Object.freeze({scope:PLAN,build:555,complete:true,
   compatibilityMode:'compact-native-local-id-v1',
   entries:frozenRows});
 }
 function current(){
  if(cached)return cached;
  if(attempted)return null;
  attempted=true;
  try{cached=build();return cached;}
  catch(_){return null;}
 }
 return Object.freeze({current,status(){return {
  attempted,ready:!!cached,count:cached?cached.entries.length:0,
  compatibilityMode:cached?cached.compatibilityMode:null
 };}});
})();
