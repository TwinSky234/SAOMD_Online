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
  for(const [rva,prefix] of Object.values(sites)){
    if(rva+prefix.length/2>m.size)throw Error('address outside native image');
    const bytes=new Uint8Array(m.base.add(rva).readByteArray(prefix.length/2));
    const actual=Array.from(bytes,b=>b.toString(16).padStart(2,'0')).join('');
    if(actual!==prefix)throw Error('P4.48.69 native prefix mismatch');
  }
  const keep=[],handles=[],constructors=new Map(),frames=new Map(),clients=new Map();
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
  try {
    if(config.nativeFrameBridge===true){
      if(typeof config.installNativeTick!=='function')throw Error('missing native frame installer');
      tick=config.installNativeTick(m,env);keep.push(tick);
      report('experimental-native-frame-installed');
      for(const name of ['roomCreate','connectReturn','createReturn','joinReturn'])hook(name,{
        onEnter(args){
          this.row=clients.get(args[0].add(8).toString());
          if(this.row)report(name+'-enter',name==='roomCreate'?{}:
            name==='connectReturn'?{errorCode:args[1].toInt32()}:
            {localActor:args[1].toInt32(),errorCode:args[4].toInt32()});
        },
        onLeave(){if(this.row)report(name+'-leave');}
      });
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
