/* Explicit live mode: hosted ownership; preserves the existing offline character objects. */
'use strict';
globalThis.SAOMDScoutLive = (() => {
  function create(base) {
    const state=SAOMDNativePlayerState.create(base);
    const records=SAOMDNativeScoutResult.create(base,SAOMDNativeCodec.create(base));
    const emit=new NativeFunction(base.add(0xdd8f04),'void',
      ['pointer','pointer','pointer','int','int','pointer','int']);
    const art=SAOMDScoutArtFix.install(base);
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
        if(!Number.isInteger(cap.clientId)||!Array.isArray(cap.options))
          throw Error('Invalid historical capability');
        historical.set(cap.clientId,cap);
        send({event:'scout-historical-capability',clientId:cap.clientId,
          sourceTargetId:cap.sourceTargetId,artFile:cap.artFile,
          backendBannerId:cap.backendBannerId,revision:cap.revision,
          options:cap.options,poolCount:cap.poolCount});
      }
      balance(api,result.balance);ready=true;
      send({event:'scout-live-connected',helperVersion:'3.2.1',
        balance:result.balance,poolCount:result.poolCount,
        syncedCharacters:result.syncedCharacters,addedCharacters:result.addedCharacters,
        serverInventoryCount:result.serverInventoryCount,
        historicalPlayableCount:historical.size});
      return result;
    }
    function decorateHistorical(entries){
      return entries.map(entry=>{
        const cap=historical.get(entry.info.id);
        if(!cap)return entry;
        const copy=JSON.parse(JSON.stringify(entry));
        copy.info.description='Verified historical rule set; backend draw enabled for the listed options.';
        copy.price_list=cap.options.map(option=>({
          consume_type:1,consume_master_item_id:0,remain_limit_count:0,
          count_type:option.count===1?1:2,price:option.cost,bonus_item_id:0
        }));
        return copy;
      });
    }
    function canDraw(banner){return historical.has(banner);}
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
      if(!ready||![1,2].includes(countType)||route!==2||step!==0||other!==0||numbersCount!==0)
        throw Error('Unsupported live Scout request');
      const count=countType===1?1:11;
      const cap=banner===555001?null:historical.get(banner);
      if(banner!==555001&&!cap){
        send({event:'scout-historical-draw-blocked',clientId:banner,reason:'not-verified'});
        return;
      }
      const option=cap?cap.options.find(o=>o.count===count):null;
      if(cap&&!option){
        send({event:'scout-historical-draw-blocked',clientId:banner,
          reason:'count-not-enabled',count});
        return;
      }
      const historicalRequest=cap?{
        clientId:cap.clientId,backendBannerId:cap.backendBannerId,
        sourceTargetId:cap.sourceTargetId,artFile:cap.artFile,
        revision:cap.revision,cost:option.cost
      }:null;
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
        art.begin(data.items.map(item=>item.master_data_id));
        balance(api,data.remain_resource);
        event(api,data.items,data.remain_resource,banner,countType,true);
        const after=state.capture(api);
        if(JSON.stringify(before.characters)!==JSON.stringify(after.characters))
          throw Error('Local character state changed during result event');
        request('ack',{requestKey:response.requestKey});
        send({event:'scout-live-result-delivered',drawId:response.drawId,count,
          balance:data.remain_resource,replayed:response.replayed,
          localCharactersUnchanged:true,ownership:'backend',
          historical:Boolean(cap),backendBannerId:response.backendBannerId});
      }catch(error){
        send({event:'scout-live-draw-failed',reason:String(error.message),
          historical:Boolean(cap)});
        event(api,[],state.capture(api).gameApiDiamonds,banner,countType,false);
      }finally{busy=false;}
    }
    return Object.freeze({
      refresh,decorateHistorical,canDraw,run,walletGate,
      dispose(){ready=false;historical.clear();art.dispose();}
    });
  }
  return Object.freeze({create});
})();
