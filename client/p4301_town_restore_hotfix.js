/* P4.30 original Town Hub restoration for exact SAOMD EU build555.
 *
 * Restores ONLY the proved original Town nodes/callsites:
 * - Mission quick button (feature 1)
 * - Diamond Shop quick button
 * - hides the temporary offline Town Announce base
 * - feeds active backend Scout promos into the ORIGINAL BannerWidget vector
 *   and routes their original banner image strings to P4.26 cache files.
 *
 * No overlay UI, no global release-gate override, no wallet/save/ownership
 * writes, and no Scout draw is submitted by this module.
 */
'use strict';
try{
 if(globalThis.SAOMDP429TownProbe&&typeof globalThis.SAOMDP429TownProbe.dispose==='function'){
  globalThis.SAOMDP429TownProbe.dispose();
 }
}catch(_){}
globalThis.SAOMDP4301TownRestore=(()=>{
 const TAG='SAOMD_TOWN_P4301';
 const LIB='libcocos2dcpp.so';
 const SIZE=40330480;
 const ROOT='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/';
 const RVAS=Object.freeze({
  releaseGate:0xdeffb4,
  restriction:0x105364c,
  bannerInitWidget:0xfd4d74,
  bannerMasterManager:0xba2194,
  bannerMasterLookup:0xc319b0,
  flatStringCopy:0xb2cb0c,
  stringAssign:0xb0dcfc,
  fileUtils:0x152d564,
  setVisible:0x17aeab0
 });
 const CALL=Object.freeze({
  shopInitialHide:0xfd389c,
  announceTownVisible:0xfd5120,
  townMissionGate:0xfd5374,
  missionTownVisible:0xfd547c,
  shopAvailability:0xfd4e70,
  menuShopGate:0x12397e0,
  menuMissionGate:0x1239858,
  menuMissionFollowupGate:0x1239944,
  bannerMasterLookup:0xfd6ccc
 });
 const STRING_RETURNS=new Set([0xfd6d2c,0xfd7068,0xfd716c]);
 const PINS=Object.freeze([
   [0xfd3898,0xd63f0100],[0xfd511c,0xd63f0100],
  [0xfd5370,0x97f86b11],[0xfd5478,0xd63f0100],
  [0x12397dc,0x97eed9f6],[0x1239854,0x97eed9d8],
  [0x1239940,0x97eed99d],[0xfd4e6c,0x9401f9f8],
  [0x105364c,0x2a1f03e0],[0xfd4d74,0x6db923e9],
  [0xc319b0,0xa9be4ff4],[0xb2cb0c,0xa9ba6ffc],
  [0xfd6cc8,0x97f16b3a],[0xfd6d28,0x97ed5779],
  [0xfd7064,0x97ed56aa],[0xfd7168,0x97ed5669],
  [0xba2194,0xa9bd57f6],[0xb0dcfc,0xa9bd57f6],
  [0x152d564,0xa9be4ff4]
 ]);
 let armed=false,failed=false,timer=null,ticks=0;
 const listeners=[],retained=[];
 const pathByMaster=new Map(),activeMasterByThread=new Map();
 let fake=null,lastPromoSignature='';
 function log(event,fields={}){
  const safe={event,build:555,scoped:true};
  for(const k of ['featureId','previous','value','count','masterBannerId',
                   'sourceTargetId','returnRva','manifestRevision']){
   const v=fields[k];
   if(Number.isSafeInteger(v))safe[k]=v;
  }
  if(typeof fields.reason==='string'&&fields.reason.length<96)safe.reason=fields.reason;
  try{
   const fn=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   fn(4,Memory.allocUtf8String(TAG),
      Memory.allocUtf8String(JSON.stringify(safe)));
  }catch(_){try{console.log(TAG+' '+JSON.stringify(safe));}catch(__){}}
 }
 function rva(mod,address){
  try{
   const d=address.sub(mod.base);
   if(d.compare(ptr(0))<0||d.compare(ptr(mod.size))>=0)return -1;
   return d.toUInt32();
  }catch(_){return -1;}
 }
 function guard(mod){
  if(!mod||mod.name!==LIB||mod.size!==SIZE)
   throw Error('exact build555 libcocos module mismatch');
  for(const [off,word] of PINS)
   if(mod.base.add(off).readU32()!==word)
    throw Error('P4.30 code pin mismatch at 0x'+off.toString(16));
 }
 function currentJni(){
  const getCreated=Module.getGlobalExportByName('JNI_GetCreatedJavaVMs');
  const outVm=Memory.alloc(Process.pointerSize),outCount=Memory.alloc(4);
  outVm.writePointer(ptr(0));outCount.writeU32(0);
  const fn=new NativeFunction(getCreated,'int',['pointer','int','pointer']);
  if(fn(outVm,1,outCount)!==0||outCount.readU32()<1)
   throw Error('JavaVM unavailable');
  const vm=outVm.readPointer();
  if(vm.isNull())throw Error('JavaVM null');
  const table=vm.readPointer(),getEnvPtr=table.add(Process.pointerSize*6).readPointer();
  if(getEnvPtr.isNull())throw Error('JNI GetEnv unavailable');
  const outEnv=Memory.alloc(Process.pointerSize);outEnv.writePointer(ptr(0));
  const getEnv=new NativeFunction(getEnvPtr,'int',['pointer','pointer','int']);
  if(getEnv(vm,outEnv,0x00010006)!==0)throw Error('Town thread not JVM attached');
  const env=outEnv.readPointer();
  if(env.isNull())throw Error('JNIEnv null');
  return {env,jni:env.readPointer()};
 }
 function jniFn(jni,index,ret,args){
  const p=jni.add(Process.pointerSize*index).readPointer();
  if(p.isNull())throw Error('JNI table entry missing');
  return new NativeFunction(p,ret,args);
 }
 function clearException(env,jni){
  const occurred=jniFn(jni,15,'pointer',['pointer']);
  const value=occurred(env);
  if(value.isNull())return false;
  jniFn(jni,17,'void',['pointer'])(env);
  return true;
 }
 function withGateway(fn){
  const {env,jni}=currentJni();
  const find=jniFn(jni,6,'pointer',['pointer','pointer']);
  const cls=find(env,Memory.allocUtf8String(
   'org/cocos2dx/lib/SaomdStandaloneScoutGateway'));
  if(cls.isNull()||clearException(env,jni))
   throw Error('Scout gateway class unavailable');
  try{return fn(env,jni,cls);}
  finally{try{jniFn(jni,23,'void',['pointer','pointer'])(env,cls);}catch(_){}}
 }
 function method(env,jni,cls,name,sig){
  const get=jniFn(jni,113,'pointer',['pointer','pointer','pointer','pointer']);
  const id=get(env,cls,Memory.allocUtf8String(name),Memory.allocUtf8String(sig));
  if(id.isNull()||clearException(env,jni))throw Error('JNI method missing '+name);
  return id;
 }
 function readJavaString(env,jni,value){
  if(value.isNull())return null;
  const get=jniFn(jni,169,'pointer',['pointer','pointer','pointer']);
  const release=jniFn(jni,170,'void',['pointer','pointer','pointer']);
  const chars=get(env,value,ptr(0));
  if(chars.isNull()||clearException(env,jni))return null;
  let result=null;
  try{result=chars.readUtf8String();}
  finally{
   release(env,value,chars);
   try{jniFn(jni,23,'void',['pointer','pointer'])(env,value);}catch(_){}
  }
  return result;
 }
 function refreshPreview(){
  return withGateway((env,jni,cls)=>{
   const id=method(env,jni,cls,'refreshPreviewCacheAsync','()Z');
   const call=jniFn(jni,117,'uchar',['pointer','pointer','pointer']);
   const ok=call(env,cls,id)!==0;
   if(clearException(env,jni))throw Error('preview refresh threw');
   return ok;
  });
 }
 function cachedPreview(waitMs=0){
  return withGateway((env,jni,cls)=>{
   let id,value;
   if(waitMs>0){
    id=method(env,jni,cls,'awaitCachedPreviewFromNative','(I)Ljava/lang/String;');
    const args=Memory.alloc(8);args.writeS32(waitMs);
    const call=jniFn(jni,116,'pointer',['pointer','pointer','pointer','pointer']);
    value=call(env,cls,id,args);
   }else{
    id=method(env,jni,cls,'cachedPreview','()Ljava/lang/String;');
    const call=jniFn(jni,114,'pointer',['pointer','pointer','pointer']);
    value=call(env,cls,id);
   }
   if(clearException(env,jni))throw Error('cached preview getter threw');
   return readJavaString(env,jni,value);
  });
 }
 function withString(text,callback){
  const bytes=Memory.allocUtf8String(text),value=Memory.alloc(24);
  value.writeByteArray(new Array(24).fill(0));
  value.writeU64((Math.ceil((text.length+1)/16)*16)|1);
  value.add(8).writeU64(text.length);
  value.add(16).writePointer(bytes);
  return callback(value);
 }
 function fileExists(mod,path){
  const files=new NativeFunction(mod.base.add(RVAS.fileUtils),'pointer',[])();
  if(files.isNull())return false;
  const fn=new NativeFunction(files.readPointer().add(0xe8).readPointer(),
   'bool',['pointer','pointer']);
  return withString(path,value=>Boolean(fn(files,value)));
 }
 function parsePromos(mod){
  try{
   let raw=cachedPreview(0);
   if(raw===null){
    try{refreshPreview();}catch(_){}
    raw=cachedPreview(1500);
   }
   if(typeof raw!=='string'||raw.length<20||raw.length>4*1024*1024)
    throw Error('authenticated cached catalog unavailable');
   const envelope=JSON.parse(raw),catalog=envelope&&envelope.catalog;
   if(!envelope||envelope.scope!=='r5-in-game-scout-preview'||
      !catalog||catalog.scope!=='registered-live-scout-catalog'||
      catalog.build!==555||!Array.isArray(catalog.banners))
    throw Error('cached catalog envelope invalid');
   const manager=new NativeFunction(mod.base.add(RVAS.bannerMasterManager),'pointer',[])();
   if(manager.isNull())throw Error('banner master manager unavailable');
   const lookup=new NativeFunction(mod.base.add(RVAS.bannerMasterLookup),
    'pointer',['pointer','uint']);
   const seen=new Set(),out=[];
   for(const entry of catalog.banners){
    const p=entry&&entry.townPromo;
    if(!p)continue;
    const master=p.masterBannerId,source=p.sourceTargetId,rev=p.manifestRevision;
    if(!Number.isSafeInteger(master)||master<1||master>0x7fffffff||
       !Number.isSafeInteger(source)||source<1||source>0x7fffffff||
       !Number.isSafeInteger(rev)||rev<1||
       p.actionKind!=='scout'||typeof p.cachePath!=='string'||
       !/^banner-preview\/[A-Za-z0-9_.-]+\.png$/.test(p.cachePath)||
       seen.has(master))continue;
    const absolute=ROOT+p.cachePath;
    if(lookup(manager,master).isNull()){
     log('town-promo-master-missing',{masterBannerId:master,sourceTargetId:source});
     continue;
    }
    if(!fileExists(mod,absolute)){
     log('town-promo-file-missing',{masterBannerId:master,sourceTargetId:source,
      manifestRevision:rev});
     continue;
    }
    seen.add(master);
    out.push({master,source,rev,path:absolute});
    if(out.length>=16)break;
   }
   return out;
  }catch(error){
   log('town-promo-catalog-unavailable',{reason:String(error.message||error)});
   return [];
  }
 }
 function makeVector(promos){
  const objects=[],array=Memory.alloc(promos.length*Process.pointerSize);
  for(let i=0;i<promos.length;i++){
   const object=Memory.alloc(0x80);
   object.writeByteArray(new Array(0x80).fill(0));
   object.writeU32(promos[i].master);
   array.add(i*Process.pointerSize).writePointer(object);
   objects.push(object);
  }
  const vector=Memory.alloc(24);
  vector.writePointer(array);
  vector.add(8).writePointer(array.add(promos.length*Process.pointerSize));
  vector.add(16).writePointer(array.add(promos.length*Process.pointerSize));
  return {vector,array,objects,promos};
 }
 function refreshVector(mod){
  const promos=parsePromos(mod);
  const sig=promos.map(p=>p.master+':'+p.rev+':'+p.path).join('|');
  if(sig!==lastPromoSignature){
   pathByMaster.clear();
   for(const p of promos)pathByMaster.set(p.master,p.path);
   fake=promos.length?makeVector(promos):null;
   lastPromoSignature=sig;
   log('town-promo-vector-refreshed',{count:promos.length});
   for(const p of promos)log('town-promo-ready',{
    masterBannerId:p.master,sourceTargetId:p.source,manifestRevision:p.rev});
  }
  return fake;
 }
 function install(mod){
  const base=mod.base;
  const assign=new NativeFunction(base.add(RVAS.stringAssign),
   'pointer',['pointer','pointer']);

  // Exact release-gate callsites only. Never change this function globally.
  listeners.push(Interceptor.attach(base.add(RVAS.releaseGate),{
   onEnter(args){
    const feature=args[1].toInt32(),ret=rva(mod,this.returnAddress);
    this.force=(feature===1&&(ret===CALL.townMissionGate||
      ret===CALL.menuMissionGate||ret===CALL.menuMissionFollowupGate))||
      (feature===15&&ret===CALL.menuShopGate);
    this.feature=feature;this.ret=ret;
   },
   onLeave(value){
    if(!this.force)return;
    const previous=value.toInt32()&1;
    if(previous!==1)value.replace(1);
    log('town-feature-gate-restored',{
     featureId:this.feature,previous,value:1,returnRva:this.ret});
   }
  }));

  // The offline Diamond Shop branch reports unavailable here. Override only
  // this exact BannerWidget caller so its own original enabled path runs.
  listeners.push(Interceptor.attach(base.add(RVAS.restriction),{
   onEnter(){this.shop=rva(mod,this.returnAddress)===CALL.shopAvailability;},
   onLeave(value){
    if(!this.shop)return;
    const previous=value.toInt32()&1;
    if(previous!==0)value.replace(0);
    log('town-shop-availability-restored',{previous,value:0,
     returnRva:CALL.shopAvailability});
   }
  }));

  // Exact original setVisible calls only.
  listeners.push(Interceptor.attach(base.add(RVAS.setVisible),{
   onEnter(args){
    const ret=rva(mod,this.returnAddress);
    if(ret===CALL.shopInitialHide){
     const previous=args[1].toInt32()&1;
     args[1]=ptr(1);
     log('town-shop-node-restored',{previous,value:1,returnRva:ret});
    }else if(ret===CALL.announceTownVisible){
     const previous=args[1].toInt32()&1;
     args[1]=ptr(0);
     log('town-offline-announce-hidden',{previous,value:0,returnRva:ret});
    }else if(ret===CALL.missionTownVisible){
     const previous=args[1].toInt32()&1;
     args[1]=ptr(1);
     log('town-mission-node-restored',{previous,value:1,returnRva:ret});
    }
   }
  }));

  // Feed backend-selected entries only if the original Town vector is empty.
  listeners.push(Interceptor.attach(base.add(RVAS.bannerInitWidget),{
   onEnter(args){
    const position=args[2].toInt32();
    if(position!==1)return;
    try{
     const input=args[1],begin=input.readPointer(),end=input.add(8).readPointer();
     const delta=end.sub(begin).toInt32();
     const count=delta>=0&&delta%Process.pointerSize===0?
      delta/Process.pointerSize:-1;
     if(count!==0){
      log('town-promo-original-vector-preserved',{count});
      return;
     }
     const state=refreshVector(mod);
     if(!state||state.promos.length===0){
      log('town-promo-no-ready-items',{count:0});
      return;
     }
     args[1]=state.vector;
     log('town-promo-original-vector-injected',{count:state.promos.length});
    }catch(error){
     log('town-promo-vector-injection-failed',{reason:String(error.message||error)});
    }
   }
  }));

  // Remember the master ID for each original BannerWidget page iteration.
  listeners.push(Interceptor.attach(base.add(RVAS.bannerMasterLookup),{
   onEnter(args){
    if(rva(mod,this.returnAddress)!==CALL.bannerMasterLookup)return;
    const id=args[1].toUInt32();
    if(pathByMaster.has(id))activeMasterByThread.set(this.threadId,id);
    else activeMasterByThread.delete(this.threadId);
   }
  }));

  // Replace ONLY BannerWidget's copies of the static banner.image string.
  // All other master-data reads remain untouched.
  listeners.push(Interceptor.attach(base.add(RVAS.flatStringCopy),{
   onEnter(){
    const ret=rva(mod,this.returnAddress),id=activeMasterByThread.get(this.threadId);
    if(!STRING_RETURNS.has(ret)||!id||!pathByMaster.has(id))return;
    this.target=this.context.x8;
    this.path=pathByMaster.get(id);
    this.id=id;this.ret=ret;
   },
   onLeave(){
    if(!this.path||!this.target||this.target.isNull())return;
    try{
     withString(this.path,value=>assign(this.target,value));
     log('town-promo-image-routed',{masterBannerId:this.id,returnRva:this.ret});
    }catch(error){
     log('town-promo-image-route-failed',{masterBannerId:this.id,
      returnRva:this.ret,reason:String(error.message||error)});
    }
   }
  }));

  armed=true;
  log('town-restore-armed');
  return true;
 }
 function arm(){
  if(armed||failed)return armed;
  let mod=null;
  try{mod=Process.findModuleByName(LIB);}catch(_){}
  if(!mod)return false;
  try{
   guard(mod);
   return install(mod);
  }catch(error){
   failed=true;
   log('town-restore-arm-failed',{reason:String(error.message||error)});
   for(const l of listeners.splice(0)){try{l.detach();}catch(_){}}
   return false;
  }
 }
 function start(){
  if(armed||failed||timer)return;
  if(arm())return;
  timer=setInterval(()=>{
   ticks++;
   if(arm()||failed||ticks>=480){
    try{clearInterval(timer);}catch(_){}
    timer=null;
    if(!armed&&!failed)log('town-restore-module-timeout');
   }
  },250);
 }
 function dispose(){
  if(timer){try{clearInterval(timer);}catch(_){}timer=null;}
  for(const l of listeners.splice(0)){try{l.detach();}catch(_){}}
  pathByMaster.clear();activeMasterByThread.clear();
  fake=null;armed=false;
 }
 return Object.freeze({start,arm,dispose,status:()=>Object.freeze({
  armed,failed,scoped:true,ticks,promoCount:pathByMaster.size
 })});
})();
try{
 const p=globalThis.SAOMDP429TownProbe;
 if(p&&typeof p.status==='function'&&p.status().armed===true)
  throw Error('P4.29 probe still armed after dispose');
 globalThis.SAOMDP4301TownRestore.start();
}catch(error){
 try{
  const fn=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
   'int',['int','pointer','pointer']);
  fn(6,Memory.allocUtf8String('SAOMD_TOWN_P4301'),
     Memory.allocUtf8String(JSON.stringify({event:'town-hotfix-bootstrap-failed',
       build:555,reason:String(error.message||error).slice(0,96)})));
 }catch(_){}
}
