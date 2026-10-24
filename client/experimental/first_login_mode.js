/* Pinned build555 ARM64, tutorial/manifest checks and post-reset name factory.
 * Existing profiles keep the original mode and do not receive a resource path.
 * No JavaScript callbacks are installed in the game update/render loop.
 */
;(function(){
  const tag=Memory.allocUtf8String('SAOMD_FIRST_LOGIN');
  const log=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
  const patched=[];
  try {
    if(Process.arch!=='arm64' || Process.pointerSize!==8)throw Error('ARM64 required');
    const game=Process.getModuleByName('libcocos2dcpp.so');
    const bridge=Process.getModuleByName('libsaomd_party_tick.so');
    const mode=bridge.getExportByName('sl_tutorial_mode');
    const sites=[{at:game.base.add(0xfc553c),original:0x97ef7a88,slot:0},
      {at:game.base.add(0x10532c4),original:0x97ed4326,slot:0},
      {at:game.base.add(0xe8e280),original:0x97ffffc5,slot:64},
      {at:game.base.add(0x1053b74),original:0xaa1403e0,slot:128}];
    for(const site of sites)if(site.at.readU32()!==site.original)throw Error('startup callsite mismatch');
    const configure=new NativeFunction(bridge.getExportByName('sl_configure_asset_paths'),'int',['pointer','pointer']);
    if(configure(game.base.add(0x152d564),game.base.add(0x17dfc90))!==1)
      throw Error('asset path configuration rejected');
    const configureName=new NativeFunction(bridge.getExportByName('sl_configure_name_factory'),'int',['pointer']);
    if(configureName(game.base.add(0xe8e194))!==1)throw Error('name factory configuration rejected');
    const at=sites[0].at;
    const thunk=Memory.alloc(Process.pageSize,{near:at,maxDistance:0x07fff000});
    Memory.patchCode(thunk,32,code=>{
      const writer=new Arm64Writer(code,{pc:thunk});
      writer.putLdrRegAddress('x16',mode);writer.putBrReg('x16');writer.flush();
    });
    const name=bridge.getExportByName('sl_create_name');
    Memory.patchCode(thunk.add(64),32,code=>{
      const writer=new Arm64Writer(code,{pc:thunk.add(64)});
      writer.putLdrRegAddress('x16',name);writer.putBrReg('x16');writer.flush();
    });
    // Original MOV x0,x20 is replaced by a checked BL. Preserve the enclosing
    // function's LR, select the public URL natively, and update both registers
    // used by the following strlen/copy. No GOT or global URL is overwritten.
    const assetBase=bridge.getExportByName('sl_asset_base');
    Memory.patchCode(thunk.add(128),64,code=>{
      const writer=new Arm64Writer(code,{pc:thunk.add(128)});
      writer.putInstruction(0xa9bf7bfd); // STP x29,x30,[sp,#-16]!
      writer.putInstruction(0xaa1403e0); // MOV x0,x20
      writer.putLdrRegAddress('x16',assetBase);writer.putBlrReg('x16');
      writer.putInstruction(0xaa0003f4); // MOV x20,x0
      writer.putInstruction(0xa8c17bfd); // LDP x29,x30,[sp],#16
      writer.putInstruction(0xd65f03c0); // RET
      writer.flush();
    });
    if(!Memory.protect(thunk,Process.pageSize,'r-x'))throw Error('thunk protection failed');
    for(const site of sites){
      const target=thunk.add(site.slot),delta=target.sub(site.at).toInt32();
      if(delta%4!==0 || Math.abs(delta)>=0x08000000 || !site.at.add(delta).equals(target))
        throw Error('thunk outside branch range');
      site.instruction=(0x94000000|((delta>>2)&0x03ffffff))>>>0;
    }
    for(const site of sites){
      patched.push(site);
      Memory.patchCode(site.at,4,code=>code.writeU32(site.instruction));
      if(site.at.readU32()!==site.instruction)throw Error('startup redirect readback failed');
    }
    globalThis.SAOMDOriginalFirstLoginNative={thunk,callsites:sites.map(x=>x.at)};
    log(4,tag,Memory.allocUtf8String('tutorial/manifest and public asset URL redirects installed; default inactive'));
    // Read-only diagnostic of the content selector used by AssetsManager.
    // This timer never publishes identity, mutates a model or advances a scene.
    if(typeof setTimeout==='function')setTimeout(()=>{
      try{
        const value=game.base.add(0x24ac5e8),first=value.readU8();
        const size=first&1?value.add(8).readU64().toNumber():first>>1;
        if(size>32)throw Error('content selector outside diagnostic bound');
        const data=first&1?value.add(16).readPointer():value.add(1);
        const text=size?data.readUtf8String(size):'';
        log(4,tag,Memory.allocUtf8String('startup content selector: '+
          (/^[0-9./_-]*$/.test(text)?JSON.stringify(text):'non-version value omitted')));
      }catch(error){log(5,tag,Memory.allocUtf8String('content selector observation unavailable'));}
    },8000);
  }catch(error){
    for(const site of patched.reverse())Memory.patchCode(site.at,4,code=>code.writeU32(site.original));
    log(6,tag,Memory.allocUtf8String('native mode redirect unavailable: '+String(error)));
  }
})();
