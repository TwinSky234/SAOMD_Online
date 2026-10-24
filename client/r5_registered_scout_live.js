/* Scout-first SAOMD build555 original UI bridge for REGISTERED accounts only.
 *
 * Never capture/merge the old DummyDriver 952. Transport is injected ONLY by
 * an authenticated local host or a reviewed original Android account bridge;
 * no default network/credential path exists in this source. The native game's
 * character Scout confirm callback is the only intended paid action.
 *
 * The original Scout result event may update native objects; that is NOT
 * assumed to prove persistence. Draw intent remains pending until the original
 * registered backend snapshot AND native N-owned roster independently agree.
 */
'use strict';
globalThis.SAOMDR5RegisteredScoutMode=true;
globalThis.SAOMDScoutLive=(()=>{
 const BANNER='personal-client555',CLIENT_BANNER=555001;
 const valid=(x,min=0,max=2147483647)=>Number.isSafeInteger(x)&&x>=min&&x<=max;
 function diagnostic(payload){
  try{send(payload);}catch(_){}
  try{
   if(typeof globalThis.SAOMDM8ScoutEvent==='function')
    globalThis.SAOMDM8ScoutEvent(payload.event);
  }catch(_){}
 }

 function create(base,_nativeLottery,transport=globalThis.SAOMDR5ScoutTransport){
  if(!transport||typeof transport.request!=='function')
   throw Error('Registered Scout backend transport is not authenticated/available');
  if(typeof prepareR5ScoutNativeDelivery!=='function')
   throw Error('Registered Scout native delivery contract missing');
  const codec=SAOMDNativeCodec.create(base);
  const nativeResult=SAOMDNativeScoutResult.create(base,codec);
  const nativeEvent=new NativeFunction(base.add(0xdd8f04),'void',
   ['pointer','pointer','pointer','int','int','pointer','int']);
  const setDiamondBalance=new NativeFunction(base.add(0xde0810),'void',['pointer','int']);
  const art=globalThis.SAOMDScoutArtFix?SAOMDScoutArtFix.install(base):null;
  let ready=false,busy=false,preview=null,lastPrepared=null,disposed=false;
  let walletVerified=false;
  let nativePersistenceVerified=false,ackInFlight=false,ackAttempted=false;
  let pendingPresentation=null,presentationAttempted=false,lastPresentationApi=null;
  const wallets=new Set([0xb1a974,0x117bb1c,0x117c9f0,0xcfe1bc,
   0xfe54bc,0x1137ee4,0x113b818]);
  function call(action,data={}){
   const value=transport.request(action,data);
   if(value&&typeof value.then==='function')
    throw Error('Synchronous original Scout callback cannot await background request');
   if(!value||typeof value!=='object')throw Error('Missing verified host Scout reply');
   return value;
  }
  function balance(api,value){
   if(!valid(value))throw Error('Invalid backend-owned diamond balance');
   // The original setter also publishes the wallet-changed event. A raw store
   // leaves already-created Scout labels showing the offline 1000 placeholder.
   walletVerified=true;
   setDiamondBalance(api,value);
  }
  function acceptPreview(api,result){
   if(result.scope!=='registered-scout-readonly-preview'||result.bannerId!==BANNER||
      result.offlineRosterMerged!==false||result.drawSubmitted!==false||
      !Array.isArray(result.bannerEntries)||result.bannerEntries.length<1||
      result.bannerEntries.length>128||!valid(result.registeredOwnedCount,1,4096)||
      !valid(result.availableMasterCount,1,4096)||!valid(result.balance)||
      !valid(result.pilotMaxCount,0,11)||
      (result.drawsEnabled===true?![1,11].includes(result.pilotMaxCount):result.pilotMaxCount!==0))
    throw Error('Registered Scout readonly preview failed');
   const ids=new Set(),digests=new Set(),entries=[],quotes=[];
   for(let index=0;index<result.bannerEntries.length;index++){
    const entry=result.bannerEntries[index];
    const d=typeof entry?.catalogDigest==='string'?entry.catalogDigest:
     (result.bannerEntries.length===1?result.catalogDigest:null);
    if(!entry||entry.backendBannerId!==BANNER||!valid(entry.clientId,1,0xffffffff)||
       ids.has(entry.clientId)||entry.displayOrder!==index||entry.isDefault!==(index===0)||
       entry.mode!=='normal'||typeof entry.name!=='string'||!entry.name||
       typeof d!=='string'||!/^[0-9a-f]{64}$/.test(d)||digests.has(d)||
       !entry.art||!((entry.art.kind==='bundled-default'&&entry.art.key==='dream_stage_default.jpg')||
       (entry.art.kind==='scheduled-original'&&typeof entry.art.key==='string'&&
        /^[A-Za-z0-9_.-]+\.png$/.test(entry.art.key)))||
       !Array.isArray(entry.prices)||entry.prices.length!==2||
       entry.prices[0].count!==1||entry.prices[1].count!==11)
      throw Error('Invalid dynamic Scout menu entry');
    if(index===0&&entry.clientId!==CLIENT_BANNER)throw Error('Permanent default Scout must remain first');
    ids.add(entry.clientId);digests.add(d);entries.push(Object.freeze({...entry,catalogDigest:d}));
    quotes.push(Object.freeze({clientId:entry.clientId,catalogDigest:d,
     singleCost:entry.prices[0].cost,elevenCost:entry.prices[1].cost,
     scheduledSourceBannerId:entry.scheduledSourceBannerId||null,
     scheduledSourceTargetId:entry.scheduledSourceTargetId||null}));
   }
   preview=Object.freeze({...result,bannerEntries:Object.freeze(entries),quotes:Object.freeze(quotes),
    catalogDigest:quotes[0].catalogDigest,singleCost:quotes[0].singleCost,elevenCost:quotes[0].elevenCost});
   balance(api,result.balance);
   ready=result.originalV05aDrawReady!==false&&result.drawsEnabled===true&&result.pilotMaxCount>=1;
   diagnostic({event:'scout-r5-registered-ready',bannerId:BANNER,
    serverOwnedCount:result.registeredOwnedCount,originalMasterPoolCount:result.availableMasterCount,
    balance:result.balance,originalV05aDrawReady:result.originalV05aDrawReady!==false,
    remoteChargedDrawsEnabled:result.drawsEnabled!==false,readyForRealDraw:ready,
    defaultFirst:true,bannerCount:entries.length,catalogDigest:quotes[0].catalogDigest,
    menuCatalogDigest:result.menuCatalogDigest||null,quotedSingleCost:quotes[0].singleCost,
    quotedElevenCost:quotes[0].elevenCost,pilotMaxCount:result.pilotMaxCount,
    scheduledSourceBannerIds:quotes.map(q=>q.scheduledSourceBannerId).filter(Boolean),
    offlineRosterMerged:false,chargedDrawsSubmitted:0});
   return preview;
  }
  function quoteFor(clientId){
   if(!preview||!Array.isArray(preview.quotes))return null;
   return preview.quotes.find(q=>q.clientId===clientId)||null;
  }
 function refresh(api){
   if(busy)throw Error('Scout draw still pending; do not refresh during delivery');
   lastPresentationApi=api;
   ready=false;preview=null;
   return acceptPreview(api,call('init'));
  }
  function refreshAsync(api,done){
   lastPresentationApi=api;
   if(typeof transport.requestAsync!=='function')
    throw Error('Reviewed app-private Scout background transport not available');
   if(busy||disposed)throw Error('Scout request in progress or disposed');
   ready=false;preview=null;
   try{
    return transport.requestAsync('init',{scoutApi:api},(err,result)=>{
     if(disposed)return;
     try{
      if(err)throw Error('Readonly Scout worker unavailable');
      const verified=acceptPreview(api,result);
      if(typeof done==='function')done(null,verified);
     }catch(_){
      ready=false;preview=null;
      diagnostic({event:'scout-r5-async-preview-incomplete',chargedDrawsSubmitted:0});
      if(typeof done==='function')done(Error('In-game default Scout preview incomplete'));
     }
    });
   }catch(_){
    ready=false;preview=null;
    throw Error('Default Scout background request could not be scheduled');
   }
  }
  function nativeResultEvent(api,items,wallet,countType){
   const owner=nativeResult.parse(items);
   diagnostic({event:'scout-r513-original-result-identities-preserved',
    resultLocalIds:items.map(i=>i.user_data_id),
    embeddedMapIds:items.map(i=>i.id),
    noAnimationAlias:true});
   try{
    const result=Memory.alloc(0x80);result.writeByteArray(new Array(0x80).fill(0));
    for(const n of [0,8,16])
     result.add(n).writePointer(owner.vector.add(n).readPointer());
    result.add(0x20).writeS32(wallet);
    result.add(0x28).writeU32(CLIENT_BANNER);
    result.add(0x2c).writeS32(countType);
    const name='GameApiEvent::drawLotteryEventName',
      bytes=Memory.allocUtf8String(name),longString=Memory.alloc(24);
    longString.writeByteArray(new Array(24).fill(0));
    longString.writeU64((Math.ceil((name.length+1)/16)*16)|1);
    longString.add(8).writeU64(name.length);
    longString.add(16).writePointer(bytes);
    const message=Memory.alloc(24);message.writeByteArray(new Array(24).fill(0));
    // Original event receives a FULL native result record including newly
    // owned master ID + backend native ID, not a pre-existing local 952 row.
    nativeEvent(ptr(0),longString,result,1,0,message,0);
   }finally{owner.dispose();}
  }
  function armPresentation(api,plan,countType){
   pendingPresentation=Object.freeze({api,plan,countType});
   presentationAttempted=false;
   lastPresentationApi=api;
  }
  function rearmPresentationFromRecovery(plan){
   if(disposed||!lastPresentationApi||!plan||
      plan.scope!=='r5-original-native-scout-delivery-plan'||
      typeof plan.requestKey!=='string'||!Array.isArray(plan.items)||
      ![1,11].includes(plan.items.length))return false;
   if(pendingPresentation&&!presentationAttempted&&
      pendingPresentation.plan&&
      pendingPresentation.plan.requestKey===plan.requestKey)return true;
   const countType=plan.items.length===1?1:2;
   armPresentation(lastPresentationApi,plan,countType);
   diagnostic({event:'scout-r5-post-ack-presentation-rearmed-from-same-process-recovery',
    requestKey:plan.requestKey,count:plan.items.length,
    nativeResultAnimationInvoked:false,awaitingDurableAck:true});
   return true;
  }
  function presentAfterAck(requestKey,source){
   const p=pendingPresentation;
   if(!p||presentationAttempted||!p.plan||
      p.plan.requestKey!==requestKey)return false;
   presentationAttempted=true;
   try{
    if(art)art.begin(p.plan.items.map(i=>i.master_data_id));
    diagnostic({event:'scout-r5-post-ack-result-animation-enter',
     requestKey,source,count:p.plan.items.length,
     ownershipAlreadyHydrated:true,journalAlreadyAcknowledged:true});
    nativeResultEvent(p.api,p.plan.items,p.plan.balance,p.countType);
    diagnostic({event:'scout-r5-post-ack-result-animation-return',
     requestKey,source,count:p.plan.items.length,
     ownershipAlreadyHydrated:true});
    pendingPresentation=null;
    return true;
   }catch(_){
    diagnostic({event:'scout-r5-post-ack-result-animation-failed',
     requestKey,source,acquisitionRemainsDurable:true,noAutomaticReplay:true});
    pendingPresentation=null;
    return false;
   }
  }
  function requirePrechargeScoutApi(api){
   const hydrator=globalThis.SAOMDR5OwnedNativeHydrator;
   const ok=!!hydrator&&typeof hydrator.observeScoutApi==='function'&&
    hydrator.observeScoutApi(api)===true;
   diagnostic({event:ok?
    'scout-r54-precharge-gameapi-header-verified':
    'scout-r54-precharge-gameapi-header-unverified',
    chargedDrawSubmitted:false});
   if(!ok)throw Error('Current Scout GameApi/native roster is not verified; no charge');
  }
  function prepareNewOwnersBeforeResult(api,plan){
   if(!plan||!Array.isArray(plan.newMasterIds))
    throw Error('Verified Scout delivery plan missing');
   if(plan.newMasterIds.length===0){
    diagnostic({event:'scout-r517-preresult-native-owner-not-needed',
     expectedNativeCount:plan.expectedNativeCount});
    return true;
   }
   const hydrator=globalThis.SAOMDR5OwnedNativeHydrator;
   if(!hydrator||typeof hydrator.prepareScoutResultOwner!=='function')
    throw Error('Pre-result native owner constructor unavailable');
   const ready=hydrator.prepareScoutResultOwner(api,plan)===true;
   diagnostic({event:ready?'scout-r517-preresult-native-owner-ready':
    'scout-r517-preresult-native-owner-incomplete',
    expectedNativeCount:plan.expectedNativeCount,
    newMasterIds:plan.newMasterIds});
   if(!ready)
    throw Error('New Scout owner was not constructed before result scene');
   return true;
  }
  function run(api,banner,countType,route,step,other,numbersCount){
   lastPresentationApi=api;
   if(busy)throw Error('Another confirmed Scout is awaiting native result');
   const quote=quoteFor(banner);
   if(!ready||!quote||![1,2].includes(countType)||
      route!==2||step!==0||other!==0||numbersCount!==0)
    throw Error('Unsupported/locked original registered character Scout action');
   const count=countType===1?1:11;
   if(!preview||count>preview.pilotMaxCount)
    throw Error('Requested Scout count exceeds current server rollout');
   if(typeof transport.deferNativeRecoveryUntilMemberSelection!=='function')
    throw Error('Deferred post-Scout native recovery unavailable; no charge');
   if(typeof transport.deferNativeRecoveryUntilMemberSelection!=='function')
    throw Error('Deferred post-Scout native recovery unavailable; no charge');
   diagnostic({event:'scout-r514-precharge-authenticated-proof-only',
    scoutGameApiHeaderRequired:false});
   busy=true;
   let plan=null,drawRequested=false;
   try{
    drawRequested=true;
    const result=call('draw',{bannerId:BANNER,clientId:banner,count,
      catalogDigest:quote.catalogDigest,
      source:'original-native-character-scout-confirmed'});
    plan=prepareR5ScoutNativeDelivery(result);
    if(plan.items.length!==count||
       (result.replayed!==true&&
        plan.beforeOwnedCount!==preview.registeredOwnedCount))
      throw Error('Registered Scout preview and draw owner count disagree');
    lastPrepared=plan;ackAttempted=false;nativePersistenceVerified=false;
    if(result.replayed===true){
     // A previously charged request may ALREADY have animated or appended
     // original native characters before host interruption. Never replay a
     // native event blindly: recover the same durable request via authenticated
     // original GameApi readback first, then explicitly reconcile as needed.
     balance(api,plan.balance);
     ready=false;preview=null;
     diagnostic({event:'scout-r5-replayed-request-awaits-native-reconciliation',
      requestKey:plan.requestKey,expectedNativeCount:plan.expectedNativeCount,
      newMasterIds:plan.newMasterIds,additionalDrawSubmitted:false,
      nativeAnimationReplayed:false});
     return plan;
    }
    // The future no-PC in-game Java gateway atomically marks the durable
    // original Scout event as ATTEMPTED BEFORE native C++ callback. If a prior
    // process may already have delivered it, never repeat the append blindly.
    if(typeof transport.claimNativeDelivery==='function'){
     if(transport.claimNativeDelivery(plan.requestKey)!==true){
      ready=false;preview=null;
      diagnostic({event:'scout-r5-native-event-already-claimed-reconcile-only',
       requestKey:plan.requestKey,expectedNativeCount:plan.expectedNativeCount,
       newMasterIds:plan.newMasterIds,secondNativeEventSuppressed:true});
      return plan;
     }
    }
    prepareNewOwnersBeforeResult(api,plan);
    balance(api,plan.balance);
    if(art)art.begin(plan.items.map(i=>i.master_data_id));
    diagnostic({event:'scout-r517-original-result-event-enter',
     drawId:plan.drawId,count,expectedNativeCount:plan.expectedNativeCount,
     newMasterIds:plan.newMasterIds,requestKey:plan.requestKey,
     originalEventAfterOwnerReady:true,noSecondCharge:true});
    diagnostic({event:'scout-r513-original-result-event-enter',
     drawId:plan.drawId,count,expectedNativeCount:plan.expectedNativeCount,
     newMasterIds:plan.newMasterIds,requestKey:plan.requestKey,
     originalEventFirst:true,compactHydrationBeforeEvent:false,noSecondCharge:true});
    nativeResultEvent(api,plan.items,plan.balance,countType);
    diagnostic({event:'scout-r513-original-result-event-return',
     requestKey:plan.requestKey,count,originalEventFirst:true});
    if(typeof transport.deferNativeRecoveryUntilMemberSelection!=='function')
     throw Error('Deferred post-Scout native recovery unavailable; journal retained');
    transport.deferNativeRecoveryUntilMemberSelection(plan);
    diagnostic({event:'scout-r514-original-result-finished-recovery-deferred',
     requestKey:plan.requestKey,originalEventAlreadyAttempted:true,
     compactHydrationDuringScout:false,recoveryTrigger:'member-selection',
     noAutomaticReplay:true,noSecondCharge:true});
    preview=null;ready=false;
    return plan;
   }catch(_){
    diagnostic({event:'scout-r5-draw-or-native-delivery-incomplete',
     drawMayBeDurablyCommitted:drawRequested,
     sameRequestKeyMustBeRecovered:true,automaticRetry:false});
    // Do NOT revert wallet or submit another draw on a native/UI failure.
    throw Error('Registered Scout needs journal/profile reconciliation');
   }finally{busy=false;}
  }
  function runAsync(api,banner,countType,route,step,other,numbersCount,done){
   lastPresentationApi=api;
   if(typeof transport.requestAsync!=='function'||
      typeof transport.claimNativeDelivery!=='function')
    throw Error('Reviewed in-game atomic background Scout gateway required');
   const quote=quoteFor(banner);
   if(busy||disposed||!ready||!preview||!quote||
      ![1,2].includes(countType)||route!==2||step!==0||
      other!==0||numbersCount!==0)
    throw Error('Selected Scout is not safely ready for a charged native draw');
   const count=countType===1?1:11,quoted=preview;
   if(count>quoted.pilotMaxCount)
    throw Error('Requested Scout count exceeds current server rollout');
   diagnostic({event:'scout-r514-precharge-authenticated-proof-only',
    scoutGameApiHeaderRequired:false});
   busy=true;
   try{
    return transport.requestAsync('draw',{
     bannerId:BANNER,clientId:banner,count,catalogDigest:quote.catalogDigest,
     source:'original-native-character-scout-confirmed'
    },(err,result)=>{
     if(disposed){
      busy=false;
      // If draw committed before scene disposal, exact journal survives.
      return;
     }
     try{
      if(err)throw Error('Draw worker incomplete; preserve private journal');
      const plan=prepareR5ScoutNativeDelivery(result);
      if(plan.items.length!==count||
         (result.recoveredIntent!==true &&
          plan.beforeOwnedCount!==quoted.registeredOwnedCount))
       throw Error('Authenticated owned-count drift');
      lastPrepared=plan;ackAttempted=false;nativePersistenceVerified=false;
      ready=false;preview=null;
      if(result.replayed===true){
       balance(api,plan.balance);
       diagnostic({event:'scout-r5-async-previous-native-event-reconciliation-only',
        requestKey:plan.requestKey,expectedNativeCount:plan.expectedNativeCount,
        secondNativeEventSuppressed:true});
       if(typeof done==='function')done(null,plan);
       return;
      }
      // This same app-private Java AtomicFile claim is persisted BEFORE the
      // native GameApi C++ result event, and returns on original Cocos GL.
      if(transport.claimNativeDelivery(plan.requestKey)!==true){
       diagnostic({event:'scout-r5-async-native-claim-unavailable-reconcile-only',
        requestKey:plan.requestKey,secondNativeEventSuppressed:true});
       if(typeof done==='function')done(null,plan);
       return;
      }
      prepareNewOwnersBeforeResult(api,plan);
      balance(api,plan.balance);
      if(art)art.begin(plan.items.map(i=>i.master_data_id));
      diagnostic({event:'scout-r517-async-original-result-event-enter',
       requestKey:plan.requestKey,newMasterIds:plan.newMasterIds,
       expectedNativeCount:plan.expectedNativeCount,
       originalEventAfterOwnerReady:true,noSecondCharge:true});
      diagnostic({event:'scout-r513-async-original-result-event-enter',
       requestKey:plan.requestKey,newMasterIds:plan.newMasterIds,
       expectedNativeCount:plan.expectedNativeCount,
       originalEventFirst:true,compactHydrationBeforeEvent:false,
       noSecondCharge:true,chargedDrawAutomaticRetry:false});
      nativeResultEvent(api,plan.items,plan.balance,countType);
      diagnostic({event:'scout-r513-async-original-result-event-return',
       requestKey:plan.requestKey,count,originalEventFirst:true});
      if(typeof transport.deferNativeRecoveryUntilMemberSelection!=='function')
       throw Error('Deferred post-Scout native recovery unavailable; journal retained');
      transport.deferNativeRecoveryUntilMemberSelection(plan);
      diagnostic({event:'scout-r514-async-original-result-finished-recovery-deferred',
       requestKey:plan.requestKey,originalEventAlreadyAttempted:true,
       compactHydrationDuringScout:false,recoveryTrigger:'member-selection',
       noAutomaticReplay:true,noSecondCharge:true});
      if(typeof done==='function')done(null,plan);
     }catch(_){
      ready=false;preview=null;
      diagnostic({event:'scout-r5-async-draw-or-native-incomplete',
       exactSameJournalRecoveryRequired:true,
       noAutomaticRetry:true,noOfflineImport:true});
      if(typeof done==='function')done(Error('Scout receipt or original native delivery incomplete'));
     }finally{busy=false;}
    });
   }catch(_){
    busy=false;ready=false;preview=null;
    throw Error('Default Scout original GL-safe background draw could not be scheduled');
   }
  }
  // The owned-native hydrator emits only bounded master/local/Level rows after
  // the CURRENT authenticated original v0.5a snapshot and exact native vector
  // agree. Bind that readback to this draw's requestKey/drawId here, validate
  // it again, then schedule the Java AtomicFile ACK on the background worker.
  const nativeReadbackConsumer=readback=>{
   if(disposed||ackInFlight||ackAttempted||!lastPrepared||!readback||
      readback.scope!=='r5-original-native-owned-vector-readback'||
      readback.originalV05aVerifierPassed!==true||
      readback.authenticatedOwnedCount!==lastPrepared.expectedNativeCount||
      readback.nativeOwnedCount!==lastPrepared.expectedNativeCount||
      !Array.isArray(readback.nativeRows))
    return false;
   let receipt;
   try{
    receipt=Object.freeze({
     scope:'original-authenticated-native-owned-readback',
     originalV05aVerifierPassed:true,sameRegisteredAccount:true,
     requestKey:lastPrepared.requestKey,drawId:lastPrepared.drawId,
     authenticatedOwnedCount:lastPrepared.expectedNativeCount,
     nativeOwnedCount:readback.nativeOwnedCount,
     nativeRows:readback.nativeRows.map(row=>Object.freeze({...row})),
     newMasterIds:[...lastPrepared.newMasterIds]
    });
    verifyR5ScoutNativeReadback(lastPrepared,receipt);
    if(typeof transport.acknowledgeAfterOriginalNativeReadbackAsync!=='function')
     throw Error('Background native Scout ACK transport unavailable');
    const expectedKey=lastPrepared.requestKey;
    ackInFlight=true;ackAttempted=true;
    transport.acknowledgeAfterOriginalNativeReadbackAsync(
     expectedKey,receipt,(err,acknowledged)=>{
      ackInFlight=false;
      if(disposed)return;
      if(!err&&acknowledged===true&&lastPrepared&&
         lastPrepared.requestKey===expectedKey){
       nativePersistenceVerified=true;
       if(pendingPresentation)
        presentAfterAck(expectedKey,'background-native-readback-ack');
       else diagnostic({event:'scout-r513-original-event-already-presented',
        requestKey:expectedKey,noSecondNativeEvent:true});
       lastPrepared=null;
       diagnostic({event:'scout-r5-native-owned-readback-acknowledged',
        requestKey:expectedKey,journalCleared:true,
        noAutomaticRedraw:true,offlineRosterImported:false});
      }else{
       diagnostic({event:'scout-r5-native-owned-readback-ack-pending',
        requestKey:expectedKey,journalRetained:true,
        noAutomaticRetry:true});
      }
     });
    diagnostic({event:'scout-r5-native-owned-readback-ack-scheduled',
     requestKey:expectedKey,backgroundWorker:true});
    return true;
   }catch(_){
    ackInFlight=false;ackAttempted=true;
    diagnostic({event:'scout-r5-native-owned-readback-ack-blocked',
     journalRetained:true,noAutomaticRetry:true});
    return false;
   }
  };
  if(globalThis.SAOMDR5ScoutNativeReadbackConsumer&&
     globalThis.SAOMDR5ScoutNativeReadbackConsumer!==nativeReadbackConsumer)
   throw Error('Another registered Scout native readback consumer is active');
  globalThis.SAOMDR5ScoutNativeReadbackConsumer=nativeReadbackConsumer;
  const presentationConsumer=payload=>{
   if(!payload||typeof payload.requestKey!=='string')return false;
   if(!pendingPresentation&&lastPrepared&&
      lastPrepared.requestKey===payload.requestKey){
    nativePersistenceVerified=true;
    lastPrepared=null;
    diagnostic({event:'scout-r514-postscene-recovery-ack-observed',
     requestKey:payload.requestKey,noSecondNativeEvent:true});
    return true;
   }
   return presentAfterAck(payload.requestKey,payload.source||'transport-recovery-ack');
  };
  const recoveryPresentationArm=plan=>rearmPresentationFromRecovery(plan);
  if(globalThis.SAOMDR5ScoutPresentationConsumer&&
     globalThis.SAOMDR5ScoutPresentationConsumer!==presentationConsumer)
   throw Error('Another registered Scout presentation consumer is active');
  if(globalThis.SAOMDR5ScoutRecoveryPresentationArm&&
     globalThis.SAOMDR5ScoutRecoveryPresentationArm!==recoveryPresentationArm)
   throw Error('Another registered Scout recovery presentation arm is active');
  globalThis.SAOMDR5ScoutPresentationConsumer=presentationConsumer;
  globalThis.SAOMDR5ScoutRecoveryPresentationArm=recoveryPresentationArm;

  return Object.freeze({
   refresh,refreshAsync,run,runAsync,
   // Scoped original native banner maps are reconstructed FROM the latest
   // authenticated server catalogue each time the Scout screen opens.
   // Later name/price/pool changes only require server edits, not another APK.
   bannerEntries(){
    if(!preview)throw Error('Default Scout has no verified live quote');
    return preview.bannerEntries.map(entry=>({
     info:{id:entry.clientId,type:2,name:entry.name,
      description:entry.description,button_image_path:'',
      opened_at:0,closed_at:2147483647,step:0,step_type:[],label_image:[],
      preview_image_path:entry.art.kind==='scheduled-original'?
       '/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview/'+entry.art.key:
       (globalThis.SAOMDDreamStageImage||'')},
     item:[],price_list:entry.prices.map(option=>({
      consume_type:1,consume_master_item_id:0,remain_limit_count:0,
      count_type:option.count===1?1:2,price:option.cost,bonus_item_id:0
     }))
    }));
   },
   canDraw(id){return ready&&quoteFor(id)!==null;},
   decorateHistorical(){return [];},
   walletGate(returnAddress){
    // Authenticated wallet display is independent of permission to submit a
    // draw, and survives clearing the consumed quote after a draw response.
    return !disposed&&walletVerified&&wallets.has(returnAddress.sub(base).toInt32());
   },
   status(){return {ready,busy,registeredMode:true,
    pendingRequestKey:lastPrepared?lastPrepared.requestKey:null,
    nativePersistenceVerified,ackInFlight,ackAttempted,
    presentationAttempted,pendingPresentation:!!pendingPresentation};},
   dispose(){
    disposed=true;ready=false;preview=null;
    if(globalThis.SAOMDR5ScoutNativeReadbackConsumer===nativeReadbackConsumer)
     globalThis.SAOMDR5ScoutNativeReadbackConsumer=null;
    if(globalThis.SAOMDR5ScoutPresentationConsumer===presentationConsumer)
     globalThis.SAOMDR5ScoutPresentationConsumer=null;
    if(globalThis.SAOMDR5ScoutRecoveryPresentationArm===recoveryPresentationArm)
     globalThis.SAOMDR5ScoutRecoveryPresentationArm=null;
    pendingPresentation=null;lastPresentationApi=null;
    if(art)art.dispose();
   }
  });
 }
 return Object.freeze({create});
})();
