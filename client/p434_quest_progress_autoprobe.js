/*
 * P4.34 AUTONOMOUS read-only quest/release probe for original SAOMD EU build555.
 *
 * This file is appended to the already-proven P4.20 autonomous Gadget boot
 * script. The installed Gadget config is script-mode, so no PC Frida/listen
 * connection is required or expected.
 *
 * Observation only:
 * - no native function replacement
 * - no argument/return mutation
 * - no backend call
 * - no save/wallet/ownership/Scout write
 */
'use strict';
(()=>{
 const TAG=Memory.allocUtf8String('SAOMD_P434');
 const EXPECTED=Object.freeze([
  [0xdd54e8,'fc6fbaa9fa6701a9f85f02a9f65703a9'],
  [0xdd48a4,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xdea8a4,'f85fbca9f65701a9f44f02a9fd7b03a9'],
  [0xdeffb4,'f44fbea9fd7b01a9fd430091f303012a'],
  [0xfc4fc0,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xfc50e8,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xba3f5c,'e0030032c0035fd6']
 ]);
 const MISSION_RETURNS=new Set(['0x1239858','0x1239944']);
 let logger=null,installed=false,observer=null,lastQuest=null;
 const hooks=[];

 function log(event,detail={}){
  try{
   if(logger===null)logger=new NativeFunction(
    Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   const payload=JSON.stringify({
    event,build:555,scope:'p434-autonomous-read-only',
    writes:false,backendCalled:false,nativeSaveModified:false,
    walletModified:false,ownershipModified:false,scoutModified:false,...detail
   });
   logger(4,TAG,Memory.allocUtf8String(payload));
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
 function verify(base){
  for(const [off,want] of EXPECTED){
   const got=hex(base.add(off).readByteArray(want.length/2));
   if(got!==want){
    log('fingerprint-rejected',{offset:'0x'+off.toString(16),expected:want,actual:got});
    return false;
   }
  }
  const gate1=hex(base.add(0x1239854).readByteArray(4));
  const click=hex(base.add(0x1239858).readByteArray(4));
  const gate2=hex(base.add(0x1239940).readByteArray(4));
  const missionVisible=hex(base.add(0xfd5380).readByteArray(4));
  const announceHidden=hex(base.add(0xfd5110).readByteArray(4));
  if(gate1!=='d8d9ee97'||click!=='f5030032'||gate2!=='9dd9ee97'||
     missionVisible!=='1f2003d5'||announceHidden!=='e1031f2a'){
   log('p433-state-rejected',{gate1,click,gate2,missionVisible,announceHidden});
   return false;
  }
  return true;
 }
 function attach(base,off,callbacks){hooks.push(Interceptor.attach(base.add(off),callbacks));}

 function install(mod){
  if(installed||mod.name!=='libcocos2dcpp.so')return;
  if(Process.arch!=='arm64'||Process.pointerSize!==8){
   log('unsupported-architecture',{arch:Process.arch,pointerSize:Process.pointerSize});
   return;
  }
  const base=mod.base;
  try{
   if(!verify(base))return;

   attach(base,0xdd54e8,{
    onEnter(args){
     const questId=args[1].toUInt32();
     const difficulty=args[2].toUInt32()&0xff;
     lastQuest={questId,difficulty,at:Date.now()};
     log('quest-detail',{questId,difficulty,caller:rel(base,this.returnAddress)});
    }
   });

   attach(base,0xdd48a4,{
    onEnter(args){
     log('quest-result-fetch',{
      questResultId:args[1].toUInt32(),
      selectedQuestId:lastQuest?lastQuest.questId:null,
      selectedDifficulty:lastQuest?lastQuest.difficulty:null,
      selectionAgeMs:lastQuest?Math.max(0,Date.now()-lastQuest.at):null,
      caller:rel(base,this.returnAddress)
     });
    }
   });

   attach(base,0xdea8a4,{
    onEnter(){
     log('cleared-quests-fetch',{
      selectedQuestId:lastQuest?lastQuest.questId:null,
      caller:rel(base,this.returnAddress)
     });
    }
   });

   attach(base,0xdeffb4,{
    onEnter(args){
     this.releaseId=args[1].toUInt32();
     this.caller=rel(base,this.returnAddress);
     this.report=(this.releaseId===1||MISSION_RETURNS.has(this.caller));
     if(this.report)log('release-gate-enter',{
      releaseId:this.releaseId,caller:this.caller,
      missionCallsite:MISSION_RETURNS.has(this.caller)
     });
    },
    onLeave(result){
     if(this.report)log('release-gate-return',{
      releaseId:this.releaseId,caller:this.caller,
      missionCallsite:MISSION_RETURNS.has(this.caller),
      unlocked:!!(result.toInt32()&1)
     });
    }
   });

   attach(base,0xfc4fc0,{
    onEnter(args){
     this.releaseId=args[0].toUInt32();
     this.caller=rel(base,this.returnAddress);
    },
    onLeave(result){
     if(this.releaseId===1)log('release-presence',{
      releaseId:1,caller:this.caller,present:!!(result.toInt32()&1)
     });
    }
   });

   attach(base,0xfc50e8,{
    onEnter(args){
     this.releaseId=args[0].toUInt32();
     this.caller=rel(base,this.returnAddress);
    },
    onLeave(result){
     if(this.releaseId===1)log('function-lock',{
      releaseId:1,caller:this.caller,locked:!!(result.toInt32()&1)
     });
    }
   });

   attach(base,0xba3f5c,{
    onEnter(){this.caller=rel(base,this.returnAddress);},
    onLeave(result){
     if(this.caller==='0xfc4ff0')log('release-driver-mode',{
      caller:this.caller,offlineBranch:!!(result.toInt32()&1)
     });
    }
   });

   installed=true;
   log('probe-ready',{
    libcocosSize:mod.size,
    installedP433:true,
    hostFridaRequired:false,
    targets:{
     fetchQuestDetail:'0xdd54e8',fetchQuestResult:'0xdd48a4',
     fetchClearedQuestKeyList:'0xdea8a4',releaseGate:'0xdeffb4'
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
