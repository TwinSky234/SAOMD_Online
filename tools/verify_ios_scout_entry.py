"""Run original Scout event handler: offline rejection vs original scene transition."""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None);scene=m.heap+0xa000;event=m.heap+0xb000;payload=m.heap+0xc000;network=m.heap+0xd000;table=m.heap+0xe000;target=m.stack+0x300
 m.put(scene,'<Q',table);m.put(table+0x540,'<Q',target);m.put(event+0x20,'<Q',payload);m.put(payload+0x24,'<I',2);m.put(network+0x298,'<B',1)
 transition=[];mode={'offline':True,'owned_release':False,'locked':False};before=bytes(m.u.mem_read(m.api,0x700))
 def hook(u,address,size,_):
  off=address-m.base
  if off==0x38454c:u.reg_write(UC_ARM64_REG_X0,network)
  elif off==0x665198:u.reg_write(UC_ARM64_REG_X0,int(mode['offline']))
  elif off==0xfe368:u.reg_write(UC_ARM64_REG_X0,0) # secondary scene/UI gate
  elif off==0x4fd890:u.reg_write(UC_ARM64_REG_X0,int(mode['locked']))
  elif off==0x4fd7ac and mode['owned_release'] and u.reg_read(UC_ARM64_REG_X0)==8:u.reg_write(UC_ARM64_REG_X0,1)
  elif off==0x688978:u.reg_write(UC_ARM64_REG_X0,m.heap+0xf000)
  elif off==0x68b67c:pass # UI fade only; no account, event or scene transition modeled
  elif address==target:
   transition.append([u.reg_read(UC_ARM64_REG_X1),u.reg_read(UC_ARM64_REG_X2),u.reg_read(UC_ARM64_REG_X3)])
  else:return
  m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook)
 m.call(0x229b3c,scene,event);assert not transition
 mode['offline']=False;m.call(0x229b3c,scene,event);assert transition==[[10,102,0]]
 mode['offline']=True
 assert m.call(0x690dc0,20)==0
 mode['owned_release']=True;assert m.call(0x690dc0,20)==1
 mode['locked']=True;assert m.call(0x690dc0,20)==0
 mode['locked']=False;m.put(network+0x298,'<B',5);assert m.call(0x690dc0,20)==1
 assert m.call(0x690dc0,23)==0
 assert bytes(m.u.mem_read(m.api,0x700))==before
 return {'native_sha256':NATIVE_SHA,'original_handler':'0x229b3c','offline_rejection_return_site':'0x229b64','offline_scout_transition_count':0,'owned_original_transition':{'scene':10,'argument':102,'flag':0},'account_model_unchanged':True,'original_coop_scene_gate_offline_rejected':True,'owned_coop_gate_accepts_idle_and_busy_preserves_lock':True,'ui_fade_modeled':True,'network_attempted':False,'physical_ui_verified':False}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args();r=check(a.binary,a.snapshot);a.out.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
