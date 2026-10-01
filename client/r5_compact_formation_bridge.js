/* P4.4 formation/battle compact-ID bridge for original build555.
 *
 * Static pinned-original ELF audit:
 *   0xDDAC2C = central formation-record lookup, 24 direct callers.
 *              Searches GameApi+0xF8 then GameApi+0x110 by record id.
 *   0xDDAED0 = GameApi+0xF8 formation-vector accessor, 21 direct callers.
 *   formation character local-ID fields = +0x10,+0x14,+0x18,+0x1C,+0x20,+0x24.
 *
 * Before any original caller consumes a formation record, translate ONLY
 * legacy values that exactly equal a currently authenticated owner's
 * backendOwnedId into that owner's canonical compact native localId.
 * Already-compact IDs, zero fields and unknown/non-owned IDs are untouched.
 *
 * This is deliberately generic: Alice is not special. A third/fourth/etc.
 * owner published to SAOMDR5CompactNativeRegistry is handled identically.
 *
 * Native memory is changed only in the in-process formation record fields.
 * No raw native-save bytes are edited, no save API is invoked, no backend
 * write occurs, no Scout charge occurs, and no UserCharacter object identity
 * is rewritten here.
 */
'use strict';
globalThis.SAOMDR5CompactFormationBridge=(()=>{
 const SIZE=40330480,MAX_RECORDS=4096;
 const TAG=Memory.allocUtf8String('SAOMD_COMPACT_FORMATION');
 const RV=Object.freeze({lookup:0x00ddac2c,vectorF8:0x00ddaed0});
 const FIELDS=Object.freeze([0x10,0x14,0x18,0x1c,0x20,0x24]);
 let observer=null,lookupHook=null,vectorHook=null,base=null,disposed=false;
 let busy=false,recordsSeen=0,fieldsTranslated=0,unknownSeen=0,logFn=null;
 function log(event,detail={}){
  const payload=JSON.stringify({event,build:555,
   policy:'compact-native-local-id-v1',
   backendWritten:false,nativeSaveApiInvoked:false,
   userCharacterIdRewritten:false,...detail});
  try{
   if(!logFn)logFn=new NativeFunction(
    Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   logFn(4,TAG,Memory.allocUtf8String(payload));
  }catch(_){try{console.log('SAOMD_COMPACT_FORMATION '+payload);}catch(_){}}
 }
 function registry(){
  const r=globalThis.SAOMDR5CompactNativeRegistry;
  if(!r||typeof r.translate!=='function'||typeof r.status!=='function')return null;
  const s=r.status();
  return s&&s.ready&&s.policy==='compact-native-local-id-v1'?r:null;
 }
 function normalizeRecord(record,source,formationId=null){
  if(disposed||busy||!record||record.isNull())return 0;
  const r=registry();if(!r)return 0;
  busy=true;let changed=0;
  try{
   recordsSeen++;
   for(const offset of FIELDS){
    let value;
    try{value=record.add(offset).readS32();}catch(_){continue;}
    if(value===0)continue;
    const t=r.translate(value);
    if(!t)continue;
    if(t.changed){
     record.add(offset).writeS32(t.value);
     if(record.add(offset).readS32()!==t.value)
      throw Error('formation compact local-ID write did not read back');
     changed++;fieldsTranslated++;
     log('formation-local-id-translated',{
      source,formationId,fieldOffset:'0x'+offset.toString(16),
      masterId:t.masterId,fromLegacyBackendOwnedId:value,toCompactLocalId:t.value
     });
    }else if(t.kind==='unknown'&&unknownSeen<24){
     unknownSeen++;
     log('formation-nonowned-or-unknown-id-left-unchanged',{
      source,formationId,fieldOffset:'0x'+offset.toString(16),value
     });
    }
   }
  }finally{busy=false;}
  return changed;
 }
 function normalizeVector(header,source){
  if(disposed||busy||!header||header.isNull()||!registry())return 0;
  let begin,end;
  try{begin=header.readPointer();end=header.add(Process.pointerSize).readPointer();}
  catch(_){return 0;}
  if(begin.isNull()&&end.isNull())return 0;
  if(begin.isNull()||end.isNull())return 0;
  let bytes;
  try{bytes=end.sub(begin).toInt32();}catch(_){return 0;}
  if(bytes<0||bytes%Process.pointerSize!==0)return 0;
  const count=bytes/Process.pointerSize;
  if(count<0||count>MAX_RECORDS)return 0;
  let changes=0;
  for(let i=0;i<count;i++){
   let record;
   try{record=begin.add(i*Process.pointerSize).readPointer();}catch(_){continue;}
   if(record&&!record.isNull())changes+=normalizeRecord(record,source,null);
  }
  if(changes>0)log('formation-vector-canonicalized',{source,count,changes});
  return changes;
 }
 function attach(mod){
  if(Process.arch!=='arm64'||Process.pointerSize!==8||mod.size!==SIZE)
   throw Error('formation bridge pinned build555 ARM64 mismatch');
  base=mod.base;
  lookupHook=Interceptor.attach(base.add(RV.lookup),{
   onEnter(args){this.formationId=this.context.w1.toUInt32();},
   onLeave(record){
    try{normalizeRecord(record,'central-lookup',this.formationId);}
    catch(e){log('formation-translation-blocked',{source:'central-lookup',
     reason:String(e.message||e)});}
   }
  });
  vectorHook=Interceptor.attach(base.add(RV.vectorF8),{
   onLeave(header){
    try{normalizeVector(header,'formation-vector-f8');}
    catch(e){log('formation-translation-blocked',{source:'formation-vector-f8',
     reason:String(e.message||e)});}
   }
  });
  log('compact-formation-bridge-attached',{
   centralLookupRva:'0xddac2c',centralLookupDirectCallers:24,
   formationVectorRva:'0xddaed0',formationVectorDirectCallers:21,
   characterIdFields:FIELDS.map(x=>'0x'+x.toString(16))
  });
 }
 function arm(){
  if(disposed||observer||lookupHook||vectorHook)return;
  observer=Process.attachModuleObserver({onAdded(mod){
   if(disposed||base||mod.name!=='libcocos2dcpp.so')return;
   try{attach(mod);}catch(e){log('compact-formation-bridge-unavailable',{
    reason:String(e.message||e)});}
  }});
 }
 function dispose(){
  disposed=true;
  for(const h of [vectorHook,lookupHook,observer])if(h)try{h.detach();}catch(_){}
  vectorHook=lookupHook=observer=null;base=null;
 }
 return Object.freeze({arm,dispose,status(){return Object.freeze({
  armed:!!lookupHook&&!!vectorHook&&!disposed,disposed,recordsSeen,
  fieldsTranslated,unknownSeen,centralLookupDirectCallers:24,
  formationVectorDirectCallers:21,formationFieldCount:FIELDS.length,
  genericFutureOwners:true,policy:'compact-native-local-id-v1'
 });}});
})();