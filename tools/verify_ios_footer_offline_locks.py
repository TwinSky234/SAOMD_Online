"""Execute original offline FooterMenuUI forced-lock loop; model UI nodes only."""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None);footer,root,table=m.heap+0xa000,m.heap+0xa800,m.heap+0xe000
 m.put(footer+0x6b0,'<Q',root)
 visible,touch=m.stack+0x300,m.stack+0x400;m.put(table+0x160,'<Q',visible);m.put(table+0x560,'<Q',touch)
 names=['icon_lock_ability_board','icon_lock_home_blacksmith','icon_lock_coop_party','icon_lock_equipment_lottery','button_home_blacksmith','button_coop_party']
 nodes={name:m.heap+0xb000+i*0x100 for i,name in enumerate(names)}
 for node in nodes.values():m.put(node,'<Q',table)
 visibility={};enabled={};before=bytes(m.u.mem_read(m.api,0x700))
 def hook(u,address,size,_):
  r=address-m.base
  if r==0x3fbe0c:u.reg_write(UC_ARM64_REG_X0,m.api)
  elif r==0x15a0ec:
   name=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode();u.reg_write(UC_ARM64_REG_X0,nodes.get(name,0))
  elif r==0xdaf01c:
   source=u.reg_read(UC_ARM64_REG_X1);m.string(u.reg_read(UC_ARM64_REG_X0),bytes(u.mem_read(source,128)).split(b'\0')[0])
  elif r==0xdaf4cc:pass # original Node->Widget RTTI boundary, fake widgets have one address
  elif address in (visible,touch):
   name=next(name for name,node in nodes.items() if node==u.reg_read(UC_ARM64_REG_X0));target=visibility if address==visible else enabled;target[name]=bool(u.reg_read(UC_ARM64_REG_X1))
  elif r==0xf971c:u.reg_write(UC_ARM64_REG_PC,m.stop);return
  else:return
  m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook);m.u.reg_write(UC_ARM64_REG_X19,footer)
 m.call(0xf9578,m.api)
 assert len(visibility)==4 and all(visibility.values())
 assert enabled=={'button_home_blacksmith':False,'button_coop_party':False}
 assert bytes(m.u.mem_read(m.api,0x700))==before
 return dict(native_sha256=NATIVE_SHA,original_forced_loop='0xf9578..0xf971c',original_release_ids=[2,3,4,8,6],lock_icons=visibility,buttons_touch_enabled=enabled,game_api_release_predicate_consulted_by_loop=False,all_game_api_bytes_unchanged=True,ui_nodes_modeled=True,actual_save_or_network_io=False,physical_ui_test=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args();r=check(a.binary,a.snapshot);a.out.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
