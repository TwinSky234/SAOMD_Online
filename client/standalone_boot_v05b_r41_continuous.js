/* SAOMD EU build555 v0.5b R4.1: BOUNDED read-only GameApi +e0 accessor call-site observation.
 * Scene labels are MANUAL host Logcat marks, not inferred from schedule.
 * No character IDs/names/pointers/credentials/owned inventory or return values read.
 * NEVER modifies memory, native Save, GameApi vector, backend or Scout state.
 */
'use strict';
const VERSION='0.5b-r41';
const TAG=Memory.allocUtf8String('SAOMD_R41');
const MOD_SIZE=40330480;
const ACCESSOR_RVA=0x00dda7f0;
const ACCESSOR_ADD=0x91038000;   // add x0, x0, #0xe0
const ACCESSOR_RET=0xd65f03c0;   // ret
const SITES=Object.freeze([
  0x00b5853c,0x00b59460,0x00cb0154,0x00da8cc4,0x00dac434,
  0x00e90df0,0x00e90fa0,0x00e91590,0x011218c0,0x0112c7dc,
  0x011a7f04,0x011a91fc,0x011aa35c,0x011ac684,0x011b4c40,
  0x011b8d88,0x011b8e70,0x011b9d94,0x013b709c,0x013b8930,
  0x013ba120
]);
const BIN_MS=1000,MAX_EVENTS_PER_BIN=2400,MAX_TOTAL_CALLS=120000,MAX_TRACE_MS=150000;
let observer=null,logFn=null,base=null,accessorHook=null;
let binTimer=null,deadline=null;
let initialized=false,stopped=false,active=false,binNumber=0;
let beginMs=null,binBeginMs=0,current=null,totalCalls=0,totalClassified=0;
const expectedReturns=Object.create(null);
for(const site of SITES)expectedReturns[String(site+4)]='0x'+site.toString(16);

function log(event,detail={}){
  const message='v0.5b-r41 '+JSON.stringify({event,build:555,readOnly:true,
    nativeSaveModified:false,backendWritten:false,globalRosterModified:false,
    scoutEnabled:false,...detail});
  try {
    if(logFn===null)logFn=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
      'int',['int','pointer','pointer']);
    logFn(4,TAG,Memory.allocUtf8String(message));
  } catch(_) {console.log('SAOMD_R41 '+message);}
}
function resetCurrent(){return {observed:0,suppressed:0,capped:false,counts:Object.create(null)};}
function assertOriginalImage(mod){
  if(mod.size!==MOD_SIZE)throw new Error('unexpected-original-module-size');
  const add=mod.base.add(ACCESSOR_RVA).readU32()>>>0;
  const ret=mod.base.add(ACCESSOR_RVA+4).readU32()>>>0;
  if(add!==ACCESSOR_ADD||ret!==ACCESSOR_RET)
    throw new Error('original-vector-accessor-opcodes-mismatch');
  if(SITES.length!==21||new Set(SITES).size!==21)
    throw new Error('expected-21-distinct-sites');
  // Pin all 21 old executable direct BL instructions, including their target.
  for(const site of SITES){
    const word=mod.base.add(site).readU32()>>>0;
    if((word>>>26)!==0x25)throw new Error('expected-direct-bl-mismatch');
    let imm=word&0x03ffffff;
    if(imm&0x02000000)imm-=0x04000000;
    if(site+imm*4!==ACCESSOR_RVA)
      throw new Error('direct-bl-target-mismatch');
  }
}
function flushBin(reason){
  if(current===null)return;
  const end=Date.now();
  const sites=Object.keys(current.counts).map(site=>({site,calls:current.counts[site]}));
  log('aggregate-bin',{index:++binNumber,beginElapsedMs:binBeginMs-beginMs,
    elapsedMs:end-beginMs,durationMs:end-binBeginMs,observed:current.observed,
    suppressed:current.suppressed,capped:current.capped,reason,sites});
  current=null;
}
function finish(reason){
  if(stopped)return;
  stopped=true;active=false;
  for(const t of [binTimer,deadline])if(t!==null)clearTimeout(t);
  binTimer=deadline=null;
  if(accessorHook!==null){accessorHook.detach();accessorHook=null;}
  if(observer!==null){observer.detach();observer=null;}
  flushBin(reason);
  log('trace-finished',{reason,binsCompleted:binNumber,totalCalls,totalClassified,
    totalSuppressed:totalCalls-totalClassified,elapsedMs:beginMs===null?0:Date.now()-beginMs,
    note:'Continuous accessor observation only; cached UI accesses are not excluded.'});
}
function rotateBin(){
  binTimer=null;
  if(stopped)return;
  if(Date.now()-beginMs>=MAX_TRACE_MS){finish('overall-time-cap');return;}
  flushBin('bin-complete');
  current=resetCurrent();binBeginMs=Date.now();
  binTimer=setTimeout(rotateBin,BIN_MS);
}
function onCall(returnAddress){
  if(!active||current===null)return;
  // Also enforce elapsed time on callbacks when the timer has not yet been serviced.
  if(Date.now()-beginMs>=MAX_TRACE_MS){finish('overall-time-cap');return;}
  totalCalls++;
  if(current.observed>=MAX_EVENTS_PER_BIN){
    current.suppressed++;current.capped=true;
  }else{
    current.observed++;totalClassified++;
    let site='unclassified-return';
    try{
      if(returnAddress.compare(base)>=0&&returnAddress.compare(base.add(MOD_SIZE))<0){
        const ret=returnAddress.sub(base).toUInt32();
        site=expectedReturns[String(ret)]||'unrecognized-internal-return';
      }else site='external-return';
    }catch(_){site='unclassified-return';}
    current.counts[site]=(current.counts[site]||0)+1;
  }
  if(totalCalls>=MAX_TOTAL_CALLS)finish('total-call-cap');
}
function startContinuous(){
  current=resetCurrent();binBeginMs=beginMs;active=true;
  try{
    accessorHook=Interceptor.attach(base.add(ACCESSOR_RVA),{
      onEnter(){onCall(this.returnAddress);}
    });
  }catch(_){
    active=false;current=null;
    log('trace-unavailable',{reason:'accessor-interceptor-attach-failed'});
    finish('hook-error');return;
  }
  binTimer=setTimeout(rotateBin,BIN_MS);
  deadline=setTimeout(()=>finish('overall-time-cap'),MAX_TRACE_MS);
}
function moduleAdded(mod){
  if(stopped||base!==null||mod.name!=='libcocos2dcpp.so')return;
  try {assertOriginalImage(mod);}catch(e){
    log('trace-unavailable',{reason:String(e.message||'module-validation-failed')});
    finish('module-guard-failed');return;
  }
  base=mod.base;beginMs=Date.now();
  log('trace-started',{moduleSize:mod.size,verifiedDirectCallers:SITES.length,
    accessorRva:'0x'+ACCESSOR_RVA.toString(16),
    binMs:BIN_MS,continuous:true,maxTotalCalls:MAX_TOTAL_CALLS,
    maxEventsPerBin:MAX_EVENTS_PER_BIN,maxTraceMs:MAX_TRACE_MS,
    instructionCheck:'accessor-and-21-direct-callers',
    navigation:'Record ACTUAL Town/Party/MemberSelection/TownReturn scene markers in Android Logcat.',
    note:'No character pointers, values, ids or account data are inspected.'});
  startContinuous();
}
rpc.exports={
  init(stage){
    if(initialized||stopped)return;
    initialized=true;
    log('script-init',{stage:String(stage),arch:Process.arch,pointerSize:Process.pointerSize});
    if(Process.arch!=='arm64'||Process.pointerSize!==8){
      log('trace-unavailable',{reason:'unexpected-architecture'});finish('architecture-guard-failed');return;
    }
    try{observer=Process.attachModuleObserver({onAdded:moduleAdded});
      // onAdded can be synchronous for modules already loaded before observer registration.
      if(stopped&&observer!==null){observer.detach();observer=null;}
    }
    catch(_){log('trace-unavailable',{reason:'module-observer-failed'});finish('observer-error');}
  },
  dispose(){finish('script-dispose');}
};
