"""Read-only original build609 quest callback and area-flag evidence."""
import argparse,bisect,hashlib,json,struct
from pathlib import Path
import lief,capstone
from verify_ios_quest_progress import QuestMachine,upgrade_legacy_fixture
def verify(binary,snapshot,ipa):
 raw=binary.read_bytes();assert hashlib.sha256(raw).hexdigest()=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
 p=lief.MachO.parse(str(binary)).at(0);d=capstone.Cs(capstone.CS_ARCH_ARM64,capstone.CS_MODE_ARM)
 def ins(at,n):return [(i.mnemonic,i.op_str)for i in d.disasm(bytes(p.get_content_from_virtual_address(p.imagebase+at,n)),at)]
 assert ('mov','x19, x1')in ins(0x3ff82c,60)
 assert ins(0x3ff88c,24)==[('ldr','x8, [x8, #0x58]'),('mov','x1, sp'),('add','x5, sp, #0x18'),('mov','x0, x21'),('mov','x4, x19'),('blr','x8')]
 assert ins(0x424be4,4)==[('ldrb','w22, [x1]')]
 assert ins(0x1e0d58,12)==[('adrp','x8, #0x112b000'),('add','x8, x8, #0x5a0'),('str','x8, [x0]')]
 assert ins(0x55350,4)==[('mov','w4, #1')]
 section=next(s for s in p.sections if s.name=='__text');code=bytes(section.content);calls=[]
 for at in range(0,len(code),4):
  w=struct.unpack_from('<I',code,at)[0]
  if w&0x7c000000!=0x14000000:continue
  delta=w&0x3ffffff;delta=delta-(1<<26)if delta&(1<<25)else delta
  pc=section.virtual_address+at-p.imagebase
  if pc+4*delta==0x4133f0:calls.append(pc)
 assert calls==[0x55360]
 flags={};baseline=None
 for name in [None,'new','clear','complete','unknown','playable','can_play_hard']:
  m=QuestMachine(binary,snapshot,ipa);root=m.map(m.lookup(m.snapshot['map'],'quest_progress'));upgrade_legacy_fixture(m,root)
  vector=m.lookup(root,'data');world=m.map(m.read(m.read(vector,'<Q')[0],'<Q')[0]);areas=m.lookup(world,'areas');area=m.map(m.read(m.read(areas,'<Q')[0],'<Q')[0])
  if name:
   field=m.lookup(area,name);m.put(field,'<Q',int(not m.read(field,'<Q')[0]))
  m.call(0x59a82c,m.heap+0xc000,root)
  node=m.read(m.maps['areas']+8,'<Q')[0];record=m.read(m.read(node+0x28,'<Q')[0],'<Q')[0];assert m.allocations[record]==20
  data=bytes(m.u.mem_read(record,20))
  if name is None:baseline=data
  else:
   offsets=[i for i in range(20)if data[i]!=baseline[i]];assert len(offsets)==1;flags[name]=offsets[0]
 assert flags==dict(new=12,clear=13,complete=14,unknown=16,playable=17,can_play_hard=18),flags
 return dict(native_sha256=hashlib.sha256(raw).hexdigest(),save_entry='0x3ff82c',save_ack='0x424bcc',result_consumer='0x424d9c',result_vtable='0x112b5a0',story_entry='0x4133f0',unique_story_caller='0x55360',story_caller_flag=1,world_projection='0x421660',level_projection='0x4242f4',original_area_flag_offsets=flags,original_area_object_bytes=20,modeled_host_boundaries=sorted(m.modeled),account_or_formation_accessed=False,physical_test=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args();r=verify(a.binary,a.snapshot,a.ipa);a.out.write_text(json.dumps(r,indent=2)+'\n');print('PASS: original save/ack/result/story callbacks and one-flag-at-a-time UserArea parser layout; no account access.')
