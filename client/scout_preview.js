/* Scoped Scout entry and list adapter for preview and opt-in live mode. */
'use strict';
globalThis.SAOMDScoutPreview = (() => {
  const retained = [];
  function install(base) {
    const codec = SAOMDNativeCodec.create(base);
    const adapter = SAOMDNativeLottery.create(base, codec);
    // R5 registered Scout must NEVER capture the old DummyDriver/offline 952
    // as a baseline. It consumes only the complete authenticated backend
    // owned-profile through its reviewed registered Scout transport.
    const playerState = globalThis.SAOMDR5RegisteredScoutMode ? null :
      (globalThis.SAOMDNativePlayerState ? SAOMDNativePlayerState.create(base) : null);
    let stateAttempted = false;
    const bannerImages = globalThis.SAOMDHistoricalBannerImages ? SAOMDHistoricalBannerImages.install(base) : null;
    const live = globalThis.SAOMDScoutLive ? SAOMDScoutLive.create(base, adapter) : null;
    const resultPreview = live || (globalThis.SAOMDScoutResultPreview ? SAOMDScoutResultPreview.create(base) : null);
    const banner = {
      info: {id: 555001, type: 2, name: live ? 'Dream Stage Collaboration' : 'Personal Scout preview',
        description: live ? 'SAOMD Ã— IDOLM@STER Dream Stage Collaboration. Permanent Personal Scout.' : 'Connection preview only. Draws are not enabled yet.',
        button_image_path: '', opened_at: 0, closed_at: 2147483647,
        step: 0, step_type: [], label_image: []},
      item: [], price_list: [
        {consume_type: 1, consume_master_item_id: 0, remain_limit_count: 0,
          count_type: 1, price: 25, bonus_item_id: 0},
        {consume_type: 1, consume_master_item_id: 0, remain_limit_count: 0,
          count_type: 2, price: 275, bonus_item_id: 0}
      ]
    };
    const listeners = [], replacements = [], setters = new Set();
    let scoutButton = null, townReadinessPrimed = false;
    const shopEvents = new Map();
    function primeTownReadiness(reason) {
      if(!live||!globalThis.SAOMDR5RegisteredScoutMode||
         !globalThis.SAOMDR5ScoutTransport||
         typeof globalThis.SAOMDR5ScoutTransport.primeReadiness!=='function')
        return false;
      try{
        const ready=globalThis.SAOMDR5ScoutTransport.primeReadiness();
        townReadinessPrimed=true;
        diag(ready?'scout-r53-town-readiness-prime-ready':
          'scout-r53-town-readiness-prime-started');
        send({event:'scout-r53-town-readiness-prime',reason,
          cachedProofReady:ready});
        return true;
      }catch(_){
        diag('scout-r53-town-readiness-prime-failed');
        return false;
      }
    }
    function diag(event) {
      try {
        if (globalThis.SAOMDM8ScoutEvent) globalThis.SAOMDM8ScoutEvent(event);
      } catch (_) {}
    }
    function replace(offset, callback) {
      retained.push(callback);
      Interceptor.replace(base.add(offset), callback);
      replacements.push(base.add(offset));
    }
    function dispose() {
      if (bannerImages) bannerImages.dispose();
      if (resultPreview) resultPreview.dispose();
      listeners.splice(0).forEach(listener => listener.detach());
      replacements.splice(0).forEach(address => Interceptor.revert(address));
      shopEvents.clear();
    }
    try {
      const originalTutorialList = new NativeFunction(base.add(0xdecce0), 'void', ['pointer', 'int']);
      replace(0xdecce0, new NativeCallback((api, requestType) => {
        if (requestType === 4) {
          if (globalThis.SAOMDTutorialScout && SAOMDTutorialScout.list(api, adapter, bannerImages)) return;
          diag('scout-original-tutorial-type4-forwarded');
          originalTutorialList(api, requestType);
          return;
        }
        if (playerState && !stateAttempted) {
          stateAttempted = true;
          try { send(playerState.capture(api)); }
          catch (error) { send({event: 'scout-preview-player-state-failed', reason: String(error.message)}); }
        }
        const scheduledEntries=()=>live.bannerEntries().filter(entry=>entry.info.id!==555001);
        const deliverLiveList=()=>{
          // This must be invoked ONLY from the original Cocos GL thread.
          // The Java background worker uses the audited v0.5a
          // Cocos2dxHelper.runOnGLThread(Runnable) method for completion.
          let entries;
          if(live&&globalThis.SAOMDR5RegisteredScoutMode){
            entries=scheduledEntries();
            if(bannerImages&&typeof bannerImages.setDynamic==='function')
              for(const entry of entries)
                if(entry?.info?.preview_image_path)
                  bannerImages.setDynamic(entry.info.id,entry.info.preview_image_path);
          }else{
            const historical = globalThis.SAOMDHistoricalBanners || [];
            const visibleHistorical = live ? live.decorateHistorical(historical) : historical;
            entries = live ? visibleHistorical.filter(entry=>entry.info.id!==555001) :
              (visibleHistorical.length ? visibleHistorical : [banner]);
          }
          const count = adapter.deliverList(api, requestType, entries);
          send({event: 'scout-preview-list-delivered', count, requestType,
            fromOriginalGLAfterAsync:!!(live&&typeof live.refreshAsync==='function')});
        };
        try {
          diag('scout-list-hook-enter');
          if(live&&globalThis.SAOMDR5RegisteredScoutMode){
            // On BlueStacks ARM64 the reviewed direct-JNI cache path completes
            // refreshAsync synchronously on this ORIGINAL list callback after
            // a bounded cache wait. Do NOT publish a one-entry placeholder
            // first: build555 consumes the first list delivery to construct the
            // page and may ignore a second delivery, hiding scheduled banners.
            let callbackFired=false,liveDelivered=false;
            try{
              live.refreshAsync(api,(err)=>{
                callbackFired=true;
                if(err){
                  diag('scout-r520-live-preview-failed');
                  return;
                }
                try{
                  const dynamic=scheduledEntries();
                  diag('scout-r520-live-list-count-'+dynamic.length);
                  for(const entry of dynamic)
                    if(entry&&entry.info&&Number.isInteger(entry.info.id))
                      diag('scout-r520-live-banner-'+entry.info.id);
                  deliverLiveList();
                  liveDelivered=true;
                  if(globalThis.SAOMDM8ScoutGatewayReady)
                    globalThis.SAOMDM8ScoutGatewayReady();
                  diag('scout-r520-live-list-primary-delivered');
                }catch(_){
                  diag('scout-r520-live-list-primary-failed');
                }
              });
              diag('scout-r4-live-preview-scheduled');
            }catch(_){
              callbackFired=true;
              diag('scout-r4-live-preview-schedule-failed-placeholder-retained');
            }
            // Only genuinely asynchronous/cold-cache environments receive the
            // safe local shell. Target BlueStacks should have callbackFired
            // and liveDelivered before refreshAsync returns, yielding exactly
            // ONE list delivery containing the scheduled entries.
            if(!callbackFired||!liveDelivered){
              const placeholderCount=adapter.deliverList(api,requestType,[]);
              diag('scout-r4-readonly-placeholder-delivered');
              send({event:'scout-r4-readonly-placeholder-delivered',
                count:placeholderCount,requestType,drawsEnabled:false});
            }
            return;
          }
          if(live)live.refresh(api);
          deliverLiveList();
        }catch(_){
          // Non-registered preview mode keeps the older fail-safe. Registered
          // R4 normally renders its placeholder before scheduling HTTPS above.
          diag('scout-readonly-list-failed');
          try{
            const count=adapter.deliverList(api,requestType,live?[]:[banner]);
            diag('scout-readonly-fallback-list-delivered');
            send({event:'scout-preview-readonly-fallback-list-delivered',
              count,requestType,drawsEnabled:false});
          }catch(_){
            diag('scout-readonly-fallback-list-failed');
            send({event:'scout-preview-list-failed',
              reason:'default Scout native preview unavailable'});
          }
        }
      }, 'void', ['pointer', 'int']));
      // Backend draws require explicit live mode; preview uses its local fixture.
      const originalTutorialDraw = new NativeFunction(base.add(0xded2d8), 'void', ['pointer', 'int', 'int', 'int', 'int', 'int', 'pointer']);
      replace(0xded2d8, new NativeCallback((api, masterLotteryId, countType, route, step, other, numbers) => {
        if (route === 4) {
          if (globalThis.SAOMDTutorialScout && SAOMDTutorialScout.draw(api, masterLotteryId, countType, route, step, other)) return;
          diag('scout-original-tutorial-draw-forwarded');
          originalTutorialDraw(api, masterLotteryId, countType, route, step, other, numbers);
          return;
        }
        let numbersCount = null;
        try {
          if (!numbers.isNull()) {
            const bytes = numbers.add(8).readPointer().sub(numbers.readPointer()).toInt32();
            if (bytes >= 0 && bytes % 4 === 0 && bytes <= 4096) numbersCount = bytes / 4;
          }
        } catch (_) { /* No pointer contents are logged. */ }
        if (live && !live.canDraw(masterLotteryId)) {
          const meta = (globalThis.SAOMDHistoricalBannerMeta || [])
            .find(row => row.clientId === masterLotteryId);
          send({event: 'scout-preview-draw-disabled', masterLotteryId, countType,
            route, step, other, numbersCount, reason: 'historical-not-verified',
            sourceTargetId: meta ? meta.sourceTargetId : null,
            artFile: meta ? meta.artFile : null});
          return;
        }
        if(live&&typeof live.runAsync==='function'&&
           globalThis.SAOMDR5RegisteredScoutMode){
          try{
            live.runAsync(api,masterLotteryId,countType,route,step,other,numbersCount,
              (err)=>{if(err)send({event:'scout-r5-default-async-native-result-pending',
                exactSameJournalRecoveryRequired:true,noAutomaticRetry:true});});
          }catch(_){send({event:'scout-r5-default-async-draw-safely-blocked'});}
          return;
        }
        if (resultPreview) {
          try { resultPreview.run(api, masterLotteryId, countType, route, step, other, numbersCount); }
          catch (error) { send({event: 'scout-preview-result-fixture-failed', reason: String(error.message)}); }
          return;
        }
        send({event: 'scout-preview-draw-disabled', masterLotteryId, countType,
          route, step, other, numbersCount});
      }, 'void', ['pointer', 'uint', 'int', 'int', 'uint', 'uint', 'pointer']));
      replace(0xdecf04, new NativeCallback(() => {
        send({event: 'scout-preview-detail-disabled'});
      }, 'void', ['pointer', 'uint', 'int']));
      // FooterMenuEvent::pushShopEventName is handled by this virtual method.
      // Its Cocos EventCustom user data is at +0x20, with shop type at +0x24.
      // Track nested calls per thread; only type 2 is character Scout.
      listeners.push(Interceptor.attach(base.add(0xb238dc), {
        onEnter(args) {
          let characterScout = false;
          try {
            if (!args[1].isNull()) {
              const data = args[1].add(0x20).readPointer();
              characterScout = !data.isNull() && data.add(0x24).readU32() === 2;
            }
          } catch (error) {
            send({event: 'scout-preview-shop-event-invalid', reason: String(error.message)});
          }
          const stack = shopEvents.get(this.threadId) || [];
          stack.push(characterScout);
          shopEvents.set(this.threadId, stack);
          if (characterScout) {
            if(!townReadinessPrimed)primeTownReadiness('character-scout-tap');
            send({event: 'scout-preview-shop-event', shopType: 2});
          }
        },
        onLeave() {
          const stack = shopEvents.get(this.threadId);
          if (stack) {
            stack.pop();
            if (!stack.length) shopEvents.delete(this.threadId);
          }
        }
      }));
      listeners.push(Interceptor.attach(base.add(0xba3f5c), {
        onEnter() {
          const stack = shopEvents.get(this.threadId);
          this.walletGate = !!live && live.walletGate(this.returnAddress);
          this.scoutGate = this.returnAddress.equals(base.add(0xb23908)) &&
            !!stack && stack[stack.length - 1] === true;
        },
        onLeave(result) {
          if (this.walletGate) result.replace(0);
          if (!this.scoutGate) return;
          const previous = result.toInt32();
          result.replace(0);
          send({event: 'scout-preview-shop-offline-gate', previous, previewValue: 0});
        }
      }));
      // Read-only diagnosis of the restriction checked BEFORE the offline gate.
      listeners.push(Interceptor.attach(base.add(0xc8c7e0), {
        onEnter() {
          const stack = shopEvents.get(this.threadId);
          this.scoutEntry = this.returnAddress.equals(base.add(0xb238f8)) &&
            !!stack && stack[stack.length - 1] === true;
        },
        onLeave(result) {
          if (this.scoutEntry) send({event:'scout-preview-entry-restriction', blocked:!!(result.toInt32() & 1)});
        }
      }));
      listeners.push(Interceptor.attach(base.add(0xb222d0), {
        onEnter(args) {
          this.scoutScene = args[1].toInt32() === 10 && args[2].toInt32() === 102;
          if (this.scoutScene) send({event: 'scout-preview-scene-transition', scene: 10, page: 102});
        },
        onLeave(result) {
          if (this.scoutScene)
            send({event: 'scout-preview-scene-transition-return', value: result.toInt32()});
        }
      }));
      // V2 proved this setting was already enabled. Observe it without changing it.
      listeners.push(Interceptor.attach(base.add(0x16af368), {
        onEnter(args) {
          if (!scoutButton || !args[0].equals(scoutButton) ||
              !this.returnAddress.equals(base.add(0x1178f24))) return;
          const previous = args[1].toInt32();
          send({event: 'scout-preview-touch-state', enabled: !!previous});
        }
      }));
      listeners.push(Interceptor.attach(base.add(0x1176e44), {
        onEnter(args) {
          if (scoutButton && args[1].equals(scoutButton))
            send({event: 'scout-preview-touch', phase: args[2].toInt32()});
        }
      }));
      listeners.push(Interceptor.attach(base.add(0xe7fdf4), {
        onEnter(args) {
          const tag = args[0].toInt32();
          if (tag === 13 || tag === 23)
            send({event: 'scout-preview-scene-request', tag});
        }
      }));
      listeners.push(Interceptor.attach(base.add(0xe80e30), {
        onEnter(args) { this.scout = args[0].toInt32() === 23; },
        onLeave(result) {
          if (this.scout)
            send({event: 'scout-preview-scene-gate', allowed: !!(result.toInt32() & 1)});
        }
      }));
      listeners.push(Interceptor.attach(base.add(0xfb0a40), {
        onEnter() { this.caller = this.returnAddress.sub(base).toString(); },
        onLeave(result) {
          try {
            let slot, callReturn, enabled;
            if (this.caller === '0x11746a4') {
              slot = 0x160; callReturn = base.add(0x11746d4); enabled = 0;
            } else if (this.caller === '0x11746fc') {
              scoutButton = result.isNull() ? null : result;
              slot = 0x560; callReturn = base.add(0x117474c); enabled = 1;
              if(!scoutButton.isNull()&&!townReadinessPrimed)
                primeTownReadiness('town-scout-button-created');
            } else return;
            if (result.isNull()) return;
            const method = result.readPointer().add(slot).readPointer();
            const key = method.toString() + ':' + callReturn.toString();
            if (setters.has(key)) return;
            if (method.compare(base.add(0x987c10)) < 0 || method.compare(base.add(0x1b48460)) >= 0)
              throw Error('unexpected UI setter address');
            listeners.push(Interceptor.attach(method, {
              onEnter(args) {
                if (!this.returnAddress.equals(callReturn)) return;
                if (enabled) scoutButton = args[0];
                args[1] = ptr(enabled);
                send({event: 'scout-preview-footer-update', component: enabled ? 'button' : 'padlock'});
              }
            }));
            setters.add(key);
          } catch (error) { send({event:'scout-preview-footer-failed', reason:String(error.message)}); }
        }
      }));
      send({event: 'scout-preview-ready', source: live ? 'hosted-backend' : 'local-fixture', drawsEnabled: Boolean(live)});
      return {dispose};
    } catch (error) { dispose(); throw error; }
  }
  return Object.freeze({install});
})();
