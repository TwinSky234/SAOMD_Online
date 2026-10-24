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
      {at:game.base.add(0x1053b74),original:0xaa1403e0,slot:128},
      {at:game.base.add(0x1054004),original:0x94000370,slot:192},
      {at:game.base.add(0x10546fc),original:0x941a7c12,slot:256},
      {at:game.base.add(0x16fdca0),original:0x97ffcf37,slot:320},
      {at:game.base.add(0xe386ec),original:0xa9400aa1,slot:384},
      {at:game.base.add(0x12c7f7c),original:0xa907ffff,slot:512},
      {at:game.base.add(0xe39600),original:0x94015aae,slot:768},
      {at:game.base.add(0xe8f3cc),original:0x9400033b,slot:768}];
    const vectorTail=game.base.add(0x12c7f80);
    if(vectorTail.readU32()!==0xf9003bff)throw Error('tutorial vector tail mismatch');
    for(const site of sites)if(site.at.readU32()!==site.original)throw Error('startup callsite mismatch');
    const configure=new NativeFunction(bridge.getExportByName('sl_configure_asset_paths'),'int',['pointer','pointer']);
    if(configure(game.base.add(0x152d564),game.base.add(0x17dfc90))!==1)
      throw Error('asset path configuration rejected');
    const configureSnapshot=new NativeFunction(bridge.getExportByName('sl_configure_tutorial_snapshot'),'int',['pointer']);
    if(configureSnapshot(game.base.add(0xe900b8))!==1)throw Error('tutorial snapshot configuration rejected');
    const configureName=new NativeFunction(bridge.getExportByName('sl_configure_name_factory'),'int',['pointer']);
    if(configureName(game.base.add(0xe8e194))!==1)throw Error('name factory configuration rejected');
    const diagnostics=new NativeFunction(bridge.getExportByName('sl_configure_asset_diagnostics'),'int',['pointer','pointer','pointer']);
    if(diagnostics(game.base.add(0x1054dc4),game.base.add(0x16f3744),game.base.add(0x16f197c))!==1)
      throw Error('asset diagnostics configuration rejected');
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
    for(const [slot,symbol] of [[192,'sl_lookup_master'],[256,'sl_manifest_loaded'],[320,'sl_load_manifest']]){
      Memory.patchCode(thunk.add(slot),32,code=>{
        const writer=new Arm64Writer(code,{pc:thunk.add(slot)});
        writer.putLdrRegAddress('x16',bridge.getExportByName(symbol));writer.putBrReg('x16');writer.flush();
      });
    }
    Memory.patchCode(thunk.add(384),64,code=>{
      const writer=new Arm64Writer(code,{pc:thunk.add(384)});
      writer.putInstruction(0xa9bf7be0); // STP x0,x30,[sp,#-16]!
      writer.putInstruction(0xaa1503e0); // MOV x0,x21
      writer.putLdrRegAddress('x16',bridge.getExportByName('sl_secondary_party_vector'));writer.putBlrReg('x16');
      writer.putInstruction(0xa9400801); // LDP x1,x2,[x0]
      writer.putInstruction(0xa8c17be0); // LDP x0,x30,[sp],#16
      writer.putInstruction(0xd65f03c0);writer.flush();
    });
    Memory.patchCode(thunk.add(512),192,code=>{
      const writer=new Arm64Writer(code,{pc:thunk.add(512)});
      // Original instructions clobber no registers. Save x0..x18/LR and NZCV;
      // the verified integer-only helper uses no SIMD instructions.
      for(let r=0;r<18;r+=2)writer.putInstruction((0xa9bf0000|((r+1)<<10)|(31<<5)|r)>>>0);
      writer.putInstruction(0xa9bf7bf2); // STP x18,x30,[sp,#-16]!
      writer.putInstruction(0xd53b4210); // MRS x16,NZCV
      writer.putInstruction(0xa9bf7ff0); // STP x16,xzr,[sp,#-16]!
      writer.putInstruction(0x910483e0); // ADD x0,sp,#0x120 (original sp+0x70)
      writer.putInstruction(0x2a1403e1); // MOV w1,w20 (tutorial type iteration)
      writer.putLdrRegAddress('x16',bridge.getExportByName('sl_init_tutorial_vector'));
      writer.putBlrReg('x16');
      writer.putInstruction(0xa8c17ff0); // LDP x16,xzr,[sp],#16
      writer.putInstruction(0xd51b4210); // MSR NZCV,x16
      writer.putInstruction(0xa8c17bf2); // LDP x18,x30,[sp],#16
      for(let r=16;r>=0;r-=2)writer.putInstruction((0xa8c10000|((r+1)<<10)|(31<<5)|r)>>>0);
      writer.putInstruction(0xd65f03c0);writer.flush();
    });
    Memory.patchCode(thunk.add(768),32,code=>{
      const writer=new Arm64Writer(code,{pc:thunk.add(768)});
      writer.putLdrRegAddress('x16',bridge.getExportByName('sl_restore_tutorial_snapshot'));
      writer.putBrReg('x16');writer.flush();
    });
    if(!Memory.protect(thunk,Process.pageSize,'r-x'))throw Error('thunk protection failed');
    const tailSite={at:vectorTail,original:0xf9003bff};patched.push(tailSite);
    Memory.patchCode(vectorTail,4,code=>code.writeU32(0xd503201f));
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
