#!/usr/bin/env python3
"""P4.24 read-only runtime probe for the original build555 Updating stage."""
from __future__ import annotations
import argparse, json, time
from pathlib import Path

RUNTIME_MODULE_SIZE=40330480
TERMS={"download","Updating","Initializing","asset_hash","manifest_master","tips_download"}

def collect_sites(report):
    sites={}
    for row in report.get("terms",[]):
        term=row.get("term")
        if term not in TERMS:
            continue
        for ref in row.get("adrp_add_refs",[]):
            rva=ref.get("rva")
            if not isinstance(rva,int):
                continue
            expected=None
            for w in ref.get("window",[]):
                try:
                    wrva=int(str(w.get("rva")),16)
                except Exception:
                    continue
                if wrva==rva:
                    expected=str(w.get("word","")).lower()
                    break
            if expected and len(expected)==8:
                rec=sites.setdefault(rva,{"rva":rva,"expected":expected,"terms":set()})
                rec["terms"].add(term)
    out=[]
    for rva in sorted(sites):
        rec=sites[rva]
        out.append({"rva":rva,"expected":rec["expected"],"terms":sorted(rec["terms"])})
    return out

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--remote",default="127.0.0.1:27042")
    ap.add_argument("--token-file",type=Path,required=True)
    ap.add_argument("--static-report",type=Path,required=True)
    ap.add_argument("--output",type=Path,required=True)
    ap.add_argument("--seconds",type=int,default=18)
    args=ap.parse_args()
    token=args.token_file.read_text(encoding="utf-8").strip()
    report=json.loads(args.static_report.read_text(encoding="utf-8"))
    sites=collect_sites(report)
    if not sites:
        raise SystemExit("No pinned candidate runtime sites found in P4.23 report")
    print(f"P4.24: {len(sites)} pinned candidate sites",flush=True)

    try:
        import frida
    except ImportError:
        ap.error("Install frida in the same Python environment first")

    source = """
'use strict';
const EXPECTED_SIZE=__SIZE__;
const sites=__SITES__;
let observer=null,started=false,hits=0;
const hooks=[];
function emit(event,extra={}){send(Object.assign({event,build:555,readOnly:true},extra));}
function arm(mod){
  if(started||mod.name!=='libcocos2dcpp.so')return;
  started=true;
  const base=mod.base;
  if(mod.size!==EXPECTED_SIZE){emit('p424-module-rejected',{size:mod.size,expected:EXPECTED_SIZE});return;}
  let armed=0,rejected=0;
  for(const s of sites){
    try{
      const at=base.add(s.rva);
      const word=at.readU32().toString(16).padStart(8,'0');
      if(word!==s.expected){rejected++;continue;}
      hooks.push(Interceptor.attach(at,{
        onEnter(){
          hits++;
          let ret='unknown';
          try{ret=this.returnAddress.sub(base).toString();}catch(_){}
          emit('p424-candidate-hit',{rva:'0x'+s.rva.toString(16),terms:s.terms,
            threadId:this.threadId,returnRva:ret,hit:hits});
        }
      }));
      armed++;
    }catch(_){rejected++;}
  }
  emit('p424-probe-ready',{armed,rejected,total:sites.length,moduleSize:mod.size});
}
try{observer=Process.attachModuleObserver({onAdded:arm});}
catch(e){emit('p424-probe-error',{reason:String(e)});}
rpc.exports={
 status(){return {started,hits,armed:hooks.length};},
 dispose(){
   for(const h of hooks)try{h.detach();}catch(_){}
   hooks.length=0;
   if(observer)try{observer.detach();}catch(_){}
   observer=null;
 }
};
""".replace("__SIZE__",str(RUNTIME_MODULE_SIZE)).replace("__SITES__",json.dumps(sites,separators=(",",":")))

    device=frida.get_device_manager().add_remote_device(args.remote,token=token)
    pid=device.get_process("Gadget").pid
    session=device.attach(pid)
    script=session.create_script(source)
    start=time.monotonic()
    with args.output.open("x",encoding="utf-8") as out:
        def on_message(message,data):
            if message.get("type")=="send":
                payload=message.get("payload",{})
            else:
                payload={"event":"p424-script-error","description":message.get("description")}
            payload["hostElapsedMs"]=int((time.monotonic()-start)*1000)
            out.write(json.dumps(payload,separators=(",",":"))+"\n")
            out.flush()
            if payload.get("event") in ("p424-probe-ready","p424-candidate-hit","p424-module-rejected","p424-probe-error"):
                print(payload,flush=True)
        script.on("message",on_message)
        script.load()
        device.resume(pid)
        deadline=time.monotonic()+args.seconds
        while time.monotonic()<deadline:
            time.sleep(0.1)
        try:
            print("Final status:",script.exports_sync.status(),flush=True)
        except Exception as e:
            print("Status unavailable:",type(e).__name__,flush=True)
        try:
            script.exports_sync.dispose()
        except Exception:
            pass
    try:
        session.detach()
    except Exception:
        pass
    print("PASS: P4.24 read-only Updating runtime capture complete",flush=True)
    print("Saved:",args.output,flush=True)

if __name__=="__main__":
    main()
