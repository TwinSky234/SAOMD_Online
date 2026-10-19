/* Experimental compiled frame wrapper; caller must validate the game image first. */
'use strict';
function installNativePartyFrame(game,env=globalThis,passthrough=false,report=()=>{}){
  // Android must load this ARM64 library through its own loader. Calling
  // Module.load here faulted in BlueStacks/Houdini before configuration in V8.
  // Fail closed until a separately validated Android loading path is supplied.
  const mod=env.Process.getModuleByName('libsaomd_party_tick.so');
  if(env.SAOMDMultiplayerIdentityProbe && typeof env.SAOMDMultiplayerIdentityProbe.bindNativeBridge==='function')
    env.SAOMDMultiplayerIdentityProbe.bindNativeBridge(mod);
  const fn=(name,ret,args)=>new env.NativeFunction(mod.getExportByName(name),ret,args);
  const configure=fn('st_configure','int',['pointer','pointer','pointer','pointer','pointer']);
  const configurePass=fn('st_configure_passthrough','int',['pointer']);
  const configureQuest=fn('st_configure_quest_context','int',['pointer','pointer','pointer','pointer']);
  const bind=fn('st_bind_renderer','int',['pointer']);
  const configureInit=fn('st_configure_renderer_init','int',['pointer']);
  const configureLifecycle=fn('st_configure_renderer_lifecycle','int',['pointer','pointer','pointer']);
  const configureInput=fn('st_configure_renderer_input','int',Array(8).fill('pointer'));
  const request=fn('st_request','int',['pointer']);
  const requestRole=fn('st_request_role','int',['pointer','int']);
  const retire=fn('st_retire','void',['pointer']);
  const observe=fn('st_note_original_update','void',['pointer']);
  const configureRegion=fn('st_configure_photon_region','int',['pointer','pointer','pointer']);
  const track=fn('st_track_photon','int',['pointer','pointer']);
  const configureFailure=fn('st_configure_stack_failure','pointer',['pointer','pointer']);
  const original=game.base.add(0x15323f0),init=game.base.add(0x152eb40);
  for(const [target,expected] of [[original,'fd7bbfa9fd030091a7020b94'],[init,'f85fbca9f65701a9f44f02a9']]){
    const prefix=Array.from(new Uint8Array(target.readByteArray(12)),x=>x.toString(16).padStart(2,'0')).join('');
    if(prefix!==expected)
      throw Error('JNI entrypoint prefix mismatch');
  }
  const result=passthrough?configurePass(original):
    configure(original,game.base.add(0xc9d434),game.base.add(0xc8a284),game.base.add(0xc8a300),game.base.add(0x2278718));
  if(result!==1)throw Error('native frame configuration rejected');
  if(!passthrough){
    const entries=[[0xd5c188,'f44fbea9fd7b01a9fd430091'],[0xb2c9d0,'f44fbea9fd7b01a9fd430091'],
      [0xba2194,'f657bda9f44f01a9fd7b02a9'],[0xb237b8,'f44fbea9fd7b01a9fd430091']];
    for(const [rva,expected] of entries){
      const actual=Array.from(new Uint8Array(game.base.add(rva).readByteArray(12)),x=>x.toString(16).padStart(2,'0')).join('');
      if(actual!==expected)throw Error('quest context reader prefix mismatch');
    }
    if(configureQuest(...entries.map(([rva])=>game.base.add(rva)))!==1)
      throw Error('quest context configuration rejected');
  }
  if(configureInit(init)!==1)throw Error('native init forwarding configuration rejected');
  const lifecycle=[0x1532404,0x15324ec,0x152edb4].map(rva=>game.base.add(rva));
  for(const address of lifecycle){
    const prefix=Array.from(new Uint8Array(address.readByteArray(12)),x=>x.toString(16).padStart(2,'0')).join('');
    if(prefix!=='f44fbea9fd7b01a9fd430091')throw Error('renderer lifecycle prefix mismatch');
  }
  if(configureLifecycle(...lifecycle)!==1)throw Error('renderer lifecycle configuration rejected');
  const inputEntries=[[0x1532f48,'f44fbea9fd7b01a9fd430091'],[0x1532fb8,'f44fbea9fd7b01a9fd430091'],
    [0x1533028,'fc6fbaa9fa6701a9f85f02a9'],[0x15331e8,'fc6fbaa9fa6701a9f85f02a9'],
    [0x15333f4,'f657bda9f44f01a9fd7b02a9'],[0x15325d4,'f657bda9f44f01a9fd7b02a9'],
    [0x1532688,'f85fbca9f65701a9f44f02a9'],[0x1532674,'fd7bbfa9fd03009123560b94']];
  // Prefixes come from the pinned original ELF, signatures from classes.dex.
  for(const [rva,expected] of inputEntries){
    const actual=Array.from(new Uint8Array(game.base.add(rva).readByteArray(12)),x=>x.toString(16).padStart(2,'0')).join('');
    if(actual!==expected)throw Error('renderer input prefix mismatch');
  }
  if(configureInput(...inputEntries.map(([rva])=>game.base.add(rva)))!==1)
    throw Error('renderer input configuration rejected');
  // Cold initialization callback supplies a valid, current JNI environment.
  // Render instructions are never patched. No JNIEnv is cached across threads.
  let attempted=false;
  const handle=env.Interceptor.attach(init,{onEnter(args){
    if(attempted)return;attempted=true;
    try{report(bind(args[0])===1?'jni-render-bound':'jni-render-bind-rejected');}
    catch(error){report('jni-render-bind-failed');}
    try{if(env.SAOMDMultiplayerIdentityProbe)env.SAOMDMultiplayerIdentityProbe.start();}
    catch(_){report('identity-start-unavailable');}
  },onLeave(){
    // RegisterNatives remains installed on the Java class. The cold-entry hook
    // is no longer needed after that attempt and must not intercept a recreated
    // GL thread's initialization. Detach only after the original init returns.
    if(attempted)handle.detach();
  }});
  return {request,requestRole,retire,observe,configureRegion,track,module:mod,original,
    traceStackFailure(slot,base){
      const range=env.Process.findRangeByAddress(slot);
      if(!range || !range.protection.includes('r'))throw Error('Stack failure import is unreadable');
      const prior=slot.readPointer();
      if(prior.isNull())throw Error('Stack failure import is unresolved');
      const replacement=configureFailure(prior,base);
      if(replacement.isNull())throw Error('Stack failure trace configuration rejected');
      const changed=!range.protection.includes('w');
      if(changed && !env.Memory.protect(slot,8,range.protection[0]+'w'+range.protection[2]))
        throw Error('Stack failure import protection rejected');
      try{slot.writePointer(replacement);}
      finally{
        if(changed && !env.Memory.protect(slot,8,range.protection))
          throw Error('Stack failure import protection restore failed');
      }
      report('stack-failure-native-observer-installed');
    },
    dispose(){handle.detach();}};
}
if(typeof module!=='undefined')module.exports={installNativePartyFrame};
