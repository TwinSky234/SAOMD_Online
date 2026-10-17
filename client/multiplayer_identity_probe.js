/* Authenticated Java mapping with a separate guarded native wire-ID slot.
 * No source GameApi ID/owner/save writes and no bearer access. */
'use strict';
function validateMultiplayerMapping(value){
  if(!value || value.ready!==true || value.version!==1 || value.build!==555 ||
     value.scope!=='registered-multiplayer-identity' || value.complete!==true ||
     typeof value.native_user_id!=='string' || !/^[1-9][0-9]{8,9}$/.test(value.native_user_id) ||
     Number(value.native_user_id)<100000000 || Number(value.native_user_id)>2147483647 ||
     typeof value.player_id!=='string' || !/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(value.player_id) ||
     typeof value.player_code!=='string' || !/^SAO-[A-F0-9]{20}$/.test(value.player_code))
    throw Error('Authenticated multiplayer mapping incomplete');
  return value;
}
function publishStaticTownMapping(profile,identity,local,game,env){
  validateMultiplayerMapping(identity);
  if(profile.version!==1 || profile.patchedSha256!=='482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58' ||
     profile.townVtableRva!==0x2278c58 || !Number.isInteger(profile.recordRva) ||
     profile.recordRva<0 || profile.recordRva+24>game.size || !/^[1-9][0-9]{0,19}$/.test(local))
    throw Error('Static identity profile invalid');
  const slot=game.base.add(profile.recordRva),range=env.Process.findRangeByAddress(slot);
  if(!range || !range.protection.includes('w') || slot.compare(range.base)<0 ||
     slot.add(24).compare(range.base.add(range.size))>0)throw Error('Static identity record is not writable');
  slot.add(16).writeU64(env.uint64(0));
  try{
    slot.writePointer(game.base.add(profile.townVtableRva));slot.add(8).writeU64(env.uint64(local));
    slot.add(16).writeU64(env.uint64(identity.native_user_id));
    if(!slot.readPointer().equals(game.base.add(profile.townVtableRva)) ||
       slot.add(8).readU64().toString()!==local ||
       slot.add(16).readU64().toString()!==identity.native_user_id)throw Error('Static identity record readback failed');
  }catch(error){slot.add(16).writeU64(env.uint64(0));throw error;}
}
function installMultiplayerIdentityProbe(game,env=globalThis,report=()=>{},nativeProfile=null){
  const nf=(p,r,a)=>new env.NativeFunction(p,r,a);
  function jni(){
    const out=env.Memory.alloc(8),count=env.Memory.alloc(4);out.writePointer(env.ptr(0));count.writeU32(0);
    const get=nf(env.Module.getGlobalExportByName('JNI_GetCreatedJavaVMs'),'int',['pointer','int','pointer']);
    if(get(out,1,count)!==0 || count.readU32()!==1)throw Error('Java VM unavailable');
    const vm=out.readPointer(),result=env.Memory.alloc(8);result.writePointer(env.ptr(0));
    const getEnv=nf(vm.readPointer().add(6*8).readPointer(),'int',['pointer','pointer','int']);
    if(getEnv(vm,result,0x10006)!==0 || result.readPointer().isNull())throw Error('Current thread not attached');
    const current=result.readPointer(),table=current.readPointer();
    const fn=(i,r,a)=>nf(table.add(i*8).readPointer(),r,a);
    const clear=()=>{const x=fn(15,'pointer',['pointer'])(current);if(x.isNull())return false;
      fn(17,'void',['pointer'])(current);fn(23,'void',['pointer','pointer'])(current,x);return true;};
    const drop=x=>{if(x && !x.isNull())fn(23,'void',['pointer','pointer'])(current,x);};
    return {current,fn,clear,drop};
  }
  function invoke(name,signature,object=false){
    const j=jni();let cls,value;
    try{
      cls=j.fn(6,'pointer',['pointer','pointer'])(j.current,
        env.Memory.allocUtf8String('org/cocos2dx/lib/SaomdMultiplayerIdentity'));
      if(j.clear() || cls.isNull())throw Error('Identity class missing');
      const id=j.fn(113,'pointer',['pointer','pointer','pointer','pointer'])(j.current,cls,
        env.Memory.allocUtf8String(name),env.Memory.allocUtf8String(signature));
      if(j.clear() || id.isNull())throw Error('Identity method missing');
      value=j.fn(object?116:119,object?'pointer':'uchar',
        ['pointer','pointer','pointer','pointer'])(j.current,cls,id,env.ptr(0));
      // JNI CallStaticBooleanMethodA is slot 119; slot 117 is varargs.
      if(j.clear())throw Error('Identity method failed');
      if(!object)return value!==0;
      if(value.isNull())return null;
      const length=j.fn(168,'int',['pointer','pointer'])(j.current,value);
      if(j.clear() || length<1 || length>4096)throw Error('Identity cache exceeds bound');
      const chars=j.fn(169,'pointer',['pointer','pointer','pointer'])(j.current,value,env.ptr(0));
      if(j.clear() || chars.isNull())throw Error('Identity cache unreadable');
      try{return chars.readUtf8String(length);}
      finally{j.fn(170,'void',['pointer','pointer','pointer'])(j.current,value,chars);}
    }finally{if(object && value && typeof value.isNull==='function')j.drop(value);j.drop(cls);}
  }
  function readable(p,size){const r=env.Process.findRangeByAddress(p);
    return r && r.protection.includes('r') && p.compare(r.base)>=0 && p.add(size).compare(r.base.add(r.size))<=0;}
  let verifiedMapping=null,publicationReady=!nativeProfile,publishedLocal=null,nativeHandoff=null;
  function bindNativeBridge(mod){
    if(!nativeProfile || nativeHandoff)throw Error('Native handoff profile missing or already bound');
    const slot=game.base.add(nativeProfile.recordRva),range=env.Process.findRangeByAddress(slot);
    if(nativeProfile.patchedSha256!=='482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58' ||
       nativeProfile.recordRva!==40330480 || !range || !range.protection.includes('w') ||
       slot.compare(range.base)<0 || slot.add(24).compare(range.base.add(range.size))>0)
      throw Error('Native callback record rejected');
    const configure=nf(mod.getExportByName('st_configure_identity'),'int',['pointer','pointer','pointer']);
    const status=nf(mod.getExportByName('st_identity_status'),'int',[]);
    const numeric=nf(mod.getExportByName('st_identity_numeric'),'uint64',[]);
    if(configure(slot,game.base.add(0x24abf60),game.base.add(0x2278c58))!==1)
      throw Error('Native identity configuration rejected');
    nativeHandoff={status,numeric,slot};report('identity-callback-handoff-configured');
  }
  function mapping(){
    if(nativeHandoff){
      if(nativeHandoff.status()!==5)throw Error('Native scene identity not ready');
      const wire=nativeHandoff.numeric().toString(),slot=nativeHandoff.slot;
      if(!/^[1-9][0-9]{8,9}$/.test(wire) || Number(wire)<100000000 || Number(wire)>2147483647 ||
         !slot.readPointer().equals(game.base.add(0x2278c58)) || slot.add(16).readU64().toString()!==wire)
        throw Error('Native callback identity readback rejected');
      const api=game.base.add(0x24abf60).readPointer();
      if(api.isNull() || !readable(api,0xf8))throw Error('Native account unavailable');
      const local=api.add(0x80).readU64().toString();
      if(slot.add(8).readU64().toString()!==local)throw Error('Native account drift');
      return {native_user_id:wire,local_native_user_id:local};
    }
    if(!verifiedMapping || !publicationReady)throw Error('Mapping has not been read back');
    const api=game.base.add(0x24abf60).readPointer();
    if(api.isNull() || !readable(api,0xf8))throw Error('Native account unavailable');
    const local=api.add(0x80).readU64().toString();
    if(!/^[1-9][0-9]{0,19}$/.test(local))throw Error('Native identity unavailable');
    if(nativeProfile && local!==publishedLocal)throw Error('Native identity changed after publication');
    return {...verifiedMapping,local_native_user_id:local};
  }
  let tries=0,frames=0,completed=false;
  function poll(){
    if(nativeHandoff)return; // Java's validated response now owns publication.
    if(completed || ++frames%30!==0 || tries>=120)return;
    tries++;
    try{
      invoke('startAsyncFromNative','()Z');
      verifiedMapping=validateMultiplayerMapping(JSON.parse(invoke('cachedFromNative','()Ljava/lang/String;',true)));
      const api=game.base.add(0x24abf60).readPointer();
      if(api.isNull() || !readable(api,0xf8))throw Error('Native account unavailable');
      const uid=api.add(0x80).readU64().toString();
      const begin=api.add(0xe0).readPointer(),end=api.add(0xe8).readPointer();
      const n=end.sub(begin).toInt32();
      if(n<0 || n>4096*8 || n%8 || (n && !readable(begin,n)))throw Error('Native roster out of bounds');
      let matching=0,other=0;
      for(let at=0;at<n;at+=8){const row=begin.add(at).readPointer();
        if(row.isNull() || !readable(row,0x70))throw Error('Native owner unreadable');
        if(row.add(0x68).readU64().toString()===uid)matching++;else other++;
      }
      if(nativeProfile){
        if(!n || other!==0)throw Error('Native ownership is not ready for publication');
        publishStaticTownMapping(nativeProfile,verifiedMapping,uid,game,env);
        publishedLocal=uid;publicationReady=true;
        report('native-town-wire-identity-slot-ready',{matchingOwners:matching,sourceAccountModified:false});
      }
      report('authenticated-native-identity-audit',{mappingReady:true,
        nativeMatchesMapping:uid===verifiedMapping.native_user_id,
        nativeOfflinePlaceholder:uid==='1',ownedRows:n/8,matchingOwners:matching,
        otherOwners:other,nativeWrites:false});
      completed=true;
    }catch(_){if(tries===120)report('authenticated-native-identity-audit-unavailable');}
  }
  // The existing validated JNI/Town hooks own dispatch. Attaching here before
  // their prefix checks would invalidate their instruction fingerprints.
  return {start(){return invoke('startAsyncFromNative','()Z');},poll,mapping,bindNativeBridge};
}
if(typeof module!=='undefined')module.exports={validateMultiplayerMapping,publishStaticTownMapping,installMultiplayerIdentityProbe};
