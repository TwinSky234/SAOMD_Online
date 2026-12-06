/* Read-only build-555 reveal diagnostics. Never substitutes artwork or textures. */
'use strict';
globalThis.SAOMDScoutVisualTrace = (() => {
  function assetPath(value) {
    if(typeof value!=='string'||value.length>512||value.includes('..'))return null;
    return /^(?:images\/character\/|ss\/others\/character_lottery)[A-Za-z0-9_./-]+$/.test(value)?value:null;
  }
  function install(base) {
    let remaining=0,masters=new Set();
    const hooks=[];
    function string(p) {
      const tag=p.readU8();
      const length=tag&1?p.add(8).readU64().toNumber():tag>>>1;
      if(!Number.isSafeInteger(length)||length<0||length>512)throw Error('path length');
      return length?(tag&1?p.add(16).readPointer():p.add(1)).readUtf8String(length):'';
    }
    function report(event,detail) {if(remaining>0){remaining--;send({event,...detail});}}
    try {
      hooks.push(Interceptor.attach(base.add(0xfbaf20),{
        onEnter(args) {
          this.enabled=remaining>0&&masters.has(args[0].toUInt32())&&
            [0x116587c,0x11658c8].includes(this.returnAddress.sub(base).toInt32());
          if(this.enabled){this.master=args[0].toUInt32();this.output=this.context.x8;}
        },
        onLeave() {
          if(!this.enabled)return;
          try{const path=string(this.output);report('scout-special-reveal-path',{
            masterId:this.master,path:assetPath(path),empty:path.length===0});}
          catch(_){report('scout-visual-trace-read-failed',{stage:'special-reveal'});}
        }
      }));
      hooks.push(Interceptor.attach(base.add(0x1544ad0),{
        onEnter(args) {
          if(remaining<=0||![0x1165a38,0x1166088].includes(
            this.returnAddress.sub(base).toInt32()))return;
          try{report('scout-reveal-texture-request',{path:assetPath(string(args[2]))});}
          catch(_){report('scout-visual-trace-read-failed',{stage:'texture-request'});}
        }
      }));
    }catch(error){hooks.forEach(h=>h.detach());throw error;}
    return Object.freeze({
      begin(ids){masters=new Set(ids.filter(id=>Number.isSafeInteger(id)&&id>0));remaining=48;},
      dispose(){remaining=0;masters.clear();hooks.splice(0).forEach(h=>h.detach());}
    });
  }
  return Object.freeze({assetPath,install});
})();
