/* P4.4-D1 READ-ONLY formation local-ID tracer.
 *
 * Device evidence after compact-ID migration shows Party-open still crashes
 * while a translated tombstone register carries legacy Alice ID 68997.
 * This tracer observes the original build555 formation-adjacent routine that
 * compares three stored local-owned IDs against UserCharacter+0x10.
 *
 * NO register replacement, native save write, backend write, Party mutation,
 * roster mutation, Scout enablement or network action occurs here.
 */
'use strict';
globalThis.SAOMDR5PartyLocalIdTrace=(()=>{
 const SIZE=40330480,TAG=Memory.allocUtf8String('SAOMD_P4_PARTY_TRACE');
 const RVA=Object.freeze({refs:0x00e90f80,candidate:0x00e90fc8});
 let observer=null,refsHook=null,candidateHook=null,disposed=false;
 let logFn=null,refsCount=0,candidateCount=0;
 function log(event,detail={}){
  const msg=JSON.stringify({event,build:555,readOnly:true,
   nativeSaveWritten:false,backendWritten:false,partyMutated:false,...detail});
  try{
   if(!logFn)logFn=new NativeFunction(
    Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   logFn(4,TAG,Memory.allocUtf8String(msg));
  }catch(_){try{console.log('SAOMD_P4_PARTY_TRACE '+msg);}catch(_){}}
 }
 function u32(v){try{return v.toUInt32();}catch(_){return null;}}
 function attach(mod){
  if(Process.arch!=='arm64'||Process.pointerSize!==8||mod.size!==SIZE)
   throw Error('not pinned build555 ARM64 module');
  refsHook=Interceptor.attach(mod.base.add(RVA.refs),{
   onEnter(){
    if(disposed||refsCount>=12)return;
    refsCount++;
    const a=u32(this.context.w23),b=u32(this.context.w24),c=u32(this.context.w25);
    log('formation-local-refs-observed',{
     sequence:refsCount,slotLikeIds:[a,b,c],
     containsLegacyAlice68997:[a,b,c].includes(68997),
     containsCompactAlice2:[a,b,c].includes(2)
    });
   }
  });
  candidateHook=Interceptor.attach(mod.base.add(RVA.candidate),{
   onEnter(){
    if(disposed||candidateCount>=24)return;
    candidateCount++;
    let localId=null;
    try{
     const p=this.context.x20;
     if(p&&!p.isNull())localId=p.add(0x10).readS32();
    }catch(_){}
    log('formation-roster-candidate-observed',{
     sequence:candidateCount,localId,
     isLegacyAlice68997:localId===68997,
     isCompactAlice2:localId===2
    });
   }
  });
  log('formation-trace-attached',{
   refsRva:'0xe90f80',candidateRva:'0xe90fc8'
  });
 }
 function arm(){
  if(disposed||observer||refsHook||candidateHook)return;
  try{
   observer=Process.attachModuleObserver({onAdded(mod){
    if(disposed||refsHook||mod.name!=='libcocos2dcpp.so')return;
    try{attach(mod);}catch(e){log('formation-trace-unavailable',{reason:String(e.message||e)});}
   }});
  }catch(e){log('formation-trace-unavailable',{reason:'module-observer-failed'});}
 }
 function dispose(){
  disposed=true;
  for(const h of [candidateHook,refsHook,observer])if(h)try{h.detach();}catch(_){}
  candidateHook=refsHook=observer=null;
 }
 return Object.freeze({arm,dispose,status(){return Object.freeze({
  armed:!!refsHook&&!disposed,readOnly:true,refsCount,candidateCount
 });}});
})();