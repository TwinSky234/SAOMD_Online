/* R5 K1: TEMPORARY, boot-time original DummyDriver character-construction test.
 *
 * PURPOSE: tell whether the original game's common native UI sources follow a
 * TRUE one-character constructor roster, rather than endlessly filtering a
 * generated 952-character roster per screen.
 *
 * This agent is a standalone replacement for the PREVIOUS R4.4 embedded
 * Frida Gadget script, NOT an additive hot-injection into an already running
 * 952-character game process. A NEW launch before DummyDriver initializes is
 * mandatory. Do not combine it with the old R5 combined-source pilot.
 *
 * ORIGINAL build555 native code independently verified against the complete
 * historical ARM64 ELF SHA256 71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952:
 *
 *   0x12BE088  MOV W1,#1               select original character source rows
 *   0x12BE104  BL 0xB31CF4            original character master lookup
 *   0x12BE108  MOV X26,X0             master lookup result
 *   0x12BE10C  CBZ X26,0x12BEC38      ORIGINAL missing-master/skip branch
 *   0x12BEC2C/30/34                 increment local owned ID ONLY after creation
 *   0x12BEC38                         advance source row
 *
 * ONLY at return address 0x12BE108, make all original *non-11001* master lookup
 * results NULL. The native original CBZ then takes its EXISTING skip branch.
 * The only surviving successful object is genuine catalogue master11001; it
 * becomes local native ID1 (NOT old offline ID71). No character.bin change, no
 * raw +0x70 protected Level write, no native vector pointer surgery or API call.
 *
 * THIS IS AN OFFLINE ROSTER PILOT, NOT the eventual authenticated N-owner model.
 * Its generated Kirito retains original DummyDriver Level70 intentionally.
 */
'use strict';
const VERSION='r5-p43-authenticated-original-owned-boot';
const SIZE=40330480,STARTER=11001,EXPECTED_SOURCE_ROWS=954;
const TAG=Memory.allocUtf8String('SAOMD_R5K1');
const R=Object.freeze({
  masterLookup:0x00b31cf4,sourceReturn:0x012be108,
  loopEnd:0x012bec44,globalAccessor:0x00dda7f0
});
const PROOF=Object.freeze([
 [0x012be088,0x320003e1],[0x012be08c,0x97ffff54],
 [0x012be0f8,0xb94002bc],[0x012be100,0x2a1c03e1],
 [0x012be104,0x97e1cefc],[0x012be108,0xaa0003fa],
 [0x012be10c,0xb400597a],[0x012bec2c,0xb94077e8],
 [0x012bec30,0x11000508],[0x012bec34,0xb90077e8],
 [0x012bec38,0x910012b5],[0x012bec3c,0xeb1802bf],
 [0x012bec40,0x54ffa5c1],[0x012bec44,0x52800148],
 [0x00b31cf4,0xa9be4ff4],
 [0x00dda7f0,0x91038000],[0x00dda7f4,0xd65f03c0]
]);
const GETTER_CALLERS=Object.freeze([
  0x00b5853c,0x00b59460,0x00cb0154,0x00da8cc4,0x00dac434,
  0x00e90df0,0x00e90fa0,0x00e91590,0x011218c0,0x0112c7dc,
  0x011a7f04,0x011a91fc,0x011aa35c,0x011ac684,0x011b4c40,
  0x011b8d88,0x011b8e70,0x011b9d94,0x013b709c,0x013b8930,
  0x013ba120
]);
let base=null,observer=null,masterHook=null,loopHook=null,accessorHook=null;
let androidLog=null,disposed=false,initialized=false,run=0,lastComplete=null;
let bootPlan=null,bootPlanLocked=false;
let current={attempts:0,starter:0,accepted:0,skipped:0,alreadyMissing:0,
 forcedNull:0,wantedMissing:0,localWriteFailures:0};
const acceptedMasters=new Set();
const seenSites=Object.create(null);
function log(event,detail={}){
  // Only hardcoded/statistical information. No dynamic pointers, credentials,
  // character names, game saves, native master contents or backend endpoints.
  const message='v0.5b-'+VERSION+' '+JSON.stringify({
    event,build:555,sourceOnlyBootFilter:true,
    gameApiVectorDirectlyModified:false,
    originalMasterAssetModified:false,
    originalLevelOverridden:false,backendCalled:false,
    scoutEnabled:false,chargedDrawsEnabled:false,...detail
  });
  try{
    if(!androidLog)androidLog=new NativeFunction(
      Module.getGlobalExportByName('__android_log_write'),
      'int',['int','pointer','pointer']);
    androidLog(4,TAG,Memory.allocUtf8String(message));
  }catch(_){console.log('SAOMD_R5K1 '+message);}
}
function targetOfBl(word,at){
  if(((word&0xfc000000)>>>0)!==0x94000000)return null;
  let imm=word&0x03ffffff;
  if(imm&0x02000000)imm-=0x04000000;
  return at+imm*4;
}
function guardOriginal(mod){
  if(Process.arch!=='arm64'||Process.pointerSize!==8||mod.size!==SIZE)
    throw Error('not pinned original ARM64 build555 module');
  for(const [rva,word] of PROOF){
    if((mod.base.add(rva).readU32()>>>0)!==(word>>>0))
      throw Error('original DummyDriver/lookup/loop opcode mismatch at 0x'+rva.toString(16));
  }
  if(targetOfBl(mod.base.add(0x012be104).readU32()>>>0,0x012be104)!==R.masterLookup||
     targetOfBl(mod.base.add(0x012be08c).readU32()>>>0,0x012be08c)!==0x012bdddc)
    throw Error('original character selector/master BL target mismatch');
  if(GETTER_CALLERS.length!==21||new Set(GETTER_CALLERS).size!==21)
    throw Error('unexpected original vector accessor caller list');
  for(const rva of GETTER_CALLERS){
    if(targetOfBl(mod.base.add(rva).readU32()>>>0,rva)!==R.globalAccessor)
      throw Error('original global character vector caller mismatch');
  }
}
function scopedOriginalMasterLookup(baseRef,args,ret){
  // Deliberately no registration, allocation, original native object write or
  // broad master-lookup override. Current original loader PC is essential.
  if(!ret.equals(baseRef.add(R.sourceReturn)))return null;
  return args[1].toUInt32();
}
function resolveBootPlan(){
  if(bootPlanLocked)return bootPlan;
  bootPlanLocked=true;
  try{
    const provider=globalThis.SAOMDR5BootOwnedProfileProvider;
    if(!provider||typeof provider.current!=='function')throw Error('provider unavailable');
    const raw=provider.current();
    if(!raw||raw.scope!=='r5-authenticated-original-boot-plan-v1'||
       raw.build!==555||raw.complete!==true||!Array.isArray(raw.entries)||
       raw.entries.length<1||raw.entries.length>4096)
      throw Error('invalid authenticated boot plan');
    const byMaster=new Map(),locals=new Set(),backend=new Set();
    for(const row of raw.entries){
      if(!row||!Number.isSafeInteger(row.masterId)||row.masterId<1||
         !Number.isSafeInteger(row.localId)||row.localId<1||
         row.localId>0x7fffffff||
         !Number.isSafeInteger(row.backendOwnedId)||row.backendOwnedId<1||
         byMaster.has(row.masterId)||locals.has(row.localId)||
         backend.has(row.backendOwnedId))
        throw Error('invalid authenticated boot identity');
      byMaster.set(row.masterId,Object.freeze({
        masterId:row.masterId,localId:row.localId,backendOwnedId:row.backendOwnedId
      }));
      locals.add(row.localId);backend.add(row.backendOwnedId);
    }
    const starter=byMaster.get(STARTER);
    if(!starter||starter.localId!==1)
      throw Error('authenticated boot starter identity invalid');
    bootPlan=Object.freeze({
      scope:raw.scope,entries:Object.freeze([...byMaster.values()]),byMaster,
      compatibilityMode:String(raw.compatibilityMode||'unspecified')
    });
    log('authenticated-original-boot-plan-ready',{
      ownedCount:bootPlan.entries.length,
      compatibilityMode:bootPlan.compatibilityMode,
      starterLocalId:starter.localId
    });
  }catch(_){
    bootPlan=null;
    log('authenticated-original-boot-plan-unavailable',{
      fallback:'proven-kirito-only'
    });
  }
  return bootPlan;
}
function attachPilot(mod){
  guardOriginal(mod);base=mod.base;
  masterHook=Interceptor.attach(base.add(R.masterLookup),{
    onEnter(args){
      this.sourceMaster=scopedOriginalMasterLookup(base,args,this.returnAddress);
      this.callerSp=this.sourceMaster===null?null:this.context.sp;
      this.plan=this.sourceMaster===null?null:resolveBootPlan();
    },
    onLeave(retval){
      const id=this.sourceMaster;
      if(!Number.isSafeInteger(id)||disposed)return;
      current.attempts++;
      const plan=this.plan;
      const row=plan&&plan.byMaster.get(id);
      if(row&&!acceptedMasters.has(id)){
        if(retval.isNull()){
          current.wantedMissing++;current.alreadyMissing++;current.skipped++;
          return;
        }
        try{
          if(!this.callerSp)throw Error('caller stack unavailable');
          // Original 0x12BE144 loads this exact caller stack slot and
          // 0x12BE148 writes it to UserCharacter+0x10. The game then executes
          // its complete original construction/hydration/bookkeeping chain.
          this.callerSp.add(0x74).writeS32(row.localId);
        }catch(_){
          current.localWriteFailures++;current.skipped++;
          retval.replace(ptr(0));current.forcedNull++;
          return;
        }
        acceptedMasters.add(id);current.accepted++;
        if(id===STARTER)current.starter++;
        return;
      }
      if(!plan&&id===STARTER&&current.starter===0){
        if(!retval.isNull()){current.starter++;current.accepted++;}
        else current.alreadyMissing++;
        return; // Fail-closed fallback retains the proven K1 baseline.
      }
      current.skipped++;
      if(retval.isNull())current.alreadyMissing++;
      else{
        retval.replace(ptr(0));
        current.forcedNull++;
      }
    }
  });
  // This original instruction is reached after the selected type=1 source
  // vector's last row, before the native loader's subsequent bookkeeping.
  loopHook=Interceptor.attach(base.add(R.loopEnd),{
    onEnter(){
      if(disposed)return;
      const expected=bootPlan?bootPlan.entries.length:1;
      const valid=current.attempts===EXPECTED_SOURCE_ROWS&&
        current.starter===1&&current.accepted===expected&&
        current.skipped===EXPECTED_SOURCE_ROWS-expected&&
        current.wantedMissing===0&&current.localWriteFailures===0;
      lastComplete={
        run:++run,attempts:current.attempts,starter:current.starter,
        accepted:current.accepted,expectedAuthenticatedOwnedCount:expected,
        skipped:current.skipped,forcedNull:current.forcedNull,
        alreadyMissing:current.alreadyMissing,wantedMissing:current.wantedMissing,
        localWriteFailures:current.localWriteFailures,
        authenticatedOwnedBoot:!!bootPlan,
        compatibilityMode:bootPlan?bootPlan.compatibilityMode:'proven-kirito-only',
        exactOriginalSourceShape:valid
      };
      log('dummy-construction-loop-complete',lastComplete);
      // acceptedMasters is scoped to ONE original 954-row constructor
      // generation. The game legitimately executes this DummyDriver pass again
      // for a new GameApi/scene after battle. Keeping prior masters here would
      // filter every authenticated owner from the next generation and leave an
      // empty native roster. Reset only after the original loop-end boundary.
      acceptedMasters.clear();
      current={attempts:0,starter:0,accepted:0,skipped:0,alreadyMissing:0,
       forcedNull:0,wantedMissing:0,localWriteFailures:0};
    }
  });
  // Count ONLY the actual game's existing GameApi+0xE0 std::vector,
  // at already-proven original direct caller RVAs. This is NOT a UI hook.
  // Device screenshots/scene markers are still needed to attribute Party/Town.
  accessorHook=Interceptor.attach(base.add(R.globalAccessor),{
    onEnter(){
      let site=null;
      try{
        const rva=this.returnAddress.sub(base).toUInt32()-4;
        if(GETTER_CALLERS.includes(rva))site=rva;
      }catch(_){}
      this.pinnedSite=site;
    },
    onLeave(retval){
      const site=this.pinnedSite;
      if(disposed||site===null||!lastComplete||
         !lastComplete.exactOriginalSourceShape||seenSites[site])return;
      try{
        if(retval.isNull())return;
        const begin=retval.readPointer(),end=retval.add(8).readPointer();
        if(begin.isNull()||end.compare(begin)<0||
           end.compare(begin.add(4096*8))>0)return;
        const bytes=end.sub(begin).toUInt32();
        if(bytes%8)return;
        const count=bytes/8;
        let firstLocalId=null,starterSeen=false,uniqueLocals=true;
        const locals=new Set();
        for(let i=0;i<count;i++){
          const character=begin.add(i*8).readPointer();
          if(character.isNull())continue;
          const localId=character.add(0x10).readS32();
          if(i===0)firstLocalId=localId;
          if(locals.has(localId))uniqueLocals=false;
          locals.add(localId);
          try{
            const masterRead=new NativeFunction(base.add(0x00b2c9d0),'int',['pointer']);
            if(masterRead(character.add(0x18))===STARTER)starterSeen=true;
          }catch(_){}
        }
        seenSites[site]=true;
        log('shared-original-character-vector-read',{
          siteRva:'0x'+site.toString(16),globalNativeCount:count,
          firstLocalId,starterSeen,uniqueLocals,
          expectedAuthenticatedOwnedCount:lastComplete.expectedAuthenticatedOwnedCount,
          authenticatedOwnedCountMatches:
            count===lastComplete.expectedAuthenticatedOwnedCount
        });
      }catch(_){ /* No speculative native memory reads when vector is changing. */ }
    }
  });
  log('filter-attached',{
    originalMasterLookupRva:'0xb31cf4',onlyOriginalCallReturn:'0x12be108',
    expectedSourceRows:EXPECTED_SOURCE_ROWS,starterMasterId:STARTER,
    note:'P4.3 admits only same-account cached authenticated owners through the complete ORIGINAL constructor; fallback remains K1-only.'
  });
}
function dispose(){
  if(disposed)return;
  disposed=true;
  for(const hook of [accessorHook,loopHook,masterHook]){
    if(hook)try{hook.detach();}catch(_){}
  }
  if(observer)try{observer.detach();}catch(_){}
  accessorHook=loopHook=masterHook=observer=null;
  log('pilot-detached',{
    nativeRosterAlreadyConstructedMayRemain:true,
    lastComplete,lastCompletionWasActualUiObservation:false
  });
}
rpc.exports={
  init(stage){
    if(initialized||disposed)return;
    initialized=true;
    log('pilot-init',{stage:String(stage)});
    if(Process.arch!=='arm64'||Process.pointerSize!==8){
      log('pilot-unavailable',{reason:'wrong-architecture'});dispose();return;
    }
    try{
      observer=Process.attachModuleObserver({
        onAdded(mod){
          if(disposed||base!==null||mod.name!=='libcocos2dcpp.so')return;
          try{attachPilot(mod);}
          catch(e){
            log('pilot-unavailable',{reason:String(e.message||'original-guard-failed')});
            dispose();
          }
        }
      });
      if(disposed&&observer){observer.detach();observer=null;}
    }catch(_){log('pilot-unavailable',{reason:'module-observer-failed'});dispose();}
  },
  status(){
    return {version:VERSION,filterHookAttached:!!masterHook&&!disposed,
      completedRun:lastComplete,starterMasterId:STARTER,
      bootPlanReady:!!bootPlan,bootPlanLocked,
      expectedAuthenticatedOwnedCount:bootPlan?bootPlan.entries.length:1,
      partyCompatibilityRecovery:!!bootPlan,
      kiritoLevelChangeApplied:false,backendWritten:false,deviceVerified:false};
  },
  dispose
};
