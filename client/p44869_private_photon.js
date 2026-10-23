/* P4.48.69 private Photon DEVELOPMENT adapter. No account/reward integration.
 * Installer is explicit. The host must verify the APK/native/boot fingerprints.
 * The working SDK owns connection state, rooms, callbacks and game events.
 */
'use strict';
function inlinePrivateRoomNumber(bytes){
  if(!bytes || bytes.length!==24 || bytes[0]!==10 || bytes[6]!==0)return null;
  for(let i=1;i<=5;i++)if(bytes[i]<48 || bytes[i]>57)return null;
  return String.fromCharCode(...bytes.slice(1,6));
}
function summarizeTownRoster(rows){
  if(!Array.isArray(rows) || rows.length>64)throw Error('Town roster exceeds diagnostic bound');
  const ids=new Set(),actors=new Set();let zeroIds=0,duplicateIds=0;
  for(const row of rows){
    if(typeof row.uid!=='string' || !/^[0-9]{1,20}$/.test(row.uid) ||
       !Number.isInteger(row.actor) || row.actor<1)throw Error('Invalid Town roster metadata');
    if(row.uid==='0')zeroIds++;
    if(ids.has(row.uid))duplicateIds++;
    ids.add(row.uid);actors.add(row.actor);
  }
  return {players:rows.length,distinctActors:actors.size,zeroIds,duplicateIds};
}
function validateTownPeerSnapshot(value){
  if(!value || value.version!==1 || typeof value.uid!=='string' || !/^[1-9][0-9]{8,9}$/.test(value.uid) ||
     Number(value.uid)<100000000 || Number(value.uid)>2147483647 ||
     !Number.isInteger(value.characterId) || value.characterId<1 || value.characterId>4096 ||
     !Number.isInteger(value.masterId) || value.masterId<1 || value.masterId>0xffffffff ||
     !Number.isInteger(value.level) || value.level<1 || value.level>1000)throw Error('Invalid public Town snapshot');
  return Object.freeze({version:1,uid:value.uid,characterId:value.characterId,masterId:value.masterId,level:value.level});
}
function installP44869PrivatePhoton(config,env=globalThis){
  if(config.appId!=='9b037705-051b-4962-bb0a-0b18097520db' ||
     config.developmentAnonymous!==true || ![
       '76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44',
       '482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58'].includes(config.nativeSha256))
    throw Error('verified private DEVELOPMENT configuration required');
  if(env.Process.arch!=='arm64' || env.Process.pointerSize!==8)throw Error('ARM64 only');
  const m=env.Process.getModuleByName('libcocos2dcpp.so');
  const staticIdentity=config.nativeIdentityPatch;
  if(config.nativeSha256!=='76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'){
    if(!staticIdentity || staticIdentity.version!==1 || staticIdentity.patchedSha256!==config.nativeSha256 ||
       staticIdentity.sourceSha256!=='76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44')
      throw Error('Pinned static native identity profile required');
  }else if(staticIdentity)throw Error('Static native identity profile with unpatched library');
  if(staticIdentity){
    const readHex=(r,n)=>{
      if(!Number.isInteger(r)||r<0||r+n>m.size)throw Error('Static identity range outside module');
      return Array.from(new Uint8Array(m.base.add(r).readByteArray(n)),b=>b.toString(16).padStart(2,'0')).join('');
    };
    if(!/^[a-f0-9]{256,512}$/.test(staticIdentity.codeHex) ||
       readHex(staticIdentity.codeRva,staticIdentity.codeHex.length/2)!==staticIdentity.codeHex ||
       readHex(staticIdentity.dataRva,17)!=='53414f4d442d544f574e2d49442d563100' ||
       !Array.isArray(staticIdentity.patches)||staticIdentity.patches.length!==2)
      throw Error('Static identity code or data guard mismatch');
    for(let i=0;i<2;i++){
      const p=staticIdentity.patches[i];
      if(p.siteRva!==[0xc8a358,0xc8a3b4][i] || !/^[a-f0-9]{8}$/.test(p.patchedHex) ||
         readHex(p.siteRva,4)!==p.patchedHex)throw Error('Static identity load guard mismatch');
    }
  }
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
    stateLayout:[0x15955bc,'00b041b9c0035fd600c00991'],
    selectRegion:[0x159aed8,'ff0301d1f35300a9747700d0'],
    roomCreate:[0xc990f0,'f85fbca9f65701a9f44f02a9'],
    connectReturn:[0xc8bab8,'f85fbca9f65701a9f44f02a9'],
    createReturn:[0xc8bca4,'fa67bba9f85f01a9f65702a9'],
    joinReturn:[0xc99a04,'f85fbca9f65701a9f44f02a9']
  });
  if(config.townNetwork===true)Object.assign(sites,{
    townCtor:[0xca2568,'f657bda9f44f01a9fd7b02a9'],
    townStart:[0xca3e54,'f85fbca9f65701a9f44f02a9'],
    townUpdate:[0xc8aed4,'f44fbea9fd7b01a9fd430091'],
    townRoom:[0xca29c8,'fc6fbda9f44f01a9fd7b02a9'],
    townJoined:[0xca2c08,'fa67bba9f85f01a9f65702a9'],
    townCreated:[0xca3430,'fa67bba9f85f01a9f65702a9'],
    townDirectJoined:[0xca2ed8,'fc6fbaa9fa6701a9f85f02a9'],
    townJoinOrCreated:[0xca3628,'fa67bba9f85f01a9f65702a9'],
    stackFailure:[0x97c200,'10d800f011ba47f910c23d91'],
    townRoster:[0xc8b0ac,'fc6fbaa9fa6701a9f85f02a9'],
    townLogicUpdate:[0xe83974,'e923bb6df85f01a9f65702a9'],
    townSnapshot:[0xc8fff8,'fc6fbaa9fa6701a9f85f02a9'],
    fetchOtherUsers:[0xde3434,'fc6fbaa9fa6701a9f85f02a9'],
    otherUserLookup:[0xdde154,'f44fbea9fd7b01a9fd430091'],
    profileCharacterLookup:[0xc7b2b8,'e80300aa000540f9800000b4'],
    connectionIdentityRead:[0xc8a340,'f50300aaa04302d14a92f397'],
    fieldUpdate:[0xee002c,'e923bd6df44f01a9fd7b02a9'],
    nodeDestructor:[0x17adc88,'f44fbea9fd7b01a9fd430091'],
    nodeDestructorThunk:[0x17b2958,'ccecff17f44fbea9fd7b01a9']
  });
  if(config.restoreTownPeerProfiles===true){
    if(config.townNetwork!==true || !staticIdentity)throw Error('Town peer profiles require mapped static identity');
    Object.assign(sites,{
      townMessage:[0xe84098,'fa67bba9f85f01a9f65702a9'],
      dummyPeerMaster:[0x12c0b68,'e00318aa00013fd6e0030032'],
      peerLevelPublish:[0x12c0b8c,'e00318aa60bae697'],
      sendTownMessage:[0xc8c628,'f85fbca9f65701a9f44f02a9'],
      packetIntGetter:[0xc8f604,'f44fbea9fd7b01a9fd430091'],
      packetIntSetter:[0xc97578,'f657bda9f44f01a9fd7b02a9']
    });
  }
  if(config.repairEmptyPartyName===true){
    if(config.nativeFrameBridge!==true)throw Error('Party number recovery requires the native frame bridge');
    Object.assign(sites,{
      partyNameBranch:[0xc9911c,'688a4c391f05007141030054'],
      partyNameGenerate:[0xc99128,'74820a912100a052e1d39072'],
      partyNumberPublish:[0xc9918c,'e0430491b856f39768024d39']
    });
  }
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
  const callbackFrames=new Map(),fieldDiagnostics=new Map();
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
  const townVersion=config.townNetwork===true?string(env.SAOMDMultiplayerIdentityProbe?
    (staticIdentity?(config.restoreTownPeerProfiles===true?'saomd-p44869-private-town-dev-v4':'saomd-p44869-private-town-dev-v3'):'saomd-p44869-private-town-dev-v2'):
    'saomd-p44869-private-town-dev-v1'):null;
  const server=string('ns.photonengine.io:5058'),region=string('asia');
  const nickname=string('SAOMD-private-development');
  function report(event,fields={}){if(typeof config.onEvent==='function')config.onEvent({...fields,event,developmentOnly:true});}
  function partyOwner(owner){return owner.readPointer().equals(m.base.add(0x2278718));}
  function validOwner(row){return row.owner.readPointer().equals(m.base.add(row.kind==='town'?0x2278c58:0x2278718));}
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
    if(config.repairEmptyPartyName===true)hook('partyNumberPublish',{
      onEnter(){
        const owner=this.context.x19,row=clients.get(owner.add(8).toString());
        if(!row || row.kind!=='party' || !validOwner(row) || owner.add(0x322).readU8()!==1)return;
        const source=new Uint8Array(owner.add(0x2a0).readByteArray(24));
        const number=inlinePrivateRoomNumber(source);
        if(number===null)return;
        const target=owner.add(0x340),old=new Uint8Array(target.readByteArray(24));
        // The original public-number field is distinct from the Photon room
        // name. Fill an absent field before native room properties are built.
        // Retries may replace only the same number previously supplied here.
        if(old[0]!==0 && inlinePrivateRoomNumber(old)!==row.lastPrivateNumber)return;
        const value=new Uint8Array(24);value[0]=10;
        value.set(source.slice(1,6),1);target.writeByteArray(value);
        row.lastPrivateNumber=number;
        report('private-party-number-published',{number});
      }
    });
    if(config.townNetwork===true){
      let lastLogic='',snapshotReports=0,fetchReports=0;
      const peerProfiles=new Set(),profileReports=new Set();
      const readMaster=nf(0xb2c9d0,'uint',['pointer']);
      const peerSnapshots=new Map();
      function activeTown(){return Array.from(clients.values()).find(r=>r.kind==='town' && r.identity && validOwner(r) && r.owner.add(0x298).readU8()===5);}
      function isRoomPeer(uid){
        const row=activeTown();if(!row || uid===row.identity.native_user_id || uid===row.identity.local_native_user_id)return false;
        const begin=row.owner.add(0x2d0).readPointer(),end=row.owner.add(0x2d8).readPointer(),bytes=end.sub(begin).toInt32();
        if(bytes<0 || bytes>64*16 || bytes%16 || !pointerInfo(begin,bytes).readable)return false;
        for(let i=0;i<bytes;i+=16)if(begin.add(i).readU64().toString()===uid)return true;
        return false;
      }
      function readyPeer(uid){return isRoomPeer(uid)?peerSnapshots.get(uid):null;}
      let setPacketInt,getPacketInt,getPacketUid,getPacketType,readLevel;
      const extraKeys=config.restoreTownPeerProfiles===true?alloc(3):null;
      const extraValues=config.restoreTownPeerProfiles===true?alloc(12):null;
      if(config.restoreTownPeerProfiles===true){
        setPacketInt=nf(0xc97578,'void',['pointer','pointer','pointer']);
        getPacketInt=nf(0xc8f604,'uint',['pointer','int']);
        getPacketUid=nf(0xc951a4,'uint64',['pointer']);getPacketType=nf(0xc9519c,'int',['pointer']);
        readLevel=nf(0xb2d224,'int',['pointer']);
        const masterInstance=nf(0xba2194,'pointer',[]),masterLookup=nf(0xb31cf4,'pointer',['pointer','uint']);
        extraKeys.writeByteArray(new Uint8Array([0xc0,0xc1,0xc2]));
        const setPacketUid=nf(0xc98680,'void',['pointer','pointer','pointer']);
        const uidKey=alloc(1),uidValue=alloc(8),messageView=alloc(8);uidKey.writeU8(2);
        let uidReports=0;
        hook('sendTownMessage',{
          onEnter(args){
            // Reuse this already validated large send hook for battle identity.
            env.SAOMDCoopBattleLifecycle?.translateBattleSender?.(args[0],args[2]);
            const row=clients.get(args[0].add(8).toString());
            if(!row || row.kind!=='town' || !row.identity || !validOwner(row) || row.owner.add(0x298).readU8()!==5)return;
            messageView.writePointer(args[2]);
            if(getPacketUid(messageView).toString()!==row.identity.local_native_user_id)return;
            uidValue.writeU64(env.uint64(row.identity.native_user_id));
            setPacketUid(args[2],uidKey,uidValue);
            if(uidReports++<4)report('town-original-message-identity-translated');
          }
        });
        hook('townMessage',{
          onEnter(args){
            if(!activeTown() || getPacketType(args[1])!==4)return;
            try{
              const uid=getPacketUid(args[1]).toString();if(!isRoomPeer(uid))return;
              const value=validateTownPeerSnapshot({uid,version:getPacketInt(args[1],0xc0),
                masterId:getPacketInt(args[1],0xc1),level:getPacketInt(args[1],0xc2),characterId:getPacketInt(args[1],4)});
              if(masterLookup(masterInstance(),value.masterId).isNull())throw Error('Peer master absent from original catalog');
              for(const key of peerSnapshots.keys())if(!isRoomPeer(key))peerSnapshots.delete(key);
              if(!peerSnapshots.has(uid) && peerSnapshots.size>=64)return;
              const old=peerSnapshots.get(uid);peerSnapshots.set(uid,value);
              if(!old || old.masterId!==value.masterId || old.characterId!==value.characterId)
                report('town-public-peer-character-received',{masterId:value.masterId,characterId:value.characterId});
            }catch(_){report('town-peer-character-metadata-rejected');}
          }
        });
        hook('dummyPeerMaster',{
          onEnter(){
            const character=this.context.x24;
            if(!pointerInfo(character,0x70).readable)return;
            const uid=character.add(0x68).readU64().toString(),value=readyPeer(uid);
            if(!value)return;
            character.add(0x10).writeU32(value.characterId);
            this.context.x1=env.ptr(value.masterId);
            report('town-original-peer-character-configured',{masterId:value.masterId,characterId:value.characterId});
          }
        });
        hook('peerLevelPublish',{
          onEnter(){
            const character=this.context.x24;if(!pointerInfo(character,0x70).readable)return;
            const value=readyPeer(character.add(0x68).readU64().toString());
            if(value && character.add(0x10).readU32()===value.characterId)this.context.x1=env.ptr(value.level);
          }
        });
      }
      hook('otherUserLookup',{
        onEnter(args){
          this.coopPeer=env.SAOMDCoopPeerProfiles?.lookupPeer(args[1]);
          this.peer=false;
          if(config.restoreTownPeerProfiles!==true && ![0xb99b08,0xb99d24,0xb9a390,0xe8451c,0xca4c54,0xca718c].some(r=>this.returnAddress.equals(m.base.add(r))))return;
          const row=Array.from(clients.values()).find(r=>r.kind==='town' && r.identity && validOwner(r));
          if(!row || row.owner.add(0x298).readU8()!==5)return;
          const uid=args[1].toString();
          this.peer=uid!==env.ptr(Number(row.identity.local_native_user_id)).toString();
          this.uid=args[1];
          this.uidDecimal=args[1].toUInt32().toString();
        },
        onLeave(value){
          if(this.coopPeer)env.SAOMDCoopPeerProfiles?.inspectProfile(this.coopPeer,value);
          if(!this.peer || value.isNull() || !pointerInfo(value,0x60).readable)return;
          if(config.restoreTownPeerProfiles===true && isRoomPeer(this.uidDecimal)){
            const expected=readyPeer(this.uidDecimal),character=value.add(8).readPointer(),user=value.readPointer();
            if(!expected || !pointerInfo(user,8).readable || user.readU64().toString()!==expected.uid || !pointerInfo(character,0x70).readable ||
               character.add(0x10).readU32()!==expected.characterId ||
               character.add(0x68).readU64().toString()!==expected.uid ||
               readMaster(character.add(0x18))!==expected.masterId){value.replace(env.ptr(0));return;}
          }
          peerProfiles.add(value.toString());
          const key=value.toString();if(profileReports.has(key) || profileReports.size>=16)return;
          profileReports.add(key);
          try{
            const user=value.readPointer(),character=value.add(8).readPointer();
            const data={hasUser:pointerInfo(user,8).readable,hasCharacter:pointerInfo(character,0x70).readable,
              characterCount:value.add(0x58).readU64().toString()};
            if(data.hasUser)data.userIdMatchesRequested=user.readU64().toString()===this.uid.toUInt32().toString();
            if(data.hasCharacter){data.selectedLocalId=character.add(0x10).readU32();data.selectedMasterId=readMaster(character.add(0x18));}
            report('town-native-peer-profile',data);
          }catch(_){report('town-native-peer-profile-unavailable');}
        }
      });
      let characterReports=0;
      hook('profileCharacterLookup',{
        onEnter(args){this.coopProfile=args[0];this.peer=peerProfiles.has(args[0].toString());this.characterId=args[1].toInt32();},
        onLeave(value){
          env.SAOMDCoopPeerProfiles?.inspectCharacter(this.coopProfile,this.characterId,value);
          if(!this.peer || characterReports>=12)return;characterReports++;
          const data={requestedLocalId:this.characterId,found:!value.isNull()};
          if(pointerInfo(value,0x40).readable){data.returnedLocalId=value.add(0x10).readU32();data.returnedMasterId=readMaster(value.add(0x18));}
          report('town-native-peer-character',data);
        }
      });
      hook('townLogicUpdate',{
        onEnter(args){
          const logic=args[0];
          if(!pointerInfo(logic,0x45).readable || !logic.readPointer().equals(m.base.add(0x22bf440)))return;
          const network=logic.add(0x38).readPointer();
          const row=clients.get(network.add(8).toString());
          if(!row || row.kind!=='town' || !validOwner(row))return;
          const data={profileFetchEnabled:logic.add(0x44).readU8(),state:network.add(0x298).readU8()};
          if(data.state!==5)peerSnapshots.clear();
          const api=m.base.add(0x24abf60).readPointer();
          if(pointerInfo(api,0x1f0).readable){
            data.cachedProfiles=api.add(0x1d0).readU64().toString();
            data.cachedAlternateProfiles=api.add(0x1e8).readU64().toString();
          }
          const context=m.base.add(0x24aa490).readPointer();
          if(pointerInfo(context,0x2a0).readable){
            const bytes=context.add(0x298).readPointer().sub(context.add(0x290).readPointer()).toInt32();
            if(bytes>=0 && bytes<=64*8 && bytes%8===0)data.playerObjects=bytes/8;
          }
          const key=JSON.stringify(data);if(key!==lastLogic){lastLogic=key;report('town-original-profile-gate',data);}
        }
      });
      hook('townSnapshot',{
        onEnter(args){
          this.publicSnapshot=null;
          if(!this.returnAddress.equals(m.base.add(0xe83a58)))return;
          const row=Array.from(clients.values()).find(r=>r.kind==='town' && r.identity && validOwner(r));
          if(!row || row.owner.add(0x298).readU8()!==5)return;
          const matchesLocal=args[1].equals(env.ptr(Number(row.identity.local_native_user_id)));
          // Original TownLogic constructs a temporary type-4 snapshot here.
          // Translate only its value argument; the local player and save retain
          // their original UID/owner references. Original serializer owns data.
          if(matchesLocal)args[1]=env.ptr(Number(row.identity.native_user_id));
          if(matchesLocal && config.restoreTownPeerProfiles===true){
            const characterId=args[3].toInt32(),registry=env.SAOMDR5CompactNativeRegistry?.snapshot();
            const selected=registry?.rows.find(r=>r.localId===characterId);
            const api=m.base.add(0x24abf60).readPointer();
            if(selected && pointerInfo(api,0xf0).readable){
              const begin=api.add(0xe0).readPointer(),end=api.add(0xe8).readPointer(),bytes=end.sub(begin).toInt32();
              if(bytes>0 && bytes<=4096*8 && bytes%8===0 && pointerInfo(begin,bytes).readable){
                for(let i=0;i<bytes;i+=8){
                  const character=begin.add(i).readPointer();
                  if(!pointerInfo(character,0x98).readable || character.add(0x10).readU32()!==characterId ||
                     character.add(0x68).readU64().toString()!==row.identity.local_native_user_id)continue;
                  const masterId=readMaster(character.add(0x18));if(masterId!==selected.masterId)break;
                  this.publicSnapshot=validateTownPeerSnapshot({uid:row.identity.native_user_id,version:1,
                    characterId,masterId,level:readLevel(character.add(0x70))});
                  this.message=args[0];break;
                }
              }
            }
          }
          if(snapshotReports++<4)report('town-original-snapshot-identity',{
            matchesLocal,translated:matchesLocal,
            matchesWire:args[1].equals(env.ptr(Number(row.identity.native_user_id))),
            selectedLocalId:args[3].toInt32(),
            selectedMasterId:env.SAOMDR5CompactNativeRegistry?.snapshot()?.rows.find(r=>r.localId===args[3].toInt32())?.masterId ?? 0});
        },
        onLeave(){
          if(!this.publicSnapshot)return;
          const values=[1,this.publicSnapshot.masterId,this.publicSnapshot.level];
          for(let i=0;i<3;i++){
            extraValues.add(i*4).writeU32(values[i]);
            setPacketInt(this.message.readPointer(),extraKeys.add(i),extraValues.add(i*4));
          }
        }
      });
      hook('fetchOtherUsers',{
        onEnter(args){
          const originalTownCall=[0xe83bc4,0xe84580].some(r=>this.returnAddress.equals(m.base.add(r)));
          if(!originalTownCall){
            // Co-op receives freshly published room-bound character metadata.
            // Bypass the offline random-profile cache only for those peers.
            if(env.SAOMDCoopPeerProfiles?.requested(args[1]))args[3]=env.ptr(0);
            return;
          }
          const vector=args[1];if(!pointerInfo(vector,16).readable)return;
          const count=vector.add(8).readPointer().sub(vector.readPointer()).toInt32()/8;
          if(!Number.isInteger(count) || count<0 || count>64)return;
          let accepted=count;
          if(config.restoreTownPeerProfiles===true && activeTown()){
            const begin=vector.readPointer();if(count && !pointerInfo(begin,count*8).readable)return;
            accepted=0;
            for(let i=0;i<count;i++){
              const entry=begin.add(i*8),uid=entry.readU64().toString();
              if(readyPeer(uid)){if(accepted!==i)begin.add(accepted*8).writeByteArray(entry.readByteArray(8));accepted++;}
            }
            // This is the caller-owned temporary vector<uint64_t>, not an
            // account roster. Capacity and allocation remain with the caller.
            vector.add(8).writePointer(begin.add(accepted*8));
          }
          if(fetchReports++<8)report('town-original-peer-profile-request',{players:count,accepted});
        }
      });
      if(!staticIdentity)hook('connectionIdentityRead',{
        onEnter(){
          const owner=this.context.x19,row=clients.get(owner.add(8).toString());
          if(!row || row.kind!=='town' || !row.identity || !validOwner(row))return;
          const value=this.context.x0;
          if(!pointerInfo(value,0xa8).readable ||
             value.add(0x80).readU64().toString()!==row.identity.local_native_user_id){
            report('town-connection-identity-read-mismatch');return;
          }
          // At this pinned caller, x21 is used only to read UID (+0x80),
          // name (+0x88..0x9f) and auth flag (+0xa0), then overwritten with
          // a stack address. No GameApi methods or destructors consume it.
          // Return a process-retained read projection only to this caller;
          // the original singleton, save and owned objects are untouched.
          const shadow=alloc(0xa8);
          shadow.add(0x80).writeByteArray(value.add(0x80).readByteArray(0x28));
          shadow.add(0x80).writeU64(env.uint64(row.identity.native_user_id));
          this.context.x0=shadow;row.identityPublished=true;
          report('town-account-wire-identity-published');
        }
      });
      hook('fieldUpdate',{
        onEnter(args){
          const town=Array.from(clients.values()).some(row=>row.kind==='town' && validOwner(row) &&
            row.owner.add(0x298).readU8()===5);
          if(!town)return;
          const field=args[0];
          if(!pointerInfo(field,0x368).readable)return;
          const fieldVtable=field.readPointer();
          const target=field.add(0x360).readPointer();
          if(target.isNull() || !pointerInfo(target,8).readable)return;
          const vtable=target.readPointer();
          if(!pointerInfo(vtable.add(0x520),8).readable)return;
          const getter=vtable.add(0x520).readPointer();
          const key=[fieldVtable,vtable,getter].map(p=>p.sub(m.base).toString()).join(':');
          if(fieldDiagnostics.size<64 && fieldDiagnostics.get(field.toString())!==key){
            fieldDiagnostics.set(field.toString(),key);
            report('town-field-controller-dispatch',{fieldVtableRva:fieldVtable.sub(m.base).toString(),
              controllerVtableRva:vtable.sub(m.base).toString(),getterRva:getter.sub(m.base).toString()});
          }
          const invalidGetter=getter.equals(m.base.add(0x17adc88)) ||
            (vtable.equals(m.base.add(0x221dd78)) && getter.equals(m.base.add(0x17b2958)));
          if(!fieldVtable.equals(m.base.add(0x22cae90)) || !invalidGetter)return;
          // Field::update already handles a null weak controller. A node
          // destructor (including the observed Node-vtable branch thunk) cannot
          // be the expected controller getter. Reject this
          // exact invalid dispatch, preserving live/unknown controller types.
          field.add(0x360).writePointer(env.ptr(0));
          report('town-invalid-field-controller-cleared',{vtableRva:vtable.sub(m.base).toString()});
        }
      });
      if(typeof env.Process.setExceptionHandler==='function')env.Process.setExceptionHandler(details=>{
        try{
          const address=p=>p && p.compare(m.base)>=0 && p.compare(m.base.add(m.size))<0?
            p.sub(m.base).toString():'outside-game';
          const frames=[];let fp=details.context.fp || details.context.x29;
          for(let i=0;fp && i<8 && pointerInfo(fp,16).readable;i++){
            const saved=fp.add(8).readPointer();frames.push(address(saved));
            const next=fp.readPointer();
            if(next.compare(fp)<=0 || next.sub(fp).toInt32()>65536)break;
            fp=next;
          }
          report('native-fatal-context',{type:details.type,pcRva:address(details.context.pc),
            lrRva:address(details.context.lr),frames,operation:details.memory?.operation || 'unknown'});
        }catch(_){}
        return false; // Always propagate the original fatal exception.
      });
      hook('townRoster',{
        onEnter(args){
          const row=clients.get(args[0].add(8).toString());
          this.row=row && row.kind==='town' && validOwner(row)?row:null;
          this.party=row && row.kind==='party' && validOwner(row)?row:null;
        },
        onLeave(){
          if(this.party && env.SAOMDQuestCoopDirectory){env.SAOMDQuestCoopDirectory.aliasPartyRoster(this.party.owner);return;}
          if(!this.row || !validOwner(this.row))return;
          try{
            const first=this.row.owner.add(0x2d0).readPointer(),end=this.row.owner.add(0x2d8).readPointer();
            const bytes=end.sub(first).toInt32();
            if(bytes<0 || bytes>64*16 || bytes%16 || bytes && !pointerInfo(first,bytes).readable)
              throw Error('Invalid roster bounds');
            const rows=[],wireRows=[];
            const localActor=this.row.identity?this.row.owner.add(0x318).readU32():0;
            let aliases=0;
            for(let off=0;off<bytes;off+=16){
              const entry=first.add(off),actor=entry.add(8).readU32();
              let uid=entry.readU64().toString();
              wireRows.push({uid,actor});
              if(this.row.identity && actor===localActor && uid===this.row.identity.native_user_id){
                entry.writeU64(env.uint64(this.row.identity.local_native_user_id));
                uid=this.row.identity.local_native_user_id;aliases++;
              }
              rows.push({uid,actor});
            }
            if(aliases && !this.row.localAliasReported){this.row.localAliasReported=true;
              report('town-local-roster-identity-aliased',{aliases});}
            if(this.row.identity && staticIdentity){
              const wireSummary=summarizeTownRoster(wireRows),summaryKey=JSON.stringify(wireSummary);
              if(summaryKey!==this.row.rawWireSummary){this.row.rawWireSummary=summaryKey;
                report('town-wire-roster-summary',wireSummary);}
              const wireKey=[localActor,aliases,rows.length].join(':');
              if(wireKey!==this.row.wireIdentityKey){this.row.wireIdentityKey=wireKey;
                report('town-wire-roster-identity-readback',{localActor,wireLocalMatches:aliases,players:rows.length});}
            }
            const summary=summarizeTownRoster(rows),key=JSON.stringify(summary);
            if(key!==this.row.rosterSummary){this.row.rosterSummary=key;report('town-roster-summary',summary);}
          }catch(_){if(!this.row.rosterErrorReported){this.row.rosterErrorReported=true;
            report('town-roster-diagnostic-unavailable');}}
        }
      });
      hook('townCtor',{
        onEnter(args){this.previous=constructors.get(this.threadId);constructors.set(this.threadId,{owner:args[0],kind:'town'});},
        onLeave(){if(this.previous)constructors.set(this.threadId,this.previous);else constructors.delete(this.threadId);}
      });
      for(const name of ['townStart','townUpdate','townRoom','townJoined','townCreated','townDirectJoined','townJoinOrCreated'])hook(name,{
        onEnter(args){
          this.row=clients.get(args[0].add(8).toString());
          if(!this.row || this.row.kind!=='town' || !validOwner(this.row)){this.row=null;return;}
          this.identityTown=name==='townUpdate';
          if(name==='townUpdate'){
            if(this.row.updateSeen){this.row=null;return;}
            this.row.updateSeen=true;
          }
          report(name+'-enter',{network:'town',state:args[0].add(0x298).readU8(),
            enabled:args[0].add(0x321).readU8(),mode:args[0].add(0x322).readU8(),
            ...(['townJoined','townCreated','townDirectJoined','townJoinOrCreated'].includes(name)?
              {localActor:args[1].toInt32(),errorCode:args[4].toInt32()}:{} )});
        },
        onLeave(){
          if(this.identityTown && env.SAOMDMultiplayerIdentityProbe){
            try{env.SAOMDMultiplayerIdentityProbe.poll();}catch(_){}
          }
          if(this.row)report(name+'-leave',{network:'town'});
        }
      });
    }
    if(config.nativeFrameBridge===true){
      if(typeof config.installNativeTick!=='function')throw Error('missing native frame installer');
      tick=config.installNativeTick(m,env);keep.push(tick);
      if(config.townNetwork===true && typeof tick.traceStackFailure==='function')
        tick.traceStackFailure(m.base.add(0x247ff70),m.base);
      if(typeof tick.configureRegion!=='function' || typeof tick.track!=='function' ||
         tick.configureRegion(m.base.add(0x15955bc),m.base.add(0x159aed8),region)!==1)
        throw Error('compiled Photon region selector unavailable');
      report('experimental-native-frame-installed');
      for(const name of ['roomCreate','connectReturn','createReturn','joinReturn'])hook(name,{
        onEnter(args){
          this.row=clients.get(args[0].add(8).toString());
          if(this.row && name==='roomCreate' && this.row.kind==='party' &&
             config.repairEmptyPartyName===true && validOwner(this.row) &&
             args[0].add(0x298).readU8()===3 && args[0].add(0x322).readU8()===0 &&
             args[0].add(0x2a0).readU8()===0 && args[0].add(0x334).readU32()>0){
            // This is already the original CREATE operation, not a search/join.
            // Its empty, inline std::string cannot identify a numbered room.
            // Select the preserved native number generator; Photon still decides
            // whether the resulting real room name can be created.
            args[0].add(0x322).writeU8(1);
            report('empty-party-name-native-generator-enabled');
          }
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
      onEnter(args){this.previous=constructors.get(this.threadId);constructors.set(this.threadId,{owner:args[0],kind:'party'});},
      onLeave(){if(this.previous)constructors.set(this.threadId,this.previous);else constructors.delete(this.threadId);}
    });
    hook('sdkCtor',{
      onEnter(args){
        clients.delete(args[0].toString()); // A new unrelated object may reuse this address.
        const construction=constructors.get(this.threadId),owner=construction?.owner;
        if(!owner || !args[0].equals(owner.add(8)) || !this.returnAddress.equals(m.base.add(0xc8a148)))return;
        this.row={owner,client:args[0],kind:construction.kind,ready:false,regionSelected:false};
        args[2]=appId;args[3]=construction.kind==='town'?townVersion:version;
      },
      onLeave(){if(this.row){
        this.row.ready=true;clients.set(this.row.client.toString(),this.row);
        if(tick && tick.track(this.row.owner,m.base.add(this.row.kind==='town'?0x2278c58:0x2278718))!==1)
          throw Error('compiled Photon client tracking rejected');
        report(this.row.kind+'-client-configured');
      }}
    });
    hook('sdkDtor',{
      onEnter(args){const row=clients.get(args[0].toString());if(row){
        if(row.kind==='party' && env.SAOMDQuestCoopDirectory)env.SAOMDQuestCoopDirectory.partyRetire(row.owner);
        row.ready=false;if(tick)tick.retire(row.owner);}clients.delete(args[0].toString());}
    });
    hook('setPlayerProperties',{
      onEnter(args){
        const row=clients.get(args[0].toString());
        if(row && row.kind==='party'){
          env.SAOMDCoopBattleLifecycle?.finishReturnedSession?.(row.owner);
          if(row.requested && row.owner.add(0x1b8).readU32()===1 && row.owner.add(0x298).readU8()===9 && row.owner.add(0x483).readU8()===0){
            if(tick){tick.retire(row.owner);if(tick.track(row.owner,m.base.add(0x2278718))!==1)throw Error('Party rearm tracking rejected');}
            env.SAOMDQuestCoopDirectory?.partyRetire?.(row.owner);
            row.requested=false;report('ended-party-request-rearmed');
          }
        }
        if(row && row.ready && !row.requested && partyOwner(row.owner) &&
           this.returnAddress.equals(m.base.add(0x159f1b4))){
          row.requested=true;report('original-party-profile-update-requested');
          if(tick){
            if(env.SAOMDQuestCoopDirectory && typeof env.SAOMDQuestCoopDirectory.deferPartyStart==='function'){
              env.SAOMDQuestCoopDirectory.deferPartyStart(row.owner,
                ()=>{tick.retire(row.owner);if(tick.track(row.owner,m.base.add(0x2278718))!==1)throw Error('Party tracking rejected');},
                (decision)=>{if(typeof tick.requestRole!=='function')throw Error('Explicit party role unavailable');
                  report(tick.requestRole(row.owner,decision==='join'?0:1)===1?'native-frame-request-accepted':'native-frame-request-rejected');});
            }else report(tick.request(row.owner)===1?'native-frame-request-accepted':'native-frame-request-rejected');
          }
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
        if(row && row.ready && row.owner.equals(args[0]) && validOwner(row)){
          if(row.kind==='town' && env.SAOMDMultiplayerIdentityProbe){
            row.identity=null;
            try{row.identity=env.SAOMDMultiplayerIdentityProbe.mapping();
              report('town-authenticated-connection-identity-ready');}
            catch(_){report('town-authenticated-identity-not-ready');}
          }
          frames.set(this.threadId,row);
        }
        else frames.delete(this.threadId);
      },
      onLeave(){if(this.previous)frames.set(this.threadId,this.previous);else frames.delete(this.threadId);}
    });
    hook('predicate',{
      onEnter(){this.row=frames.get(this.threadId);this.allow=!!this.row && this.returnAddress.equals(m.base.add(0xc8a334)) &&
        !(this.row.kind==='town' && env.SAOMDMultiplayerIdentityProbe && !this.row.identity);},
      onLeave(value){if(this.allow){value.replace(env.ptr(0));report(this.row.kind+'-connect-gate-opened');}}
    });
    hook('connect',{
      onEnter(args){
        const row=clients.get(args[0].toString());
        report('private-connect-enter',{tracked:!!row,ready:!!row?.ready,
          caller:this.returnAddress.sub(m.base).toString()});
        if(!row || !row.ready)return;
        if(!row.auth){row.auth=alloc(512);authctor(row.auth);}
        // Never forward the game's historical authentication data or tokens.
        args[1]=row.auth;args[2]=row.kind==='town' && row.identity?string(row.identity.native_user_id):nickname;
        args[3]=server;args[4]=env.ptr(0);
        row.regionSelected=false;this.private=true;
        report('private-connect-route-applied',{network:row.kind,nameServer:true,anonymous:true});
      },
      onLeave(value){if(this.private)report(value.toInt32()?'private-connect-request-accepted':'private-connect-request-rejected');}
    });
    hook('service',{
      onEnter(args){this.row=clients.get(args[0].toString());},
      onLeave(){
        if(!this.row || !this.row.ready)return;
        if(this.row.kind==='party' && env.SAOMDQuestCoopDirectory)
          env.SAOMDQuestCoopDirectory.partyTick(this.row.owner);
        // getState is exactly LDR w0,[x0,#0x1b0]; RET in the pinned image.
        // Region selection executes through C on the renderer thread, outside
        // this Frida callback. Avoid translated native reentry on reconnect.
        const current=tick?this.row.client.add(0x1b0).readU32():state(this.row.client);
        if(this.row.lastState!==current){this.row.lastState=current;report(this.row.kind+'-sdk-state',{value:current});}
        if(!tick && !this.row.regionSelected && current===3){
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
if(typeof module!=='undefined')module.exports={installP44869PrivatePhoton,inlinePrivateRoomNumber,summarizeTownRoster,validateTownPeerSnapshot};
else globalThis.installP44869PrivatePhoton=installP44869PrivatePhoton;
