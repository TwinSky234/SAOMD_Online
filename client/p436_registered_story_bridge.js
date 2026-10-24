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
 // Generated from pinned build555 quest.bin, SHA-256 c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b.
 const MAIN_CHAPTERS=Object.freeze({"1001":[1001001],"1002":[1002001,1002002,1002003,1002004,1002005,1002006,1002007,1002008],"1003":[1003001,1003002,1003003,1003004,1003005,1003006,1003007,1003008,1003009,1003010],"1004":[1004001,1004002,1004003,1004004,1004005,1004006,1004007,1004008,1004009,1004010],"1005":[1005001,1005002,1005003,1005004,1005005,1005006,1005007,1005008,1005009],"1006":[1006001,1006002,1006003,1006004,1006005,1006006],"1007":[1007001,1007002,1007003,1007004,1007005,1007006,1007007,1007008,1007009,1007010],"1008":[1008001,1008002,1008003,1008004,1008005,1008006,1008007,1008008],"1009":[1009001,1009002,1009003,1009004,1009005,1009006],"1010":[1010001,1010002,1010003,1010004,1010005,1010006,1010007,1010008,1010009],"1011":[1011001,1011002,1011003,1011004,1011005,1011006,1011007,1011008],"1012":[1012001,1012002,1012003,1012004,1012005,1012006],"1013":[1013001,1013002,1013003,1013004,1013005,1013006,1013007,1013008,1013009,1013010],"1014":[1014001,1014002,1014003],"1015":[1015001],"1016":[1016001,1016002],"1017":[1017001,1017002,1017003,1017004,1017005,1017006,1017007,1017008],"1018":[1018001,1018002,1018003,1018004,1018005,1018006,1018007,1018008,1018009],"1019":[1019001,1019002,1019003,1019004,1019005,1019006,1019007,1019008,1019009],"1020":[1020001,1020002,1020003,1020004,1020005,1020006,1020007,1020008],"1021":[1021001,1021002,1021003,1021004,1021005,1021006,1021007,1021008],"1022":[1022001,1022002,1022003,1022004,1022005,1022006],"1023":[1023001,1023002,1023003,1023004,1023005,1023006],"1024":[1024001,1024002,1024003,1024004,1024005,1024006],"1025":[1025001,1025002],"1031":[1031001,1031002],"1032":[1032001,1032002,1032003,1032004,1032005,1032006,1032007,1032008,1032009,1032010],"1033":[1033001,1033002,1033003,1033004,1033005,1033006],"1034":[1034001,1034002,1034003],"1035":[1035001,1035002,1035003,1035004],"1036":[1036001,1036002,1036003,1036004,1036005,1036006,1036007,1036008,1036009],"1037":[1037001,1037002,1037003,1037004,1037005,1037006],"1038":[1038001,1038002,1038003,1038004,1038005],"1039":[1039001,1039002,1039003,1039004,1039005,1039006],"1040":[1040001,1040002,1040003,1040004,1040005,1040006,1040007],"1041":[1041001,1041002,1041003,1041004],"1042":[1042001,1042002,1042003,1042004,1042005,1042006],"1043":[1043001,1043002,1043003,1043004,1043005,1043006,1043007,1043008],"1044":[1044001,1044002,1044003,1044004]});
 const EXPECTED=Object.freeze([
  [0xd6bdc8,'fc6fbaa9fa6701a9f85f02a9f65703a9'],
  [0xd6bfe0,'9d912a94e803693968000036e02b45f9'],
  [0xd6c344,'e863663988020036e0d744f911000014'],
  [0xd6c388,'e803663968000036e0cb44f9f33ef097'],
  [0xd6c434,'88902a94e843653968000036e0b344f9'],
  [0xb8f06c,'b9c316b8884241f9881400b4092140b9'],
  [0xb8f748,'000340f9600500b4e8830091e103152a'],
  [0xb8f764,'e0430091e1830091b801329460a240a9'],
  [0xf0d0d4,'e00318aa700d2494a883553868000036'],
  [0xf0d124,'e00315aa4b0d2494a803543828050036'],
  [0xf0d164,'e00315aa3b0d2494e883423928030036'],
  [0xf0d1bc,'e00316aa250d2494e8e3423968000036'],
  [0xd6dd50,'e103002ae00316aa508a2a94e8035439'],
  [0xdd4778,'f44fbea9fd7b01a9fd430091ff8301d1'],
  [0xdd3c48,'f85fbca9f65701a9f44f02a9fd7b03a9'],
  [0xdd38e8,'f44fbea9fd7b01a9fd430091ff8301d1'],
  [0xdd2e40,'f44fbea9fd7b01a9fd430091ff4300d1'],
  [0xb386c8,'f85fbca9f65701a9f44f02a9fd7b03a9'],
  [0xb2c308,'f85fbca9f65701a9f44f02a9fd7b03a9'],
  [0xdb34a8,'80000036e1030032e00319aa279d1394'],
  [0xdb34a4,'aec2f79780000036e1030032e00319aa'],
  [0xe3cb60,'fc6fbaa9fa6701a9f85f02a9f65703a9'],
  [0xe3c86c,'fa67bba9f85f01a9f65702a9f44f03a9'],
  [0xdd48a4,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xdeffb4,'f44fbea9fd7b01a9fd430091f303012a'],
  [0xe28630,'fa67bba9f85f01a9f65702a9f44f03a9'],
  [0xdf3174,'fc6fbba9f85f01a9f65702a9f44f03a9']
 ]);
 const hooks=[],threadState=new Map(),pendingByApi=new Map();
 let localObjectives=null;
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
   s={seq:0,lastStageId:null,saveSeen:false,saveAt:0,serializedQuestClear:null};
   threadState.set(t,s);
  }
  return s;
 }
 function reset(s){
  s.seq++;s.lastStageId=null;s.saveSeen=false;s.saveAt=0;s.serializedQuestClear=null;
  s.objectiveObservation={startedAt:Date.now(),elapsed:null,deaths:null,stages:[],enemies:[],currentEnemy:null,currentStage:null,rejected:false};
 }
 function observing(s){
  const o=s.objectiveObservation;
  const age=o?Date.now()-o.startedAt:-1;
  return o&&!o.rejected&&!s.saveSeen&&age>=0&&age<=MAX_SUCCESS_WINDOW_MS?o:null;
 }
 function objectiveObservationSummary(o){
  if(!o||o.rejected)return {usable:false};
  const valid=Number.isFinite(o.elapsed)&&o.elapsed>0&&o.elapsed<=86400&&
   Number.isSafeInteger(o.deaths)&&o.deaths>=0&&o.deaths<=100000&&
   o.stages.length>0&&o.stages.length<=256&&o.enemies.length>0&&o.enemies.length<=4096&&
   o.enemies.every(e=>Number.isSafeInteger(e.id)&&e.id>0&&
    Number.isSafeInteger(e.hp)&&e.hp>=0&&o.stages.includes(e.stage));
  return {usable:valid,elapsed:o.elapsed,deaths:o.deaths,stages:o.stages.slice(),
   enemyCount:o.enemies.length,unreadableEnemies:o.enemies.filter(e=>e.id===null||e.hp===null).length,
   serializedLivingEnemies:o.enemies.filter(e=>Number.isSafeInteger(e.hp)&&e.hp>0).length,
   serializedZeroHpEnemies:o.enemies.filter(e=>e.hp===0).length,
   enemyRows:o.enemies.length<=32?o.enemies.map(e=>({...e})):undefined,
   grantsApplied:false,masterSpawnCoverageVerified:false};
 }
 // Only this original fixed-spawn quest has complete observation coverage.
 // Other quests and difficulties must not inherit these objective rules.
 function verifiedHorunkaSlots(info,o){
  if(!info||info.questId!==1001001||info.nativeStageId!==100100101||!o||o.rejected||
     !Number.isFinite(o.elapsed)||o.elapsed<=0||o.elapsed>86400||
     !Number.isSafeInteger(o.deaths)||o.deaths<0||o.deaths>100000||
     !Array.isArray(o.stages)||o.stages.length!==1||o.stages[0]!==100100101||
     !Array.isArray(o.enemies)||o.enemies.length!==1)return [];
  const enemy=o.enemies[0];
  if(enemy.stage!==100100101||enemy.id!==1||!Number.isSafeInteger(enemy.hp)||enemy.hp<0)return [];
  return [o.elapsed<=60?1:0,o.deaths===0?2:0,enemy.hp===0?3:0].filter(Boolean);
 }
 function objectiveAccount(progress){
  return progress&&typeof progress.playerId==='string'&&
   /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(progress.playerId)
   ?progress.playerId.toLowerCase():null;
 }
 function projectBonusSlots(quest,earned){
  if(quest.readU32()!==1001001||quest.add(4).readU8()!==1||quest.add(0x30).readU32()!==3)return false;
  const nodes=new Map(),seen=new Set(),todo=[quest.add(0x28).readPointer()];
  while(todo.length){
   const node=todo.pop();if(node.isNull())continue;
   const address=node.toString();if(seen.has(address)||seen.size>=3)return false;seen.add(address);
   const slot=node.add(0x19).readU8(),clear=node.add(0x1a).readU8();
   if(![1,2,3].includes(slot)||nodes.has(slot)||clear>1)return false;
   nodes.set(slot,node);todo.push(node.readPointer(),node.add(8).readPointer());
  }
  if(nodes.size!==3)return false;
  for(const slot of earned){if(!nodes.has(slot))return false;}
  // Validate the complete existing tree before touching any value; no allocation
  // and no changes to keys, links, colors, counters or unearned objectives.
  for(const slot of earned)nodes.get(slot).add(0x1a).writeU8(1);
  return true;
 }
 function battleClearEvidence(s,now){
  const stage=s.lastStageId;
  const age=s.saveAt?now-s.saveAt:null;
  const valid=Number.isSafeInteger(stage)&&stage>0&&s.saveSeen===true&&
   s.serializedQuestClear===1&&age!==null&&age>=0&&age<=MAX_SUCCESS_WINDOW_MS;
  return {questId:valid?Math.floor(stage/100):0,nativeStageId:stage,age,valid};
 }
 function matchingResultObject(base,result,info){
  if(!result||result.isNull()||!result.readPointer().equals(base.add(0x21dca48)))return false;
  const duration=result.add(0x70).readFloat(),rank=result.add(0x78).readU8();
  return result.add(0x68).readU32()===info.questId&&
   result.add(0x6c).readU8()===info.nativeStageId%100&&
   Number.isFinite(duration)&&duration>0&&duration<=86400&&rank>=1&&rank<=4;
 }
 function acknowledgedClear(pending,now){
  return !!pending&&pending.saveAcknowledged===true&&pending.resultMatched===true&&
   battleClearEvidence(pending,now).valid;
 }
 function journalAcknowledged(apiKey,pending){
  if(pendingByApi.get(apiKey)!==pending||!acknowledgedClear(pending,Date.now()))return;
  const info=battleClearEvidence(pending,Date.now()),progress=snapshot(0,false);
  if(!pending.objectiveObservationLogged){
   pending.objectiveObservationLogged=true;
   log('battle-objective-observation',{questId:info.questId,nativeStageId:info.nativeStageId,
    ...objectiveObservationSummary(pending.objectiveObservation)});
  }
  if(localObjectives&&progress){
   try{localObjectives.save(progress,info,pending.objectiveObservation);}
   catch(e){log('local-objective-save-failed',{reason:String(e)});}
  }
  if(!allowedNewClear(progress,info.questId))return;
  if(submitBattle(info.questId,info.nativeStageId)){
   pendingByApi.delete(apiKey);snapshotCache=null;snapshotAt=0;
   log('battle-clear-journaled',{questId:info.questId,nativeStageId:info.nativeStageId,
    saveAcknowledged:true,resultMatched:true});
  }
 }
 function matchingNativeResult(base,api,info){
  if(!api||api.isNull())return false;
  let node=api.add(0x50).readPointer();const seen=new Set();
  for(let n=0;!node.isNull()&&n<128;n++){
   const key=node.toString();if(seen.has(key))return false;seen.add(key);
   if(node.add(0x20).readU32()===0){
    return matchingResultObject(base,node.add(0x28).readPointer(),info);
   }
   node=node.readPointer();
  }
  return false;
 }
 function projectQuestRecord(quest,progress,knownQuests,identity=null){
  if(!quest||quest.isNull()||!progress)return false;
  const qid=quest.readU32(),difficulty=quest.add(4).readU8();
  if(!knownQuests.has(qid)||![1,2].includes(difficulty))return false;
  if(identity&&(qid!==identity.questId||(identity.difficulty!==0&&difficulty!==identity.difficulty)))return false;
  const playable=progress.stages.includes(qid*10+difficulty);
  const cleared=progress.battleStages.includes(qid*100+difficulty);
  // A verified clear proves at least one play and one clear. Preserve any
  // higher original counters; never manufacture bonus-objective records.
  if(cleared){
   quest.add(8).writeU32(Math.max(1,quest.add(8).readU32()));
   quest.add(0xc).writeU32(Math.max(1,quest.add(0xc).readU32()));
  }
  quest.add(5).writeU8(playable?1:0);
  return cleared;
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
  const stages=p.unlockedStageIds;
  if(!Array.isArray(stages)||stages.length>MAX_MAIN_QUESTS*2||stages.some((x,i)=>!Number.isSafeInteger(x)||x<MAIN_MIN*10||x>MAIN_MAX*10+2||(i>0&&x<=stages[i-1])))throw Error('invalid unlocked stage identities');
  const battleStages=p.clearedBattleStageIds||[];
  if(!Array.isArray(battleStages)||battleStages.length>MAX_MAIN_QUESTS||battleStages.some((x,i)=>!Number.isSafeInteger(x)||![1,2].includes(x%100)||!cleared.includes(Math.floor(x/100))||(i>0&&x<=battleStages[i-1])))throw Error('invalid saved battle stages');
  return Object.freeze({cleared,unlocked,locked,mission,stages,battleStages,playerId:p.playerId});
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
   const objectiveCache=new Map();
   const renameObjectiveFile=new NativeFunction(Module.getGlobalExportByName('rename'),'int',['pointer','pointer']);
   function objectivePath(account){return '/sdcard/Android/data/com.bandainamcoent.saomdeu/files/verified-objectives-v1-'+account+'.json';}
   function readObjectiveFile(account){
    let file;try{file=new File(objectivePath(account),'r');}catch(_){return [];}
    let raw;try{raw=file.readText(4097);}finally{file.close();}
    if(raw.length>4096)throw Error('objective ledger too large');
    const v=JSON.parse(raw);
    if(v.version!==1||v.scope!=='verified-local-quest-objectives'||v.build!==555||
       v.account!==account||v.questId!==1001001||v.difficulty!==1||
       !Array.isArray(v.slots)||v.slots.length>3||v.slots.some((x,i)=>![1,2,3].includes(x)||(i>0&&x<=v.slots[i-1])))
     throw Error('objective ledger contract rejected');
    return v.slots.slice();
   }
   function savedObjectiveSlots(progress){
    const account=objectiveAccount(progress);if(!account)return [];
    if(!objectiveCache.has(account))objectiveCache.set(account,readObjectiveFile(account));
    return objectiveCache.get(account).slice();
   }
   localObjectives={save(progress,info,observation){
    const account=objectiveAccount(progress),slots=verifiedHorunkaSlots(info,observation);
    if(!account||!progress.unlocked.includes(1001001)||!slots.length)return false;
    const old=savedObjectiveSlots(progress),fresh=slots.filter(slot=>!old.includes(slot));
    if(!fresh.length)return true;
    const merged=[...new Set([...old,...slots])].sort((a,b)=>a-b),path=objectivePath(account),temp=path+'.tmp';
    const value={version:1,scope:'verified-local-quest-objectives',build:555,account,questId:1001001,difficulty:1,slots:merged};
    let file;try{file=new File(temp,'w');file.write(JSON.stringify(value));file.flush();}finally{if(file)file.close();}
    if(renameObjectiveFile(Memory.allocUtf8String(temp),Memory.allocUtf8String(path))!==0)throw Error('objective ledger atomic rename failed');
    objectiveCache.delete(account);
    const saved=savedObjectiveSlots(progress);
    if(!merged.every(slot=>saved.includes(slot)))throw Error('objective ledger readback failed');
    log('verified-objectives-saved-locally',{questId:1001001,difficulty:1,slots:saved,rewardsGranted:false,backendAuthoritative:false,localOnly:true});
    return true;
   }};
   function projectLocalObjectives(quest,progress){
    if(quest.readU32()!==1001001||quest.add(4).readU8()!==1||!progress.battleStages.includes(100100101))return;
    const recovery=globalThis.SAOMDObservedHorunkaRecovery;
    if(recovery&&recovery.kind==='observed-v134-matched-save-result'&&
       objectiveAccount(progress)===recovery.playerId&&recovery.saveAcknowledged===true&&recovery.resultMatched===true){
     if(localObjectives.save(progress,recovery.info,recovery.observation)){
      delete globalThis.SAOMDObservedHorunkaRecovery;
      log('observed-Horunka-objectives-recovered',{questId:1001001,rewardsGranted:false});
     }
    }
    const slots=savedObjectiveSlots(progress);if(!slots.length)return;
    if(!projectBonusSlots(quest,slots))throw Error('original bonus tree layout rejected');
   }

   const nativeChapterVector=new NativeFunction(base.add(0xb386c8),'pointer',['pointer','pointer']);
   const nativeAppendClear=new NativeFunction(base.add(0xb2c308),'void',['pointer','pointer']);
   const projectionState=new Map();
   const questChapter=new Map();
   for(const [chapter,quests] of Object.entries(MAIN_CHAPTERS))for(const q of quests)questChapter.set(q,Number(chapter));
   function projectNativeClears(api,progress){
    for(const q of progress.cleared)if(!questChapter.has(q))throw Error('clear outside pinned chapter catalogue');
    const cacheKey=api.toString(),signature=progress.cleared.join(',');
    const root=api.add(0x658).readPointer().toString(),size=api.add(0x660).readU32();
    const previous=projectionState.get(cacheKey);
    if(previous&&previous.signature===signature&&previous.root===root&&previous.size===size)return;
    const key=Memory.alloc(4),value=Memory.alloc(4),vectors=new Map();
    // Use the same map/vector helpers as the original cleared-quest callback.
    // Only main-story chapter vectors are replaced; other worlds are retained.
    for(const chapter of Object.keys(MAIN_CHAPTERS)){
     key.writeU32(Number(chapter));
     const vector=nativeChapterVector(api.add(0x650),key);
     const begin=vector.readPointer(),end=vector.add(8).readPointer(),cap=vector.add(16).readPointer();
     const length=end.sub(begin).toUInt32(),capacity=cap.sub(begin).toUInt32();
     if((length&3)||(capacity&3)||length>capacity||capacity>80000)throw Error('native cleared vector layout');
     vectors.set(Number(chapter),vector);
    }
    for(const vector of vectors.values())vector.add(8).writePointer(vector.readPointer());
    for(const q of progress.cleared){
     const chapter=questChapter.get(q);if(chapter===undefined)throw Error('clear outside pinned chapter catalogue');
     const vector=vectors.get(chapter),end=vector.add(8).readPointer(),cap=vector.add(16).readPointer();
     if(!end.equals(cap)){
      end.writeU32(q);vector.add(8).writePointer(end.add(4));
     }else{value.writeU32(q);nativeAppendClear(vector,value);}
    }
    projectionState.set(cacheKey,{signature,root:api.add(0x658).readPointer().toString(),size:api.add(0x660).readU32()});
   }
   // QuestSelectButton renders this single-record getter. It checks the
   // special cache first, then falls back to the main list at 0xdd3d80.
   const recordDiagnostics=new Set();
   attach(base,0xdd3c48,{
    onEnter(args){this.identity={questId:args[1].toUInt32(),difficulty:args[2].toUInt32()};},
    onLeave(result){
     if(!questChapter.has(this.identity.questId)||result.isNull())return;
     const progress=snapshot(0,false);if(!progress)return;
     try{
      const cleared=projectQuestRecord(result,progress,questChapter,this.identity);
      projectLocalObjectives(result,progress);
      if(!cleared)return;
      const detail={questId:result.readU32(),difficulty:result.add(4).readU8(),
       playCount:result.add(8).readU32(),clearCount:result.add(0xc).readU32()};
      const key=JSON.stringify(detail);
      if(!recordDiagnostics.has(key)){recordDiagnostics.add(key);log('displayed-quest-clear-projected',detail);}
     }catch(e){log('displayed-quest-projection-failed',{reason:String(e)});}
    }
   });
   attach(base,0xdd38e8,{
    onEnter(args){this.world=args[1].toUInt32();},
    onLeave(result){
     if(![1001,1002,1003].includes(this.world)||result.isNull())return;
     const progress=snapshot(0,false);if(!progress)return;
     try{
      const begin=result.readPointer(),end=result.add(8).readPointer(),bytes=end.sub(begin).toUInt32();
      if((bytes&7)||bytes>MAX_MAIN_QUESTS*16)throw Error('quest vector layout');
      let matched=0;
      for(let off=0;off<bytes;off+=8){
       const quest=begin.add(off).readPointer();if(quest.isNull())throw Error('null quest');
       if(projectQuestRecord(quest,progress,questChapter))matched++;
       projectLocalObjectives(quest,progress);
      }
      // No bonus-objective flags or trophy totals are inferred from a clear.
      if(matched)log('quest-clear-count-projected',{matched,world:this.world});
     }catch(e){log('quest-status-projection-failed',{reason:String(e)});}
    }
   });
   attach(base,0xdd2e40,{
    onEnter(args){
     this.world=args[1].toUInt32();this.progress=null;
     if(![1001,1002,1003].includes(this.world))return;
     this.progress=snapshot(0,false);
     if(!this.progress)this.progress=snapshot(1200,true);
     if(!this.progress)return;
     try{projectNativeClears(args[0],this.progress);}
     catch(e){log('native-clear-projection-failed',{reason:String(e)});}
    },
    onLeave(result){
     if(!this.progress||result.isNull())return;
     try{
      const begin=result.readPointer(),end=result.add(8).readPointer(),bytes=end.sub(begin).toUInt32();
      if((bytes&7)||bytes>512*8)throw Error('chapter vector layout');
      const edits=[];
      for(let off=0;off<bytes;off+=8){
       const row=begin.add(off).readPointer();if(row.isNull())throw Error('null chapter row');
       const chapter=row.readU32(),quests=MAIN_CHAPTERS[String(chapter)];
       if(!quests)throw Error('chapter absent from pinned catalogue');
       edits.push([row,quests.some(q=>this.progress.unlocked.includes(q))]);
      }
      for(const [row,open] of edits)row.add(5).writeU8(open?1:0);
      log('chapter-availability-projected',{world:this.world,count:edits.length,
       open:edits.filter(x=>x[1]).length,cleared:this.progress.cleared.length});
     }catch(e){log('chapter-projection-failed',{reason:String(e)});}
    }
   });
   // Suppress only the chapter widget's unconditional offline enable call.
   attach(base,0xdb34a8,{
    onEnter(){if(snapshot(0,false))this.context.x0=ptr(0);}
   });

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
   attach(base,0xd6bdc8,{onEnter(){reset(stateFor(tid()));log('battle-clear-trace-reset');}});
   // Observe the original scalar serializers, before any DummyDriver result
   // supplies its placeholder bonus flags. These probes do not grant anything.
   for(const off of [0xd6c344,0xd6c388])attach(base,off,{onEnter(){
    const o=observing(stateFor(tid()));if(!o)return;
    try{
     const value=this.context.x0;
     if(value.add(8).readU32()!==6){o.rejected=true;return;}
     o.elapsed=value.readFloat();
    }catch(_){o.rejected=true;}
   }});
   attach(base,0xd6c434,{onEnter(){
    const o=observing(stateFor(tid()));if(o)o.deaths=this.context.x1.toInt32();
   }});
   attach(base,0xb8f06c,{onEnter(){
    const o=observing(stateFor(tid()));if(!o)return;
    const id=this.context.x25.toUInt32();
    if(id===0||o.stages.length>=256){o.rejected=true;return;}
    o.currentStage=id;if(!o.stages.includes(id))o.stages.push(id);
   }});
   attach(base,0xb8f748,{onEnter(){
    const o=observing(stateFor(tid()));if(!o)return;
    if(o.currentEnemy||o.enemies.length>=4096){o.rejected=true;return;}
    o.currentEnemy={stage:o.currentStage,id:null,hp:null};
   }});
   attach(base,0xf0d0d4,{onEnter(){
    const o=observing(stateFor(tid()));if(o&&o.currentEnemy)o.currentEnemy.id=this.context.x1.toUInt32();
   }});
   for(const off of [0xf0d124,0xf0d164,0xf0d1bc])attach(base,off,{onEnter(){
    const o=observing(stateFor(tid()));if(o&&o.currentEnemy)o.currentEnemy.hp=this.context.x1.toInt32();
   }});
   attach(base,0xb8f764,{onEnter(){
    const o=observing(stateFor(tid()));if(!o||!o.currentEnemy)return;
    o.enemies.push(o.currentEnemy);o.currentEnemy=null;
   }});
   attach(base,0xd6dd50,{
    onEnter(){
     const s=stateFor(tid());s.lastStageId=this.context.x0.toUInt32();
    }
   });
   attach(base,0xdd4778,{
    onEnter(args){
     const s=stateFor(tid());s.saveSeen=true;s.saveAt=Date.now();
     const now=Date.now();
     for(const [key,pending] of pendingByApi)if(now-pending.saveAt>MAX_SUCCESS_WINDOW_MS)pendingByApi.delete(key);
     pendingByApi.set(args[0].toString(),{...s,saveAcknowledged:false,resultMatched:false});
     log('battle-save-trace',{nativeStageId:s.lastStageId});
    }
   });
   // The actual quest/save serializer writes quest_clear here. The old
   // 0xd636ec site belongs to a different serializer's clear_state field.
   attach(base,0xd6bfe0,{
    onEnter(){
     const s=stateFor(tid());s.serializedQuestClear=this.context.x1.toUInt32();
     log('battle-serialized-clear-trace',{value:s.serializedQuestClear});
    }
   });
   attach(base,0xdd48a4,{
    onEnter(args){
     const s=stateFor(tid());
     const evidence=battleClearEvidence(s,Date.now());
     const {questId,age}=evidence;
     const progress=snapshot(0,false);
     this.api=args[0];this.info={questId,nativeStageId:s.lastStageId,age};
     this.eligible=evidence.valid&&allowedNewClear(progress,questId);
     log('battle-result-eligibility-trace',{...this.info,saveSeen:s.saveSeen,
      serializedQuestClear:s.serializedQuestClear,progressReady:!!progress,
      unlocked:!!(progress&&progress.unlocked.includes(questId)),eligible:this.eligible});
    }
   });
   // These are the original asynchronous response consumers. The request's
   // return is not an acknowledgement and may precede result construction.
   attach(base,0xe3cb60,{
    onEnter(args){
     this.key=args[0].add(8).readPointer().toString();
     this.pending=pendingByApi.get(this.key);
     this.success=args[1].readU8()===1;
    },
    onLeave(){
     if(!this.pending||pendingByApi.get(this.key)!==this.pending)return;
     if(!this.success){pendingByApi.delete(this.key);log('battle-save-response-rejected');return;}
     this.pending.saveAcknowledged=true;
     log('battle-save-acknowledged');journalAcknowledged(this.key,this.pending);
    }
   });
   attach(base,0xe3c86c,{
    onEnter(args){
     this.key=args[0].add(8).readPointer().toString();
     this.pending=pendingByApi.get(this.key);this.matched=false;
     try{
      if(this.pending&&args[2].readU8()===1){
       const info=battleClearEvidence(this.pending,Date.now());
       this.matched=info.valid&&matchingResultObject(base,args[1].readPointer(),info);
      }
     }catch(_){log('battle-result-proof-unreadable');}
    },
    onLeave(){
     if(!this.pending||pendingByApi.get(this.key)!==this.pending)return;
     this.pending.resultMatched=this.matched;
     log('battle-result-response-proof',{matched:this.matched});
     journalAcknowledged(this.key,this.pending);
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
