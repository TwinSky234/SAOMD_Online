/*
 * P4.36 registered MAIN STORY bridge for original SAOMD EU build555.
 *
 * Backend is authoritative for SAO/ALO/GGO progression:
 * - original cleared-quest callback receives ONLY backend-cleared quest IDs;
 * - original quest_appearance.required_cleared_quest then controls which node
 *   becomes available next and which previous nodes display CLEARED;
 * - Mission release ID 1 follows backend missionUnlocked (Quest 2-1 cleared);
 * - genuine battle clears and original quest/save-story calls are journaled by
 *   the Java gateway and POSTed idempotently to the registered backend.
 *
 * No direct LocalStorage access. No wallet/ownership/Scout/roster mutation.
 */
'use strict';
(()=>{
 const TAG=Memory.allocUtf8String('SAOMD_P436');
 const GATEWAY='org/cocos2dx/lib/SaomdStandaloneScoutGateway';
 const MAIN_MIN=1001001,MAIN_MAX=1044004,MAX_MAIN_QUESTS=300;
 const MAX_SUCCESS_WINDOW_MS=30000;
 const EXPECTED=Object.freeze([
  [0xd6bdc8,'fc6fbaa9fa6701a9f85f02a9f65703a9'],
  [0xd636ec,'dab32a94e803583968000036e00b43f9'],
  [0xd6dd50,'e103002ae00316aa508a2a94e8035439'],
  [0xdd4778,'f44fbea9fd7b01a9fd430091ff8301d1'],
  [0xdd48a4,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xdeffb4,'f44fbea9fd7b01a9fd430091f303012a'],
  [0xe28630,'fa67bba9f85f01a9f65702a9f44f03a9'],
  [0xdf3174,'fc6fbba9f85f01a9f65702a9f44f03a9']
 ]);
 const hooks=[],threadState=new Map();
 let logger=null,installed=false;
 let snapshotCache=null,snapshotAt=0;

 function log(event,detail={}){
  try{
   if(logger===null)logger=new NativeFunction(
    Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   logger(4,TAG,Memory.allocUtf8String(JSON.stringify({
    event,build:555,scope:'p436-registered-main-story',
    backendAuthoritative:true,directLocalStorage:false,
    walletModified:false,ownershipModified:false,scoutModified:false,
    rosterModified:false,...detail
   })));
  }catch(_){}
 }
 function hex(bytes){
  if(bytes===null)return '';
  const a=new Uint8Array(bytes),out=[];
  for(const v of a)out.push(v.toString(16).padStart(2,'0'));
  return out.join('');
 }
 function rel(base,address){
  try{return address.sub(base).toString();}catch(_){return 'unknown';}
 }
 function tid(){try{return Process.getCurrentThreadId();}catch(_){return 0;}}
 function stateFor(t){
  let s=threadState.get(t);
  if(!s){
   s={seq:0,lastStageId:null,saveSeen:false,saveAt:0,postSaveClear1:false};
   threadState.set(t,s);
  }
  return s;
 }
 function reset(s){
  s.seq++;s.lastStageId=null;s.saveSeen=false;s.saveAt=0;s.postSaveClear1=false;
 }
 function verify(base){
  const mismatches=[];
  for(const [off,want] of EXPECTED){
   const got=hex(base.add(off).readByteArray(want.length/2));
   if(got!==want)mismatches.push({offset:'0x'+off.toString(16),expected:want,actual:got});
  }
  const p433=[
   [0x1239854,'d8d9ee97','missionGate1'],
   [0x1239858,'f5030032','p433MissionCapture'],
   [0x1239940,'9dd9ee97','missionGate2'],
   [0xfd5380,'1f2003d5','missionVisible'],
   [0xfd5110,'e1031f2a','announceHidden']
  ];
  for(const [off,want,label] of p433){
   const got=hex(base.add(off).readByteArray(4));
   if(got!==want)mismatches.push({label,offset:'0x'+off.toString(16),expected:want,actual:got});
  }
  if(mismatches.length){log('fingerprint-rejected',{mismatches});return false;}
  return true;
 }
 function attach(base,off,callbacks){hooks.push(Interceptor.attach(base.add(off),callbacks));}

 function jniFn(jni,index,ret,args){
  const p=jni.add(Process.pointerSize*index).readPointer();
  if(p.isNull())throw Error('JNI table entry missing '+index);
  return new NativeFunction(p,ret,args);
 }
 function clearException(env,jni){
  const pending=jniFn(jni,15,'pointer',['pointer'])(env);
  if(pending.isNull())return false;
  jniFn(jni,17,'void',['pointer'])(env);
  return true;
 }
 function withEnv(callback){
  const getCreated=Module.getGlobalExportByName('JNI_GetCreatedJavaVMs');
  const outVm=Memory.alloc(Process.pointerSize),outCount=Memory.alloc(4);
  outVm.writePointer(ptr(0));outCount.writeU32(0);
  const rc=new NativeFunction(getCreated,'int',['pointer','int','pointer'])(outVm,1,outCount);
  const vm=outVm.readPointer();
  if(rc!==0||outCount.readU32()<1||vm.isNull())throw Error('JavaVM unavailable');
  const table=vm.readPointer();
  const getEnvPtr=table.add(Process.pointerSize*6).readPointer();
  const attachPtr=table.add(Process.pointerSize*4).readPointer();
  const detachPtr=table.add(Process.pointerSize*5).readPointer();
  const outEnv=Memory.alloc(Process.pointerSize);outEnv.writePointer(ptr(0));
  const getEnv=new NativeFunction(getEnvPtr,'int',['pointer','pointer','int']);
  let attached=false;
  let erc=getEnv(vm,outEnv,0x00010006);
  if(erc!==0){
   const attachCurrent=new NativeFunction(attachPtr,'int',['pointer','pointer','pointer']);
   if(attachCurrent(vm,outEnv,ptr(0))!==0)throw Error('JNI attach failed');
   attached=true;
  }
  const env=outEnv.readPointer();
  if(env.isNull())throw Error('JNIEnv unavailable');
  const jni=env.readPointer();
  try{return callback(env,jni);}
  finally{
   if(attached){
    try{new NativeFunction(detachPtr,'int',['pointer'])(vm);}catch(_){}
   }
  }
 }
 function gatewayClass(env,jni){
  const find=jniFn(jni,6,'pointer',['pointer','pointer']);
  const deleteLocal=jniFn(jni,23,'void',['pointer','pointer']);
  let clazz=find(env,Memory.allocUtf8String(GATEWAY));
  const directThrew=clearException(env,jni);
  if(!clazz.isNull()&&!directThrew)return clazz;
  if(!clazz.isNull()){try{deleteLocal(env,clazz);}catch(_){}}

  // Native-attached workers may resolve FindClass through the bootstrap
  // loader. Fall back to the application's own ClassLoader without exposing
  // credentials or relying on Frida's Java bridge.
  let activity=null,app=null,appClass=null,loader=null,loaderClass=null,name=null;
  try{
   activity=find(env,Memory.allocUtf8String('android/app/ActivityThread'));
   if(activity.isNull()||clearException(env,jni))
    throw Error('ActivityThread unavailable');

   const getStaticId=jniFn(jni,113,'pointer',
    ['pointer','pointer','pointer','pointer']);
   const callStaticObjectA=jniFn(jni,116,'pointer',
    ['pointer','pointer','pointer','pointer']);
   const currentApp=getStaticId(env,activity,
    Memory.allocUtf8String('currentApplication'),
    Memory.allocUtf8String('()Landroid/app/Application;'));
   if(currentApp.isNull()||clearException(env,jni))
    throw Error('currentApplication unavailable');
   app=callStaticObjectA(env,activity,currentApp,ptr(0));
   if(app.isNull()||clearException(env,jni))
    throw Error('application unavailable');

   const getObjectClass=jniFn(jni,31,'pointer',['pointer','pointer']);
   const getMethodId=jniFn(jni,33,'pointer',
    ['pointer','pointer','pointer','pointer']);
   const callObjectA=jniFn(jni,36,'pointer',
    ['pointer','pointer','pointer','pointer']);
   appClass=getObjectClass(env,app);
   if(appClass.isNull()||clearException(env,jni))
    throw Error('application class unavailable');
   const getClassLoader=getMethodId(env,appClass,
    Memory.allocUtf8String('getClassLoader'),
    Memory.allocUtf8String('()Ljava/lang/ClassLoader;'));
   if(getClassLoader.isNull()||clearException(env,jni))
    throw Error('getClassLoader unavailable');
   loader=callObjectA(env,app,getClassLoader,ptr(0));
   if(loader.isNull()||clearException(env,jni))
    throw Error('application ClassLoader unavailable');

   loaderClass=getObjectClass(env,loader);
   if(loaderClass.isNull()||clearException(env,jni))
    throw Error('ClassLoader class unavailable');
   const loadClass=getMethodId(env,loaderClass,
    Memory.allocUtf8String('loadClass'),
    Memory.allocUtf8String('(Ljava/lang/String;)Ljava/lang/Class;'));
   if(loadClass.isNull()||clearException(env,jni))
    throw Error('ClassLoader.loadClass unavailable');

   const newStringUtf=jniFn(jni,167,'pointer',['pointer','pointer']);
   name=newStringUtf(env,Memory.allocUtf8String(
    'org.cocos2dx.lib.SaomdStandaloneScoutGateway'));
   if(name.isNull()||clearException(env,jni))
    throw Error('gateway class name unavailable');
   const callArgs=Memory.alloc(Process.pointerSize);
   callArgs.writePointer(name);
   clazz=callObjectA(env,loader,loadClass,callArgs);
   if(clazz.isNull()||clearException(env,jni))
    throw Error('story gateway class unavailable');
   return clazz;
  }finally{
   for(const ref of [name,loaderClass,loader,appClass,app,activity]){
    if(ref!==null&&!ref.isNull()){
     try{deleteLocal(env,ref);}catch(_){}
    }
   }
  }
 }
 function method(env,jni,clazz,name,sig){
  const getId=jniFn(jni,113,'pointer',['pointer','pointer','pointer','pointer']);
  const id=getId(env,clazz,Memory.allocUtf8String(name),Memory.allocUtf8String(sig));
  if(id.isNull()||clearException(env,jni))throw Error('story gateway method unavailable '+name);
  return id;
 }
 function readJString(env,jni,value){
  if(value.isNull())throw Error('story gateway returned null');
  const get=jniFn(jni,169,'pointer',['pointer','pointer','pointer']);
  const release=jniFn(jni,170,'void',['pointer','pointer','pointer']);
  const chars=get(env,value,ptr(0));
  if(chars.isNull()||clearException(env,jni))throw Error('story UTF unavailable');
  let out;
  try{out=chars.readUtf8String();}
  finally{
   release(env,value,chars);
   try{jniFn(jni,23,'void',['pointer','pointer'])(env,value);}catch(_){}
  }
  if(typeof out!=='string'||out.length<2||out.length>512*1024)
   throw Error('story JSON bounds rejected');
  return out;
 }
 function callObject(name,sig,argsPtr){
  return withEnv((env,jni)=>{
   const clazz=gatewayClass(env,jni);
   try{
    const id=method(env,jni,clazz,name,sig);
    const call=jniFn(jni,116,'pointer',['pointer','pointer','pointer','pointer']);
    const value=call(env,clazz,id,argsPtr||ptr(0));
    if(clearException(env,jni))throw Error(name+' threw');
    return readJString(env,jni,value);
   }finally{try{jniFn(jni,23,'void',['pointer','pointer'])(env,clazz);}catch(_){}}
  });
 }
 function callBoolean(name,sig,argsPtr){
  return withEnv((env,jni)=>{
   const clazz=gatewayClass(env,jni);
   try{
    const id=method(env,jni,clazz,name,sig);
    const call=jniFn(jni,119,'bool',['pointer','pointer','pointer','pointer']);
    const result=Boolean(call(env,clazz,id,argsPtr||ptr(0)));
    if(clearException(env,jni))throw Error(name+' threw');
    return result;
   }finally{try{jniFn(jni,23,'void',['pointer','pointer'])(env,clazz);}catch(_){}}
  });
 }
 function startSync(){
  try{return callBoolean('startStoryProgressSyncFromNative','()Z',ptr(0));}
  catch(_){return false;}
 }
 function validateIds(values,name){
  if(!Array.isArray(values)||values.length>MAX_MAIN_QUESTS)throw Error(name+' invalid');
  let last=0;const out=[];
  for(const raw of values){
   const id=Number(raw);
   if(!Number.isSafeInteger(id)||id<MAIN_MIN||id>MAIN_MAX||id<=last)
    throw Error(name+' ordering/id invalid');
   out.push(id);last=id;
  }
  return Object.freeze(out);
 }
 function parseEnvelope(raw){
  const envelope=JSON.parse(raw);
  if(!envelope||envelope.cached!==true||!envelope.progress)return null;
  const p=envelope.progress;
  if(p.version!==1||p.scope!=='registered-main-story-progress'||p.build!==555||
     p.complete!==true||!Array.isArray(p.worldIds)||
     p.worldIds.join(',')!=='1001,1002,1003'||p.missionUnlockQuestId!==1002001)
    throw Error('story progress contract rejected');
  const cleared=validateIds(p.clearedQuestIds,'cleared');
  const unlocked=validateIds(p.unlockedQuestIds,'unlocked');
  const locked=validateIds(p.lockedQuestIds,'locked');
  const mission=Boolean(p.missionUnlocked);
  if(mission!==cleared.includes(1002001))throw Error('Mission state inconsistent');
  return Object.freeze({cleared,unlocked,locked,mission});
 }
 function snapshot(waitMs=0,force=false){
  const now=Date.now();
  if(!force&&snapshotCache&&now-snapshotAt<200)return snapshotCache;
  try{
   let raw;
   if(waitMs>0){
    const args=Memory.alloc(8);args.writeS32(waitMs);
    raw=callObject('awaitStoryProgressFromNative','(I)Ljava/lang/String;',args);
   }else{
    raw=callObject('cachedStoryProgressFromNative','()Ljava/lang/String;',ptr(0));
   }
   const value=parseEnvelope(raw);
   if(value){snapshotCache=value;snapshotAt=now;return value;}
  }catch(e){log('story-cache-read-failed',{reason:String(e&&e.message||e)});}
  return snapshotCache;
 }
 function submitBattle(questId,nativeStageId){
  try{
   const args=Memory.alloc(16);
   args.writeU64(questId);args.add(8).writeU64(nativeStageId);
   return callBoolean('submitStoryBattleClearFromNative','(JJ)Z',args);
  }catch(e){log('battle-clear-submit-failed',{reason:String(e&&e.message||e),questId});return false;}
 }
 function submitStory(questId){
  try{
   const args=Memory.alloc(8);args.writeU64(questId);
   return callBoolean('submitStoryReadClearFromNative','(J)Z',args);
  }catch(e){log('story-clear-submit-failed',{reason:String(e&&e.message||e),questId});return false;}
 }
 function allowedNewClear(progress,questId){
  return progress&&progress.unlocked.includes(questId)&&!progress.cleared.includes(questId);
 }

 function rewriteClearedVector(argVector,argSuccess){
  let progress=snapshot(1200,true);
  if(!progress){
   startSync();
   progress=snapshot(1200,true);
  }
  const ids=progress?progress.cleared:[];
  const vector=argVector.readPointer();
  if(vector.isNull())throw Error('cleared vector null');
  const begin=vector.readPointer();
  const end=vector.add(8).readPointer();
  const cap=vector.add(16).readPointer();
  if(begin.isNull()){
   if(ids.length!==0)throw Error('cleared vector has no capacity');
   argSuccess.writeU8(1);
   return {count:0,capacity:0,cached:!!progress};
  }
  const capBytes=cap.sub(begin).toUInt32();
  const oldBytes=end.sub(begin).toUInt32();
  if((capBytes&3)!==0||(oldBytes&3)!==0||oldBytes>capBytes||capBytes>4*20000)
   throw Error('cleared vector layout invalid');
  const capacity=capBytes/4;
  if(ids.length>capacity){
   vector.add(8).writePointer(begin);
   argSuccess.writeU8(1);
   throw Error('backend cleared count exceeds original vector capacity');
  }
  for(let i=0;i<ids.length;i++)begin.add(i*4).writeU32(ids[i]);
  vector.add(8).writePointer(begin.add(ids.length*4));
  argSuccess.writeU8(1);
  return {count:ids.length,capacity,cached:!!progress};
 }

 function install(mod){
  if(installed||mod.name!=='libcocos2dcpp.so')return;
  if(Process.arch!=='arm64'||Process.pointerSize!==8){
   log('unsupported-architecture',{arch:Process.arch,pointerSize:Process.pointerSize});return;
  }
  const base=mod.base;
  try{
   if(!verify(base))return;

   // GameApi's original callback for user/cleared-quests. The callback itself
   // continues to populate the game's own quest-clear cache and original UI.
   attach(base,0xe28630,{
    onEnter(args){
     try{
      const r=rewriteClearedVector(args[1],args[2]);
      log('cleared-list-applied',r);
     }catch(e){
      // Fail closed to zero clears rather than expose DummyDriver's all-cleared
      // list when the registered cache cannot be represented safely.
      try{
       const vector=args[1].readPointer();
       if(!vector.isNull()){
        const begin=vector.readPointer();
        if(!begin.isNull())vector.add(8).writePointer(begin);
       }
       args[2].writeU8(1);
      }catch(_){}
      log('cleared-list-fail-closed',{reason:String(e&&e.message||e)});
     }
    }
   });

   // Mission is release ID 1. P4.33 keeps the original lock dialog/click flow;
   // only this exact feature result is projected from registered progress.
   attach(base,0xdeffb4,{
    onEnter(args){this.releaseId=args[1].toUInt32();this.caller=rel(base,this.returnAddress);},
    onLeave(result){
     if(this.releaseId!==1)return;
     let progress=snapshot(1200,true);
     if(!progress){startSync();progress=snapshot(1200,true);}
     const unlocked=!!(progress&&progress.mission);
     result.replace(ptr(unlocked?1:0));
     log('mission-projected',{unlocked,cacheReady:!!progress,caller:this.caller});
    }
   });

   // Proven genuine battle-clear sequence.
   attach(base,0xd6bdc8,{onEnter(){reset(stateFor(tid()));}});
   attach(base,0xd6dd50,{
    onEnter(){
     const s=stateFor(tid());s.lastStageId=this.context.x0.toUInt32();
    }
   });
   attach(base,0xdd4778,{
    onEnter(){
     const s=stateFor(tid());s.saveSeen=true;s.saveAt=Date.now();
    }
   });
   attach(base,0xd636ec,{
    onEnter(){
     const s=stateFor(tid());
     if(s.saveSeen&&this.context.x1.toUInt32()===1)s.postSaveClear1=true;
    }
   });
   attach(base,0xdd48a4,{
    onEnter(){
     const s=stateFor(tid());
     const age=s.saveAt?Math.max(0,Date.now()-s.saveAt):null;
     const questId=s.lastStageId===null?0:Math.floor(s.lastStageId/100);
     const progress=snapshot(0,false);
     this.info={questId,nativeStageId:s.lastStageId,age};
     this.eligible=Number.isSafeInteger(questId)&&
      s.lastStageId!==null&&s.saveSeen&&s.postSaveClear1&&
      age!==null&&age<=MAX_SUCCESS_WINDOW_MS&&allowedNewClear(progress,questId);
    },
    onLeave(){
     if(!this.eligible)return;
     const queued=submitBattle(this.info.questId,this.info.nativeStageId);
     if(queued){
      snapshotCache=null;snapshotAt=0;
      log('battle-clear-journaled',{questId:this.info.questId,nativeStageId:this.info.nativeStageId});
     }
    }
   });

   // Original GameApi quest/save-story entry. w1 is "quest_key"; only a
   // currently unlocked registered Story ID can reach the backend.
   attach(base,0xdf3174,{
    onEnter(args){
     const questId=args[1].toUInt32();
     const storyLevel=args[2].toUInt32();
     const masterEventId=args[3].toUInt32();
     const completionFlag=args[4].toUInt32()&1;
     // Original build555 has exactly one direct xref to saveStoryQuest
     // (0xB597EC); that caller sets w4=1 before the tail branch. Fail closed
     // if a future/different call shape does not carry the proven completion
     // flag. Backend still independently requires original type=Story.
     if(completionFlag!==1)return;
     const progress=snapshot(0,false);
     if(!allowedNewClear(progress,questId))return;
     const queued=submitStory(questId);
     if(queued){
      snapshotCache=null;snapshotAt=0;
      log('story-clear-journaled',{questId,storyLevel,masterEventId,completionFlag});
     }
    }
   });

   installed=true;
   log('bridge-ready',{
    clearedQuestCallback:'0xe28630',
    questSaveStory:'0xdf3174',
    battleResult:'0xdd48a4',
    missionReleaseId:1,
    prerequisiteAuthority:'quest_appearance.required_cleared_quest',
    mainWorlds:[1001,1002,1003]
   });
  }catch(e){
   while(hooks.length){try{hooks.pop().detach();}catch(_){}}
   log('bridge-install-failed',{reason:String(e&&e.message||e)});
  }
 }

 try{
  Process.attachModuleObserver({onAdded(mod){try{install(mod);}catch(e){
   log('module-observer-callback-failed',{reason:String(e&&e.message||e)});
  }}});
 }catch(e){log('module-observer-failed',{reason:String(e&&e.message||e)});}
})();
