"""Execute the original chapter widget flag and tutorial target-selection loop.
Synthetic native objects only; no saves, completions, network or accounts.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X8,UC_ARM64_REG_X19,UC_ARM64_REG_X20,UC_ARM64_REG_X21,UC_ARM64_REG_PC
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None)
 guide,scroll,vector=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000
 widgets=[m.heap+0xd000+i*0x1000 for i in range(3)]
 m.put(guide+0x2e0,'<Q',scroll);m.put(scroll+0x6c0,'<QQQ',vector,vector+24,vector+24)
 for i,w in enumerate(widgets):m.put(vector+i*8,'<Q',w);m.put(w+0x1b0,'<I',1001+i)
 def stop(u,address,size,_):
  if address-m.base in (0x163028,0x510090):
   u.reg_write(UC_ARM64_REG_PC,m.stop);u.emu_stop()
 stop_hook=m.u.hook_add(UC_HOOK_CODE,stop)
 def select(flags):
  for w,flag in zip(widgets,flags):m.call(0x16301c,w,int(flag))
  m.u.reg_write(UC_ARM64_REG_X19,guide);m.call(0x510050)
  selected=m.read(guide+0x39c,'<I')[0]
  assert m.u.reg_read(UC_ARM64_REG_X20)==widgets[selected-1001]
  return selected
 cases=[]
 for flags,expected in [([1,1,1],1003),([1,0,0],1001),([1,1,0],1002)]:
  assert select(flags)==expected
  cases.append(dict(widget_playable=flags,selected=expected))
 # Execute the FULL original setup with modeled UI primitives. The target
 # choice, hidden-scroll early return and actual click filter are native code.
 m.u.hook_del(stop_hook)
 visible=False;targetOnly=False;dispatches=[];accepted=[];scrollTable=m.heap+0x11000;widgetTable=m.heap+0x12000
 visibleFn,touchFn,positionFn,parentFn,sizeFn=[m.stack+0x1000+i*0x10 for i in range(5)]
 m.put(scroll,'<Q',scrollTable);m.put(scrollTable+0x168,'<Q',visibleFn);m.put(scrollTable+0x568,'<Q',touchFn);m.put(scrollTable+0x3c0,'<Q',positionFn)
 for w in widgets:m.put(w,'<Q',widgetTable)
 m.put(widgetTable+0xa8,'<Q',parentFn);m.put(widgetTable+0x248,'<Q',sizeFn)
 def ui(u,address,size,_):
  off=address-m.base
  if targetOnly and off==0x510084:
   u.reg_write(UC_ARM64_REG_PC,m.stop);u.emu_stop();return
  if off==0xd2d8:dispatches.append(off)
  elif address==visibleFn:u.reg_write(UC_ARM64_REG_X0,int(visible))
  elif address in (touchFn,positionFn):pass
  elif address in (parentFn,sizeFn):u.reg_write(UC_ARM64_REG_X0,m.heap+0x13000)
  elif off==0x9f7780:m.put(u.reg_read(UC_ARM64_REG_X8),'<ff',100,200)
  elif off==0x4c10a0:accepted.append(m.read(guide+0x39c,'<I')[0])
  elif off not in (0x4c0cb4,0xd3f8,0x3840a0,0xd2d8):return
  m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,ui)
 for w,flag in zip(widgets,[1,0,0]):m.put(w+0x48d,'<B',flag)
 m.put(guide+0x39c,'<I',0);m.call(0x50ffe8,guide)
 assert m.read(guide+0x39c,'<I')[0]==0
 m.call(0x50ffb4,guide,1001);assert not accepted
 visible=True;m.call(0x50ffe8,guide);assert m.read(guide+0x39c,'<I')[0]==1001
 m.call(0x50ffb4,guide,1001);assert accepted==[1001]
 m.call(0x50ffb4,guide,1002);assert accepted==[1001]
 # Execute only the original target getter/store, then the real click.
 # The full-setup UI event is deliberately NOT replayed by the repair.
 m.put(guide+0x39c,'<I',0);before=bytes(m.u.mem_read(guide,0x3a8));events=len(dispatches);accepted.clear();targetOnly=True
 m.u.reg_write(UC_ARM64_REG_X19,guide);m.u.reg_write(UC_ARM64_REG_X21,widgets[0]);m.call(0x510074)
 after=bytes(m.u.mem_read(guide,0x3a8));assert all(a==b for i,(a,b) in enumerate(zip(before,after)) if i<0x39c or i>=0x3a0)
 assert m.read(guide+0x39c,'<I')[0]==1001 and len(dispatches)==events
 targetOnly=False;m.call(0x50ffb4,guide,1001);assert accepted==[1001]
 return dict(target_only_store_matches_original=True,no_setup_event_replayed=True,real_handler_accepts_repaired_target=True,hidden_setup_keeps_zero=True,real_tap_rejected_before_target=True,visible_setup_selects_1001=True,real_tap_accepted_after_native_retry=True,wrong_chapter_still_rejected=True,native_sha256=NATIVE_SHA,original_widget_setter='0x163008',original_guide_loop='0x510050',cases=cases,physical_device_test=False,accounts_or_formations_accessed=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args();text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
