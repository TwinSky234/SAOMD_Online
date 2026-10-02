/*
 * P4.34.1 AUTONOMOUS read-only quest-save context probe.
 *
 * Purpose:
 * - identify the real cleared stage/quest context carried by the original
 *   build-555 quest/save serializer after a battle result;
 * - observe release ID 1 without changing it.
 *
 * Static evidence from original libcocos:
 * - quest/save API entry: RVA 0xDD4778.
 * - quest result fetch: RVA 0xDD48A4.
 * - QuestStatus serializer: RVA 0xD6BDC8.
 * - clear_state is serialized at 0xD636EC with its decoded value already in w1.
 * - last_stage_id getter returns immediately before 0xD6DD50, so w0 at
 *   0xD6DD50 is the exact value written to "last_stage_id".
 *
 * Observation only. No native function replacement, no argument/return edit,
 * no backend request, and no save/wallet/ownership/Scout mutation.
 */
'use strict';
(()=>{
 const TAG=Memory.allocUtf8String('SAOMD_P4341');
 const EXPECTED=Object.freeze([
  [0xd6bdc8,'fc6fbaa9fa6701a9f85f02a9f65703a9'],
  [0xd636ec,'dab32a94e803583968000036e00b43f9'],
  [0xd6dd4c,'21fbf697e103002ae00316aa508a2a94'],
  [0xd6dd50,'e103002ae00316aa508a2a94e8035439'],
  [0xd6ba10,'5aa3019404000014fe890194e1030091'],
  [0xdd4778,'f44fbea9fd7b01a9fd430091ff8301d1'],
  [0xdd48a4,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xdeffb4,'f44fbea9fd7b01a9fd430091f303012a'],
  [0xfc4fc0,'f657bda9f44f01a9fd7b02a9fd830091']
 ]);
 let logger=null,installed=false,observer=null;
 let seq=0;
 const hooks=[];
 const perThread=new Map();
 let lastReleasePresence=null;

 function log(event,detail={}){
  try{
   if(logger===null)logger=new NativeFunction(
    Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   const payload=JSON.stringify({
    event,build:555,scope:'p4341-autonomous-read-only',
    writes:false,backendCalled:false,nativeSaveModified:false,
    walletModified:false,ownershipModified:false,scoutModified:false,...detail
   });
   logger(4,TAG,Memory.allocUtf8String(payload));
  }catch(_){}
 }
 function bytesHex(bytes){
  if(bytes===null)return '';
  const a=new Uint8Array(bytes),out=[];
  for(const v of a)out.push(v.toString(16).padStart(2,'0'));
  return out.join('');
 }
 function rel(base,address){
  try{return address.sub(base).toString();}catch(_){return 'unknown';}
 }
 function verify(base){
  for(const [off,want] of EXPECTED){
   const got=bytesHex(base.add(off).readByteArray(want.length/2));
   if(got!==want){
    log('fingerprint-rejected',{offset:'0x'+off.toString(16),expected:want,actual:got});
    return false;
   }
  }
  const state=[
   [0x1239854,'d8d9ee97','missionGate1'],
   [0x1239858,'f5030032','p433MissionCapture'],
   [0x1239940,'9dd9ee97','missionGate2'],
   [0xfd5380,'1f2003d5','missionVisible'],
   [0xfd5110,'e1031f2a','announceHidden']
  ];
  for(const [off,want,label] of state){
   const got=bytesHex(base.add(off).readByteArray(4));
   if(got!==want){log('p433-state-rejected',{label,offset:'0x'+off.toString(16),expected:want,actual:got});return false;}
  }
  return true;
 }
 function tid(){try{return Process.getCurrentThreadId();}catch(_){return 0;}}
 function attach(base,off,callbacks){hooks.push(Interceptor.attach(base.add(off),callbacks));}
 function stateFor(threadId){
  let s=perThread.get(threadId);
  if(!s){s={seq:0,clearState:null,lastStageId:null,serializerSeen:false};perThread.set(threadId,s);}
  return s;
 }

 function install(mod){
  if(installed||mod.name!=='libcocos2dcpp.so')return;
  if(Process.arch!=='arm64'||Process.pointerSize!==8){
   log('unsupported-architecture',{arch:Process.arch,pointerSize:Process.pointerSize});return;
  }
  const base=mod.base;
  try{
   if(!verify(base))return;

   attach(base,0xd6bdc8,{
    onEnter(){
     const t=tid(),s=stateFor(t);
     s.seq=++seq;s.clearState=null;s.lastStageId=null;s.serializerSeen=true;
     log('quest-status-serialize-begin',{threadId:t,sequence:s.seq,caller:rel(base,this.returnAddress)});
    }
   });

   attach(base,0xd636ec,{
    onEnter(){
     const t=tid(),s=stateFor(t);
     s.clearState=this.context.x1.toUInt32();
     log('quest-save-clear-state',{threadId:t,sequence:s.seq,clearState:s.clearState});
    }
   });

   attach(base,0xd6dd50,{
    onEnter(){
     const t=tid(),s=stateFor(t);
     s.lastStageId=this.context.x0.toUInt32();
     log('quest-save-last-stage-id',{
      threadId:t,sequence:s.seq,clearState:s.clearState,lastStageId:s.lastStageId
     });
    }
   });

   attach(base,0xdd4778,{
    onEnter(args){
     const t=tid(),s=stateFor(t);
     log('quest-save-dispatch',{
      threadId:t,sequence:s.seq,clearState:s.clearState,lastStageId:s.lastStageId,
      payloadPresent:!args[1].isNull(),caller:rel(base,this.returnAddress)
     });
    }
   });

   attach(base,0xdd48a4,{
    onEnter(args){
     const t=tid(),s=stateFor(t);
     log('quest-result-fetch',{
      threadId:t,sequence:s.seq,clearState:s.clearState,lastStageId:s.lastStageId,
      resultSelector:args[1].toUInt32(),caller:rel(base,this.returnAddress)
     });
    }
   });

   attach(base,0xdeffb4,{
    onEnter(args){
     this.releaseId=args[1].toUInt32();
     this.caller=rel(base,this.returnAddress);
    },
    onLeave(result){
     if(this.releaseId===1){
      log('release-gate-return',{
       releaseId:1,caller:this.caller,unlocked:!!(result.toInt32()&1)
      });
     }
    }
   });

   attach(base,0xfc4fc0,{
    onEnter(args){this.releaseId=args[0].toUInt32();this.caller=rel(base,this.returnAddress);},
    onLeave(result){
     if(this.releaseId!==1)return;
     const present=!!(result.toInt32()&1);
     if(lastReleasePresence===null||present!==lastReleasePresence){
      lastReleasePresence=present;
      log('release-presence-transition',{releaseId:1,caller:this.caller,present});
     }
    }
   });

   installed=true;
   log('probe-ready',{
    installedP433:true,hostFridaRequired:false,
    targets:{
     questStatusSerializer:'0xd6bdc8',clearState:'0xd636ec',
     lastStageId:'0xd6dd50',questSave:'0xdd4778',
     questResult:'0xdd48a4',releaseGate:'0xdeffb4'
    }
   });
  }catch(e){
   while(hooks.length){try{hooks.pop().detach();}catch(_){}}
   log('hook-installation-failed',{reason:String(e&&e.message||e)});
  }
 }

 try{
  observer=Process.attachModuleObserver({onAdded(mod){try{install(mod);}catch(e){
   log('module-observer-callback-failed',{reason:String(e&&e.message||e)});
  }}});
 }catch(e){log('module-observer-failed',{reason:String(e&&e.message||e)});}
})();
