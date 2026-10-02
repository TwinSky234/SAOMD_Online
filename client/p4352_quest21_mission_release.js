/*
 * P4.35.2 QUEST 2-1 -> MISSION RELEASE fingerprint repair for SAOMD EU build555.
 *
 * Evidence before this write:
 * - successful Quest 2-1 difficulty 2:
 *   last_stage_id=100200102, post-save clear_state=1, then quest/result.
 * - failed/retired Quest 2-1 difficulty 2:
 *   last_stage_id=100200102, but no post-save clear_state=1 and no quest/result.
 * - original quest_level master maps Quest 1002001 to difficulty 1 and 2, so
 *   accepted stage IDs are 100200101 and 100200102.
 *
 * Original native release persistence:
 * - 0xFC4E0C(releaseId, flush) writes releaseId_{N}=true to LocalStorage.
 * - 0xFC4FC0(releaseId) is release presence. In DummyDriver/offline mode it
 *   consults a hard-coded fallback mask before persisted LocalStorage values.
 *
 * P4.35.2 therefore:
 * 1) writes original release ID 1 only after the proven genuine Quest 2-1
 *    success sequence on one thread;
 * 2) for release ID 1 only, lets persisted releaseId_1 win over the offline
 *    fallback when that stored key is true.
 *
 * No backend, wallet, ownership, Scout, roster or quest-list mutation.
 */
'use strict';
(()=>{
 const TAG=Memory.allocUtf8String('SAOMD_P4352');
 const QUEST_21_STAGES=new Set([100200101,100200102]);
 const MAX_SUCCESS_WINDOW_MS=30000;
 const EXPECTED=Object.freeze([
   [0xd6bdc8,'fc6fbaa9fa6701a9f85f02a9f65703a9'],
   [0xd636ec,'dab32a94e803583968000036e00b43f9'],
   [0xd6dd50,'e103002ae00316aa508a2a94e8035439'],
   [0xdd4778,'f44fbea9fd7b01a9fd430091ff8301d1'],
   [0xdd48a4,'f657bda9f44f01a9fd7b02a9fd830091'],
   [0xdeffb4,'f44fbea9fd7b01a9fd430091f303012a'],
   [0xfc4e0c,'f85fbca9f65701a9f44f02a9fd7b03a9'],
   [0xfc4fc0,'f657bda9f44f01a9fd7b02a9fd830091'],
   [0x180f85c,'f44fbea9fd7b01a9fd430091f37200b0']
 ]);
 const hooks=[];
 const stateByThread=new Map();
 let logger=null,installed=false;
 let releaseSetter=null,localStorageSingleton=null;
 let committedThisProcess=false;

 function log(event,detail={}){
   try{
     if(logger===null)logger=new NativeFunction(
       Module.getGlobalExportByName('__android_log_write'),
       'int',['int','pointer','pointer']);
     logger(4,TAG,Memory.allocUtf8String(JSON.stringify({
       event,build:555,scope:'p4352-quest21-mission-release',
       backendWritten:false,walletModified:false,ownershipModified:false,
       scoutModified:false,questListModified:false,...detail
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
 function s(t){
   let value=stateByThread.get(t);
   if(!value){
     value={sequence:0,lastStageId:null,saveDispatched:false,saveAt:0,
       postSaveClearState1:false,resultSeen:false};
     stateByThread.set(t,value);
   }
   return value;
 }
 function resetForSerializer(value){
   value.sequence++;
   value.lastStageId=null;
   value.saveDispatched=false;
   value.saveAt=0;
   value.postSaveClearState1=false;
   value.resultSeen=false;
 }
 function verify(base){
   const mismatches=[];
   for(const [off,want] of EXPECTED){
     const got=hex(base.add(off).readByteArray(want.length/2));
     if(got!==want)mismatches.push({offset:'0x'+off.toString(16),expected:want,actual:got});
   }
   if(mismatches.length){
     log('fingerprint-audit-rejected',{mismatches});
     return false;
   }
   log('fingerprint-audit-pass',{checkedTargets:EXPECTED.length});
   const p433=[
     [0x1239854,'d8d9ee97','missionGate1'],
     [0x1239858,'f5030032','p433MissionCapture'],
     [0x1239940,'9dd9ee97','missionGate2'],
     [0xfd5380,'1f2003d5','missionVisible'],
     [0xfd5110,'e1031f2a','announceHidden']
   ];
   for(const [off,want,label] of p433){
     const got=hex(base.add(off).readByteArray(4));
     if(got!==want){
       log('p433-state-rejected',{label,offset:'0x'+off.toString(16),expected:want,actual:got});
       return false;
     }
   }
   return true;
 }
 function attach(base,off,callbacks){hooks.push(Interceptor.attach(base.add(off),callbacks));}

 function storedRelease1(){
   const store=localStorageSingleton();
   if(store.isNull())throw Error('LocalStorage singleton is null');
   const vtable=store.readPointer();
   if(vtable.isNull())throw Error('LocalStorage vtable is null');
   const getBoolPtr=vtable.readPointer();
   if(getBoolPtr.isNull())throw Error('LocalStorage getBool is null');
   const getBool=new NativeFunction(getBoolPtr,'bool',['pointer','pointer','bool']);
   const key=Memory.allocUtf8String('releaseId_1');
   return Boolean(getBool(store,key,false));
 }

 function commitRelease1(context){
   if(committedThisProcess)return;
   if(storedRelease1()){
     committedThisProcess=true;
     log('release-already-persisted',{releaseId:1,...context});
     return;
   }
   releaseSetter(1,true);
   const persisted=storedRelease1();
   if(!persisted)throw Error('releaseId_1 did not persist after original setter');
   committedThisProcess=true;
   log('release-persisted',{
     releaseId:1,originalSetter:'0xfc4e0c',flush:true,
     nativeLocalStorageModified:true,...context
   });
 }

 function install(mod){
   if(installed||mod.name!=='libcocos2dcpp.so')return;
   if(Process.arch!=='arm64'||Process.pointerSize!==8){
     log('unsupported-architecture',{arch:Process.arch,pointerSize:Process.pointerSize});return;
   }
   const base=mod.base;
   try{
     if(!verify(base))return;
     releaseSetter=new NativeFunction(base.add(0xfc4e0c),'void',['uint','bool']);
     localStorageSingleton=new NativeFunction(base.add(0x180f85c),'pointer',[]);

     attach(base,0xd6bdc8,{
       onEnter(){
         const t=tid(),value=s(t);
         resetForSerializer(value);
         log('quest-sequence-begin',{threadId:t,sequence:value.sequence});
       }
     });

     attach(base,0xd6dd50,{
       onEnter(){
         const t=tid(),value=s(t);
         value.lastStageId=this.context.x0.toUInt32();
         log('quest-stage-observed',{
           threadId:t,sequence:value.sequence,lastStageId:value.lastStageId,
           quest21Stage:QUEST_21_STAGES.has(value.lastStageId)
         });
       }
     });

     attach(base,0xdd4778,{
       onEnter(){
         const t=tid(),value=s(t);
         value.saveDispatched=true;
         value.saveAt=Date.now();
         log('quest-save-observed',{
           threadId:t,sequence:value.sequence,lastStageId:value.lastStageId
         });
       }
     });

     attach(base,0xd636ec,{
       onEnter(){
         const t=tid(),value=s(t);
         const clearState=this.context.x1.toUInt32();
         if(value.saveDispatched&&clearState===1)value.postSaveClearState1=true;
         if(clearState===1||QUEST_21_STAGES.has(value.lastStageId)){
           log('quest-clear-state-observed',{
             threadId:t,sequence:value.sequence,lastStageId:value.lastStageId,
             clearState,afterSave:value.saveDispatched,
             postSaveClearState1:value.postSaveClearState1
           });
         }
       }
     });

     attach(base,0xdd48a4,{
       onEnter(args){
         const t=tid(),value=s(t);
         const age=value.saveAt?Math.max(0,Date.now()-value.saveAt):null;
         const shouldCommit=
           QUEST_21_STAGES.has(value.lastStageId)&&
           value.saveDispatched&&
           value.postSaveClearState1&&
           age!==null&&age<=MAX_SUCCESS_WINDOW_MS;
         value.resultSeen=true;
         this.commit=shouldCommit;
         this.contextInfo={
           threadId:t,sequence:value.sequence,lastStageId:value.lastStageId,
           resultSelector:args[1].toUInt32(),saveAgeMs:age,
           postSaveClearState1:value.postSaveClearState1
         };
         log('quest-result-observed',{...this.contextInfo,eligibleForMissionRelease:shouldCommit});
       },
       onLeave(){
         if(!this.commit)return;
         try{commitRelease1(this.contextInfo);}
         catch(e){log('release-persist-failed',{reason:String(e&&e.message||e),...this.contextInfo});}
       }
     });

     attach(base,0xfc4fc0,{
       onEnter(args){this.releaseId=args[0].toUInt32();},
       onLeave(result){
         if(this.releaseId!==1)return;
         const original=!!(result.toInt32()&1);
         if(original){
           log('release-presence',{releaseId:1,original:true,stored:true,adapted:false});
           return;
         }
         try{
           const stored=storedRelease1();
           if(stored){
             result.replace(ptr(1));
             log('release-presence',{
               releaseId:1,original:false,stored:true,adapted:true
             });
           }else{
             log('release-presence',{
               releaseId:1,original:false,stored:false,adapted:false
             });
           }
         }catch(e){
           log('release-presence-read-failed',{releaseId:1,reason:String(e&&e.message||e)});
         }
       }
     });

     attach(base,0xdeffb4,{
       onEnter(args){this.releaseId=args[1].toUInt32();this.caller=rel(base,this.returnAddress);},
       onLeave(result){
         if(this.releaseId===1)log('release-gate-result',{
           releaseId:1,caller:this.caller,unlocked:!!(result.toInt32()&1)
         });
       }
     });

     installed=true;
     let persisted=false;
     try{persisted=storedRelease1();}catch(_){}
     log('probe-ready',{
       installedP433:true,hostFridaRequired:false,
       acceptedQuest21StageIds:[100200101,100200102],
       successPredicate:'quest21-stage + quest/save + post-save clear_state=1 + quest/result within 30s',
       releaseId:1,storedRelease1:persisted,
       originalReleaseSetter:'0xfc4e0c',
       offlineCompatibility:'releaseId_1 stored value only'
     });
   }catch(e){
     while(hooks.length){try{hooks.pop().detach();}catch(_){}}
     log('hook-installation-failed',{reason:String(e&&e.message||e)});
   }
 }

 try{
   Process.attachModuleObserver({onAdded(mod){try{install(mod);}catch(e){
     log('module-observer-callback-failed',{reason:String(e&&e.message||e)});
   }}});
 }catch(e){log('module-observer-failed',{reason:String(e&&e.message||e)});}
})();
