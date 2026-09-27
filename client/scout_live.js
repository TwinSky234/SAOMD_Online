/* Explicit live mode: hosted ownership; preserves the existing offline character objects. */
'use strict';
globalThis.SAOMDScoutLive = (() => {
  function create(base, nativeLottery=null) {
    const state=SAOMDNativePlayerState.create(base);
    const records=SAOMDNativeScoutResult.create(base,SAOMDNativeCodec.create(base));
    const emit=new NativeFunction(base.add(0xdd8f04),'void',
      ['pointer','pointer','pointer','int','int','pointer','int']);
    const art=SAOMDScoutArtFix.install(base);
    const visualTrace=globalThis.SAOMDScoutVisualTrace?
      SAOMDScoutVisualTrace.install(base):null;
    let ready=false,busy=false,sequence=0;
    const historical=new Map();
    const wallets=new Set([0xb1a974,0x117bb1c,0x117c9f0,0xcfe1bc,0xfe54bc,0x1137ee4,0x113b818]);

    function walletGate(returnAddress) {
      return ready&&wallets.has(returnAddress.sub(base).toInt32());
    }
    function request(action,details) {
      const id=++sequence;let reply;
      const receiver=recv('scout-live-reply-'+id,message=>{reply=message;});
      send({event:'scout-live-request',id,action,...details});
      receiver.wait();
      if(!reply||!reply.ok)
        throw Error('Backend request incomplete. Retry the same Scout count; see PowerShell.');
      return reply.result;
    }
    function balance(api,value){
      if(!Number.isSafeInteger(value)||value<0||value>0x7fffffff)
        throw Error('Invalid backend balance');
      api.add(0x620).writeS32(value);
    }
    function refresh(api){
      const gallery=Array.isArray(globalThis.SAOMDHistoricalBannerMeta)?
        globalThis.SAOMDHistoricalBannerMeta:[];
      const result=request('init',{capture:state.capture(api),historical:gallery});
      historical.clear();
      for(const cap of result.historicalCapabilities||[]){
        if(!Number.isInteger(cap.clientId)||!['normal','step_up'].includes(cap.mode))
          throw Error('Invalid historical capability');
        if(cap.mode==='normal'&&!Array.isArray(cap.options))
          throw Error('Invalid normal historical capability');
        if(cap.mode==='step_up'&&(!cap.stepUp||typeof cap.stepUp!=='object'))
          throw Error('Invalid step-up capability');
        historical.set(cap.clientId,cap);
        send({event:cap.mode==='step_up'?'scout-step-up-capability':'scout-historical-capability',
          clientId:cap.clientId,sourceTargetId:cap.sourceTargetId,artFile:cap.artFile,
          backendBannerId:cap.backendBannerId,mode:cap.mode,revision:cap.revision,
          options:cap.options||null,stepUp:cap.stepUp||null,poolCount:cap.poolCount});
      }
      balance(api,result.balance);ready=true;
      send({event:'scout-live-connected',helperVersion:'3.3.1',
        balance:result.balance,poolCount:result.poolCount,
        syncedCharacters:result.syncedCharacters,addedCharacters:result.addedCharacters,
        serverInventoryCount:result.serverInventoryCount,
        historicalPlayableCount:historical.size});
      return result;
    }
    function decorateHistorical(entries){
      // Build-555 is stable with the original 12-banner page size. Feeding the
      // whole restored catalogue to its native lottery list can terminate the
      // game process, so filter to backend-enabled banners first, then page.
      const enabled=entries.filter(entry=>historical.has(entry.info.id));
      const pageSize=12;
      const requested=Number.isInteger(globalThis.SAOMDLiveScoutPage)&&globalThis.SAOMDLiveScoutPage>0?
        globalThis.SAOMDLiveScoutPage:1;
      const pages=Math.max(1,Math.ceil(enabled.length/pageSize));
      const page=Math.min(requested,pages);
      const start=(page-1)*pageSize;
      const visible=enabled.slice(start,start+pageSize);
      send({event:'scout-live-page',page,pages,pageSize,totalEnabled:enabled.length,
        visibleCount:visible.length});
      return visible.map(entry=>{
        const cap=historical.get(entry.info.id);
        const copy=JSON.parse(JSON.stringify(entry));
        if(cap.mode==='normal'){
          copy.info.description='Verified historical rule set; backend draw enabled for the listed options.';
          copy.price_list=cap.options.map(option=>({
            consume_type:1,consume_master_item_id:0,remain_limit_count:0,
            count_type:option.count===1?1:2,price:option.cost,bonus_item_id:0
          }));
          return copy;
        }
        const quote=cap.stepUp;
        const pilot=String(cap.backendBannerId).startsWith('personal-stepup-pilot-');
        copy.info.description=quote.available?
          (pilot?'Step-Up mechanics pilot using recovered original artwork and a test-only pool/rule contract.':
                 'Verified historical Step-Up rule set; current backend quote shown below.'):
          'Step-Up sequence complete.';
        copy.info.step=quote.available?quote.step:0;
        // Build-555 BaseLotteryUI (113a1d4) suppresses its original Step label
        // when the first step_type value is absent/zero. Keep its native
        // localized label: no fabricated download-only step_up picture.
        copy.info.step_type=quote.available?[1]:[];
        copy.info.label_image=[];
        const options=[];
        for(const option of quote.sideOptions||[]){
          options.push({consume_type:1,consume_master_item_id:0,remain_limit_count:0,
            count_type:option.count===1?1:2,price:option.cost,bonus_item_id:0});
        }
        if(quote.available)options.push({
          consume_type:1,consume_master_item_id:0,remain_limit_count:0,
          count_type:quote.count===1?1:2,price:quote.cost,bonus_item_id:0
        });
        options.sort((a,b)=>a.count_type-b.count_type);
        if(options.length<1||options.length>2||
           new Set(options.map(o=>o.count_type)).size!==options.length)
          throw Error('Unsupported Step-Up button layout');
        copy.price_list=options;
        return copy;
      });
    }
    function canDraw(banner){
      const cap=historical.get(banner);
      return !!cap&&(cap.mode==='normal'||(cap.mode==='step_up'&&cap.stepUp&&
        (cap.stepUp.available===true||(cap.stepUp.sideOptions||[]).length>0)));
    }
    function event(api,items,wallet,banner,countType,success){
      const owner=items.length?records.parse(items):null;
      try{
        const result=Memory.alloc(0x80);result.writeByteArray(new Array(0x80).fill(0));
        if(owner)for(const offset of [0,8,16])
          result.add(offset).writePointer(owner.vector.add(offset).readPointer());
        result.add(0x20).writeS32(wallet);
        result.add(0x28).writeU32(banner);
        result.add(0x2c).writeS32(countType);
        const name='GameApiEvent::drawLotteryEventName',
          bytes=Memory.allocUtf8String(name),nameString=Memory.alloc(24);
        nameString.writeByteArray(new Array(24).fill(0));
        nameString.writeU64((Math.ceil((name.length+1)/16)*16)|1);
        nameString.add(8).writeU64(name.length);
        nameString.add(16).writePointer(bytes);
        const message=Memory.alloc(24);message.writeByteArray(new Array(24).fill(0));
        emit(ptr(0),nameString,result,success?1:0,0,message,0);
      }finally{if(owner)owner.dispose();}
    }
    function run(api,banner,countType,route,step,other,numbersCount){
      if(busy)throw Error('Scout request already running');
      if(!ready||![1,2].includes(countType)||route!==2||other!==0||numbersCount!==0)
        throw Error('Unsupported live Scout request');
      const count=countType===1?1:11;
      const cap=banner===555001?null:historical.get(banner);
      if(banner!==555001&&!cap){
        send({event:'scout-historical-draw-blocked',clientId:banner,reason:'not-verified'});
        return;
      }
      let historicalRequest=null;
      if(cap&&cap.mode==='normal'){
        if(step!==0)throw Error('Unexpected normal Scout step');
        const option=cap.options.find(o=>o.count===count);
        if(!option){
          send({event:'scout-historical-draw-blocked',clientId:banner,
            reason:'count-not-enabled',count});
          return;
        }
        historicalRequest={
          clientId:cap.clientId,backendBannerId:cap.backendBannerId,
          sourceTargetId:cap.sourceTargetId,artFile:cap.artFile,
          revision:cap.revision,cost:option.cost
        };
      }else if(cap&&cap.mode==='step_up'){
        const quote=cap.stepUp;
        if(!quote||typeof quote!=='object'){
          send({event:'scout-step-up-draw-blocked',clientId:banner,reason:'quote-missing'});
          return;
        }
        const side=(quote.sideOptions||[]).find(o=>o.count===count);
        if(quote.available===true&&quote.count===count){
          if(step!==0&&step!==quote.step){
            send({event:'scout-step-up-draw-blocked',clientId:banner,
              reason:'step-mismatch',nativeStep:step,quotedStep:quote.step});
            return;
          }
          historicalRequest={
            clientId:cap.clientId,backendBannerId:cap.backendBannerId,
            sourceTargetId:cap.sourceTargetId,artFile:cap.artFile,
            revision:cap.revision,cost:quote.cost,sequence:quote.sequence,step:quote.step
          };
          send({event:'scout-step-up-draw-request',clientId:banner,sideOption:false,
            nativeStep:step,quotedStep:quote.step,sequence:quote.sequence,
            count,cost:quote.cost});
        }else if(side){
          historicalRequest={
            clientId:cap.clientId,backendBannerId:cap.backendBannerId,
            sourceTargetId:cap.sourceTargetId,artFile:cap.artFile,
            revision:cap.revision,cost:side.cost,sequence:null,step:null
          };
          send({event:'scout-step-up-draw-request',clientId:banner,sideOption:true,
            nativeStep:step,quotedStep:quote.step||0,sequence:null,count,cost:side.cost});
        }else{
          send({event:'scout-step-up-draw-blocked',clientId:banner,
            reason:'count-not-enabled',count,expectedCount:quote.count||null});
          return;
        }
      }else if(step!==0){
        throw Error('Unexpected personal Scout step');
      }
      busy=true;
      try{
        const before=state.capture(api);
        const response=request('draw',{capture:before,count,
          ...(historicalRequest?{historical:historicalRequest}:{})});
        const data=response.native_response.data;
        if(!Array.isArray(data.items)||data.items.length!==count)
          throw Error('Unexpected result count');
        for(const item of data.items){
          const local=before.characters.find(c=>
            c.id===item.user_data_id&&c.master_character_id===item.master_data_id);
          if(!local||item.id!==local.id||
             item.master_character_id!==local.master_character_id||
             item.level!==local.level)
            throw Error('Prepared result conflicts with current offline roster');
        }
        if(cap&&cap.mode==='step_up'&&response.nextStepUp){
          cap.stepUp=response.nextStepUp;
          if(nativeLottery&&typeof nativeLottery.updateBanner==='function'){
            const nextPrices=[];
            for(const option of cap.stepUp.sideOptions||[])
              nextPrices.push({count_type:option.count===1?1:2,price:option.cost});
            if(cap.stepUp.available)nextPrices.push({
              count_type:cap.stepUp.count===1?1:2,price:cap.stepUp.cost});
            try{
              nativeLottery.updateBanner(banner,nextPrices,
                cap.stepUp.available?cap.stepUp.step:0);
              send({event:'scout-step-up-native-banner-updated',clientId:banner,
                step:cap.stepUp.available?cap.stepUp.step:0,prices:nextPrices});
            }catch(error){
              send({event:'scout-step-up-native-banner-update-failed',
                clientId:banner,reason:String(error.message)});
            }
          }
          send({event:'scout-step-up-next-quote',clientId:banner,
            backendBannerId:cap.backendBannerId,stepUp:response.nextStepUp,
            stepAdvanced:response.stepAdvanced===true});
        }
        art.begin(data.items.map(item=>item.master_data_id));
        if(visualTrace)visualTrace.begin(data.items.map(item=>item.master_data_id));
        balance(api,data.remain_resource);
        event(api,data.items,data.remain_resource,banner,countType,true);
        const after=state.capture(api);
        if(JSON.stringify(before.characters)!==JSON.stringify(after.characters))
          throw Error('Local character state changed during result event');
        request('ack',{requestKey:response.requestKey});
        send({event:'scout-duplicate-rewards-delivered',drawId:response.drawId,
          rewards:data.items.filter(item=>item.character_replace_item_id>0).map(item=>({
            masterId:item.master_data_id,itemId:item.character_replace_item_id,
            amount:item.replace_item_amount})),persistence:'backend'});
        send({event:'scout-live-result-delivered',drawId:response.drawId,count,
          balance:data.remain_resource,replayed:response.replayed,
          localCharactersUnchanged:true,ownership:'backend',
          historical:Boolean(cap&&cap.mode==='normal'),
          stepUp:Boolean(cap&&cap.mode==='step_up'),
          backendBannerId:response.backendBannerId});
      }catch(error){
        send({event:'scout-live-draw-failed',reason:String(error.message),
          historical:Boolean(cap&&cap.mode==='normal'),
          stepUp:Boolean(cap&&cap.mode==='step_up')});
        event(api,[],state.capture(api).gameApiDiamonds,banner,countType,false);
      }finally{busy=false;}
    }
    return Object.freeze({
      refresh,decorateHistorical,canDraw,run,walletGate,
      dispose(){ready=false;historical.clear();art.dispose();if(visualTrace)visualTrace.dispose();}
    });
  }
  return Object.freeze({create});
})();
