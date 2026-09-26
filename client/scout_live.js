/* Explicit live mode: hosted ownership; preserves the existing offline character objects. */
'use strict';
globalThis.SAOMDScoutLive = (() => {
  function create(base) {
    const state=SAOMDNativePlayerState.create(base);
    const records=SAOMDNativeScoutResult.create(base,SAOMDNativeCodec.create(base));
    const emit=new NativeFunction(base.add(0xdd8f04),'void',
      ['pointer','pointer','pointer','int','int','pointer','int']);
    const art=SAOMDScoutArtFix.install(base);
    let ready=false, busy=false, sequence=0;
    const wallets=new Set([0xb1a974,0x117bb1c,0x117c9f0,0xcfe1bc,0xfe54bc,0x1137ee4,0x113b818]);
    function walletGate(returnAddress) {
      return ready && wallets.has(returnAddress.sub(base).toInt32());
    }
    function request(action, details) {
      const id=++sequence; let reply;
      const receiver=recv('scout-live-reply-'+id,message=>{reply=message;});
      send({event:'scout-live-request',id,action,...details});
      receiver.wait(); // Native UI thread resumes after host HTTP response (20s/request timeout).
      if(!reply || !reply.ok)throw Error('Backend request incomplete. Retry the same Scout count; see PowerShell.');
      return reply.result;
    }
    function balance(api,value){
      if(!Number.isSafeInteger(value)||value<0||value>0x7fffffff)throw Error('Invalid backend balance');
      api.add(0x620).writeS32(value);
    }
    function refresh(api){
      const result=request('init',{capture:state.capture(api)});
      balance(api,result.balance);ready=true;
      send({event:'scout-live-connected',balance:result.balance,poolCount:result.poolCount,
        syncedCharacters:result.syncedCharacters,addedCharacters:result.addedCharacters,
        serverInventoryCount:result.serverInventoryCount});
    }
    function event(api,items,wallet,banner,countType,success){
      const owner=items.length ? records.parse(items) : null;
      try {
        const result=Memory.alloc(0x80);result.writeByteArray(new Array(0x80).fill(0));
        if(owner)for(const offset of [0,8,16])result.add(offset).writePointer(owner.vector.add(offset).readPointer());
        result.add(0x20).writeS32(wallet);result.add(0x28).writeU32(banner);result.add(0x2c).writeS32(countType);
        const name='GameApiEvent::drawLotteryEventName',bytes=Memory.allocUtf8String(name),nameString=Memory.alloc(24);
        nameString.writeByteArray(new Array(24).fill(0));
        nameString.writeU64((Math.ceil((name.length+1)/16)*16)|1);
        nameString.add(8).writeU64(name.length);nameString.add(16).writePointer(bytes);
        const message=Memory.alloc(24);message.writeByteArray(new Array(24).fill(0));
        emit(ptr(0),nameString,result,success?1:0,0,message,0);
      } finally {if(owner)owner.dispose();}
    }
    function run(api,banner,countType,route,step,other,numbersCount){
      if(busy)throw Error('Scout request already running');
      if(!ready||banner!==555001||![1,2].includes(countType)||route!==2||step!==0||other!==0||numbersCount!==0)
        throw Error('Unsupported live Scout request');
      busy=true;
      try {
        const before=state.capture(api),count=countType===1?1:11;
        const response=request('draw',{capture:before,count});
        const data=response.native_response.data;
        if(!Array.isArray(data.items)||data.items.length!==count)throw Error('Unexpected result count');
        for(const item of data.items){
          const local=before.characters.find(c=>c.id===item.user_data_id && c.master_character_id===item.master_data_id);
          if(!local||item.id!==local.id||item.master_character_id!==local.master_character_id||item.level!==local.level)
            throw Error('Prepared result conflicts with current offline roster');
        }
        art.begin(data.items.map(item=>item.master_data_id));
        balance(api,data.remain_resource);
        event(api,data.items,data.remain_resource,banner,countType,true);
        const after=state.capture(api);
        if(JSON.stringify(before.characters)!==JSON.stringify(after.characters))throw Error('Local character state changed during result event');
        request('ack',{requestKey:response.requestKey});
        send({event:'scout-live-result-delivered',drawId:response.drawId,count,balance:data.remain_resource,
          replayed:response.replayed,localCharactersUnchanged:true,ownership:'backend'});
      } catch(error){
        send({event:'scout-live-draw-failed',reason:String(error.message)});
        event(api,[],state.capture(api).gameApiDiamonds,banner,countType,false);
      } finally {busy=false;}
    }
    return Object.freeze({refresh,run,walletGate,dispose(){ready=false;art.dispose();}});
  }
  return Object.freeze({create});
})();
