/* P4.48.69 private Photon DEVELOPMENT adapter. No account/reward integration.
 * Installer is explicit. The host must verify the APK/native/boot fingerprints.
 * The working SDK owns connection state, rooms, callbacks and game events.
 */
'use strict';
function installP44869PrivatePhoton(config,env=globalThis){
  if(config.appId!=='9b037705-051b-4962-bb0a-0b18097520db' ||
     config.developmentAnonymous!==true || config.nativeSha256!==
     '76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44')
    throw Error('verified private DEVELOPMENT configuration required');
  if(env.Process.arch!=='arm64' || env.Process.pointerSize!==8)throw Error('ARM64 only');
  const m=env.Process.getModuleByName('libcocos2dcpp.so');
  const sites={
    partyCtor:[0xc9896c,'f657bda9f44f01a9fd7b02a9'],
    sdkCtor:[0x15959ac,'ff0303d187770090841c0053'],
    connectWrapper:[0xc8a300,'f85fbca9f65701a9f44f02a9'],
    predicate:[0xba3f5c,'e0030032c0035fd6f85fbca9'],
    connect:[0x1596b50,'ffc302d1f76302a9977700d0'],
    service:[0x1596e84,'00200091865fcf1700200091'],
    sdkDtor:[0x1596980,'ffc300d1627700f0f35300a9'],
    setPlayerProperties:[0x159d9f0,'ff8300d1f37b00a9e10f00f9'],
    render:[0x15323f0,'fd7bbfa9fd030091a7020b94'],
    partyUpdate:[0xc9d434,'e923bd6df44f01a9fd7b02a9'],
    enableNetworking:[0xc8a284,'f44fbea9fd7b01a9fd430091']
  };
  if(config.nativeFrameBridge===true)Object.assign(sites,{
    roomCreate:[0xc990f0,'f85fbca9f65701a9f44f02a9'],
    connectReturn:[0xc8bab8,'f85fbca9f65701a9f44f02a9'],
    createReturn:[0xc8bca4,'fa67bba9f85f01a9f65702a9'],
    joinReturn:[0xc99a04,'f85fbca9f65701a9f44f02a9']
  });
  if(config.roomDiagnostics===true){
    if(config.nativeFrameBridge!==true)throw Error('room diagnostics require native JNI experiment');
    Object.assign(sites,{
      sdkCreateRoom:[0x1598860,'ff4301d1f35300a993770090'],
      callbackMaster:[0xba2194,'f657bda9f44f01a9fd7b02a9'],
      callbackContext:[0xd5c188,'f44fbea9fd7b01a9fd430091'],
      callbackContextId:[0xb2c9d0,'f44fbea9fd7b01a9fd430091'],
      callbackLookup:[0xba3d18,'f44fbea9fd7b01a9fd430091'],
      callbackQuest:[0xb237b8,'f44fbea9fd7b01a9fd430091'],
      callbackStateEvent:[0xb0f9f8,'fa67bba9f85f01a9f65702a9'],
      callbackItem:[0xdd451c,'08a44ca91f0109eb20010054'],
      callbackAmount:[0xb2d224,'f44fbea9fd7b01a9fd430091'],
      customEventThunk:[0x1805340,'f44fbea9fd7b01a9fd430091'],
      boardNetworkEvent:[0xd994d4,'fc6fbaa9fa6701a9f85f02a9'],
      boardChangeState:[0xd9594c,'fc6fbaa9fa6701a9f85f02a9'],
      boardPartyInfo:[0xd9c370,'f657bda9f44f01a9fd7b02a9'],
      partyLayerCreate:[0xd9cb90,'f44fbea9fd7b01a9fd430091'],
      partyLayerInit:[0xd902f4,'fa67bba9f85f01a9f65702a9'],
      partyViewCreate:[0xd90544,'fd7bbfa9fd0300910f2fff97'],
      partyViewCtor:[0x128093c,'f44fbea9fd7b01a9fd430091'],
      partyViewInit:[0x126caac,'ef3bb66ded33016deb2b026d'],
      tableSizeLayout:[0x16e4c4c,'001040b9c0035fd6ff0301d1'],
      roomPropertiesLayout:[0x15a6268,'00400091c0035fd6ff4300d1'],
      roomMaxLayout:[0x15a6258,'00284039c0035fd601280039']
    });
  }
  for(const [rva,prefix] of Object.values(sites)){
    if(rva+prefix.length/2>m.size)throw Error('address outside native image');
    const bytes=new Uint8Array(m.base.add(rva).readByteArray(prefix.length/2));
    const actual=Array.from(bytes,b=>b.toString(16).padStart(2,'0')).join('');
    if(actual!==prefix)throw Error('P4.48.69 native prefix mismatch');
  }
  const keep=[],handles=[],constructors=new Map(),frames=new Map(),clients=new Map();
  const callbackFrames=new Map();
  let tick=null;
  const nf=(r,ret,args)=>new env.NativeFunction(m.base.add(r),ret,args);
  const jctor=nf(0x16eb394,'void',['pointer','pointer']);
  const authctor=nf(0x1593288,'void',['pointer']);
  const state=nf(0x15955bc,'int',['pointer']);
  const select=nf(0x159aed8,'bool',['pointer','pointer']);
  const enableNetworking=nf(0xc8a284,'void',['pointer','bool']);
  let frame=0;
  function alloc(n){const p=env.Memory.alloc(n);p.writeByteArray(new Uint8Array(n));keep.push(p);return p;}
  function string(s){const p=alloc(128);jctor(p,env.Memory.allocUtf8String(s));return p;}
  const appId=string(config.appId),version=string('saomd-p44869-private-dev-v1');
  const server=string('ns.photonengine.io:5058'),region=string('asia');
  const nickname=string('SAOMD-private-development');
  function report(event,fields={}){if(typeof config.onEvent==='function')config.onEvent({...fields,event,developmentOnly:true});}
  function partyOwner(owner){return owner.readPointer().equals(m.base.add(0x2278718));}
  function hook(name,callbacks){handles.push(env.Interceptor.attach(m.base.add(sites[name][0]),callbacks));}
  // Read only bounded metadata. Never stringify room/player values or keys.
  function pointerInfo(pointer,length=1){
    try{
      const address=pointer.toString();
      if(pointer.isNull())return {address,readable:false};
      const range=env.Process.findRangeByAddress(pointer);
      return {address,readable:!!range && range.protection.includes('r') &&
        pointer.compare(range.base)>=0 && pointer.add(length).compare(range.base.add(range.size))<=0};
    }catch(_){return {readable:false};}
  }
  function tableInfo(pointer){
    const info=pointerInfo(pointer,20);
    if(info.readable){
      try{const count=pointer.add(16).readU32();info.entryCount=count<=4096?count:'outside-diagnostic-bound';}
      catch(_){info.readable=false;}
    }
    return info;
  }
  function entryConditions(table){
    try{
      function need(p,n){if(!pointerInfo(p,n).readable)throw Error('unreadable catalog');return p;}
      function field(t,index,size){
        const vt=t.sub(need(t,4).readS32()),len=need(vt,2).readU16();
        if(len<4 || len>128)throw Error('invalid vtable');
        if(4+index*2+2>len)return null;
        const offset=need(vt.add(4+index*2),2).readU16();
        return offset?need(t.add(offset),size):null;
      }
      const f=field(table,1,4);if(!f)return [];
      const vec=f.add(f.readU32()),count=need(vec,4).readU32();
      if(count>64)throw Error('catalog count exceeds bound');
      const out=[];
      for(let i=0;i<count;i++){
        const element=need(vec.add(4+i*4),4),row=element.add(element.readU32());
        const type=field(row,1,1);
        if(type && type.readU8()===15){
          const id=field(row,2,4),amount=field(row,6,4);
          out.push({type:15,itemId:id?id.readU32():0,requiredAmount:amount?amount.readU32():0});
        }
      }
      return out;
    }catch(_){return null;}
  }
  try {
    if(config.nativeFrameBridge===true){
      if(typeof config.installNativeTick!=='function')throw Error('missing native frame installer');
      tick=config.installNativeTick(m,env);keep.push(tick);
      report('experimental-native-frame-installed');
      for(const name of ['roomCreate','connectReturn','createReturn','joinReturn'])hook(name,{
        onEnter(args){
          this.row=clients.get(args[0].add(8).toString());
          if(this.row && config.roomDiagnostics===true && (name==='createReturn'||name==='joinReturn')){
            this.previousCallback=callbackFrames.get(this.threadId);
            callbackFrames.set(this.threadId,{name,counts:new Map()});this.callbackActive=true;
          }
          if(this.row)report(name+'-enter',name==='roomCreate'?{}:
            name==='connectReturn'?{errorCode:args[1].toInt32()}:
            {localActor:args[1].toInt32(),errorCode:args[4].toInt32(),
             ...(config.roomDiagnostics===true?{roomProperties:tableInfo(args[2]),playerProperties:tableInfo(args[3])}:{})});
          if(this.row && config.roomDiagnostics===true && name==='createReturn' && pointerInfo(args[0].add(0x334),5).readable)
            report('party-room-quest-context',{questId:args[0].add(0x334).readU32(),levelByte:args[0].add(0x338).readU8()});
        },
        onLeave(){
          if(this.row)report(name+'-leave');
          if(this.callbackActive){if(this.previousCallback)callbackFrames.set(this.threadId,this.previousCallback);else callbackFrames.delete(this.threadId);}
        }
      });
      if(config.roomDiagnostics===true){
        hook('sdkCreateRoom',{
          onEnter(args){
            this.row=clients.get(args[0].toString());if(!this.row)return;
            const options=pointerInfo(args[2],36),fields={options};
            if(options.readable){fields.maxPlayers=args[2].add(10).readU8();fields.customProperties=tableInfo(args[2].add(16));}
            report('sdk-room-options',fields);
          },
          onLeave(value){if(this.row)report('sdk-create-room-return',{accepted:!!value.toInt32()});}
        });
        for(const name of ['callbackMaster','callbackContext','callbackContextId','callbackLookup','callbackQuest','callbackStateEvent','callbackItem','callbackAmount'])hook(name,{
          onEnter(args){
            const active=callbackFrames.get(this.threadId);
            this.active=false;
            if(name==='callbackItem' && !this.returnAddress.equals(m.base.add(0xc8be60)))return;
            if(name==='callbackAmount' && !this.returnAddress.equals(m.base.add(0xc8be6c)))return;
            const count=active?active.counts.get(name)||0:0;
            if(active)active.counts.set(name,count+1);
            this.active=!!active && count<16;
            if(!this.active)return;
            this.directLookup=name==='callbackLookup' && this.returnAddress.equals(m.base.add(0xc8bd94));
            const fields={phase:name};
            if(name==='callbackItem')fields.itemId=args[1].toInt32();
            if(name==='callbackQuest')fields.questId=args[1].toInt32();
            if(name==='callbackStateEvent' && pointerInfo(args[0],3).readable)
              fields.stateBytes=[args[0].readU8(),args[0].add(1).readU8(),args[0].add(2).readU8()];
            if(name==='callbackStateEvent' && fields.stateBytes?.[1]===4 && fields.stateBytes[2]===5){
              this.acceptedFrame=active;active.acceptedDepth=(active.acceptedDepth||0)+1;
            }
            report('room-callback-phase-enter',fields);
          },
          onLeave(value){if(this.active){
            report('room-callback-phase-leave',
              {phase:name,...(name==='callbackContextId'?{contextId:value.toInt32()}:
                name==='callbackAmount'?{amount:value.toInt32()}:
                name==='callbackStateEvent'?{}:{result:pointerInfo(value)})});
            if(this.directLookup)report('native-entry-item-requirements',{requirements:entryConditions(value)});
            if(this.acceptedFrame)this.acceptedFrame.acceptedDepth--;
          }}
        });
        hook('customEventThunk',{
          onEnter(args){
            const active=callbackFrames.get(this.threadId);
            if(!active?.acceptedDepth)return;
            this.sceneMarker=true;
            try{
              if(!pointerInfo(args[0],16).readable)throw Error();
              const listener=args[0].add(8).readPointer();
              if(!pointerInfo(listener,168).readable)throw Error();
              const callable=listener.add(160).readPointer();
              if(!pointerInfo(callable,8).readable)throw Error();
              const vtable=callable.readPointer();
              if(!pointerInfo(vtable,56).readable)throw Error();
              const invoke=vtable.add(48).readPointer();
              if(invoke.compare(m.base)<0 || invoke.compare(m.base.add(m.size))>=0)throw Error();
              report('accepted-room-listener-enter',{invokeRva:invoke.sub(m.base).toString(),
                vtableRva:vtable.sub(m.base).toString()});
            }catch(_){report('accepted-room-listener-unresolved');}
          },
          onLeave(){if(this.sceneMarker)report('accepted-room-listener-leave');}
        });
        for(const name of ['boardNetworkEvent','boardChangeState','boardPartyInfo',
          'partyLayerCreate','partyLayerInit','partyViewCreate','partyViewCtor','partyViewInit'])hook(name,{
          onEnter(args){
            const active=callbackFrames.get(this.threadId);
            this.active=!!active?.acceptedDepth;
            if(!this.active)return;
            const count=active.counts.get(name)||0;active.counts.set(name,count+1);
            this.active=count<8;if(!this.active)return;
            report('accepted-room-ui-enter',{phase:name,
              ...(name==='boardChangeState'?{requestedState:args[1].toInt32()}:{}),
              ...(name==='boardNetworkEvent' && pointerInfo(args[0].add(0x344),4).readable?
                {currentState:args[0].add(0x344).readU32()}:{} )});
          },
          onLeave(){if(this.active)report('accepted-room-ui-leave',{phase:name});}
        });
      }
    }
    hook('partyCtor',{
      onEnter(args){this.previous=constructors.get(this.threadId);constructors.set(this.threadId,args[0]);},
      onLeave(){if(this.previous)constructors.set(this.threadId,this.previous);else constructors.delete(this.threadId);}
    });
    hook('sdkCtor',{
      onEnter(args){
        clients.delete(args[0].toString()); // A new unrelated object may reuse this address.
        const owner=constructors.get(this.threadId);
        if(!owner || !args[0].equals(owner.add(8)) || !this.returnAddress.equals(m.base.add(0xc8a148)))return;
        this.row={owner,client:args[0],ready:false,regionSelected:false};
        args[2]=appId;args[3]=version;
      },
      onLeave(){if(this.row){this.row.ready=true;clients.set(this.row.client.toString(),this.row);report('party-client-configured');}}
    });
    hook('sdkDtor',{
      onEnter(args){const row=clients.get(args[0].toString());if(row){row.ready=false;if(tick)tick.retire(row.owner);}clients.delete(args[0].toString());}
    });
    hook('setPlayerProperties',{
      onEnter(args){
        const row=clients.get(args[0].toString());
        if(row && row.ready && !row.requested && partyOwner(row.owner) &&
           this.returnAddress.equals(m.base.add(0x159f1b4))){
          row.requested=true;report('original-party-profile-update-requested');
          if(tick)report(tick.request(row.owner)===1?'native-frame-request-accepted':'native-frame-request-rejected');
        }
      }
    });
    hook('partyUpdate',{
      onEnter(args){
        const row=clients.get(args[0].add(8).toString());
        if(row){
          if(tick)tick.observe(row.owner);
          row.originalUpdateFrame=frame;
          if(!row.originalUpdateSeen){row.originalUpdateSeen=true;report('original-party-update-observed');}
        }
      }
    });
    if(!tick)hook('render',{
      onEnter(){
        frame++;
        // Enable only. Connection and update scheduling must remain in the
        // original engine; do not reenter complex game updates from Frida.
        for(const row of clients.values()){
          if(!row.ready || !row.requested || row.stopped || !partyOwner(row.owner))continue;
          try{
            if(!row.connectAttempted){
              row.connectAttempted=true;enableNetworking(row.owner,1);
              report('original-party-networking-enabled');
            }
          }catch(error){row.stopped=true;report('party-update-stopped',{reason:String(error)});}
        }
      }
    });
    hook('connectWrapper',{
      onEnter(args){
        this.previous=frames.get(this.threadId);
        const row=clients.get(args[0].add(8).toString());
        if(row && row.ready && row.owner.equals(args[0]) && partyOwner(args[0]))frames.set(this.threadId,row);
        else frames.delete(this.threadId);
      },
      onLeave(){if(this.previous)frames.set(this.threadId,this.previous);else frames.delete(this.threadId);}
    });
    hook('predicate',{
      onEnter(){this.allow=!!frames.get(this.threadId) && this.returnAddress.equals(m.base.add(0xc8a334));},
      onLeave(value){if(this.allow){value.replace(env.ptr(0));report('party-connect-gate-opened');}}
    });
    hook('connect',{
      onEnter(args){
        const row=clients.get(args[0].toString());if(!row || !row.ready)return;
        if(!row.auth){row.auth=alloc(512);authctor(row.auth);}
        // Never forward the game's historical authentication data or tokens.
        args[1]=row.auth;args[2]=nickname;args[3]=server;args[4]=env.ptr(0);
        row.regionSelected=false;this.private=true;
      },
      onLeave(value){if(this.private)report(value.toInt32()?'private-connect-request-accepted':'private-connect-request-rejected');}
    });
    hook('service',{
      onEnter(args){this.row=clients.get(args[0].toString());},
      onLeave(){
        if(!this.row || !this.row.ready)return;
        const current=state(this.row.client);
        if(this.row.lastState!==current){this.row.lastState=current;report('party-sdk-state',{value:current});}
        if(!this.row.regionSelected && current===3){
          this.row.regionSelected=!!select(this.row.client,region);
          if(this.row.regionSelected)report('private-asia-region-selected');
        }
      }
    });
  }catch(error){for(const handle of handles)handle.detach();if(tick)tick.dispose();throw error;}
  report('adapter-installed-before-party-construction-required');
  // No detach: reverting endpoints on a live private client is unsafe. Restart
  // the isolated test process with the original boot to remove this adapter.
  return {developmentOnly:true,accountBound:false,installed:true};
}
if(typeof module!=='undefined')module.exports={installP44869PrivatePhoton};
else globalThis.installP44869PrivatePhoton=installP44869PrivatePhoton;
