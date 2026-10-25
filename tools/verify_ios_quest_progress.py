"""Execute build609's unchanged server quest parser on synthetic captured Values.
No current account, phone save, native quest setter or backend is accessed.
"""
import argparse,json,hashlib
from pathlib import Path
from verify_ios_character_hydration import Machine,NATIVE_SHA
from unicorn.arm64_const import *

class QuestMachine(Machine):
 def hook(self,machine,address,size,user):
  off=address-self.base
  if off==0x89150:
   self.modeled.add('unused_response_logging');self.finish_host();return
  if off==0x1b6678:
   x0,x1,x2,x3,x4,x8=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X4,UC_ARM64_REG_X8]]
   assert bytes(machine.mem_read(x0,12)).split(b'\0')[0]==b'{0}_{1}_{2}' and x1==0
   text='_'.join(str(self.read(p,'<I')[0]) for p in [x2,x3,x4]);self.string(x8,text.encode())
   self.modeled.add('three_integer_cache_key_format');self.finish_host();return
  if off==0x59ba48:
   # All response decoding/containers have completed; observe before original
   # success dispatch transfers ownership to GameApi and then frees temporaries.
   fp=machine.reg_read(UC_ARM64_REG_X29)
   self.maps=dict(areas=fp-0x98,chapters=fp-0xb0,levels=machine.reg_read(UC_ARM64_REG_SP)+0xc8)
   machine.reg_write(UC_ARM64_REG_PC,self.stop);return
  super().hook(machine,address,size,user)

def tree(m,address,key,value):
 begin,root,count=m.read(address,'<QQQ');seen=set();rows=[]
 def visit(node,parent):
  if not node:return
  assert node not in seen and len(seen)<4096;seen.add(node)
  assert m.read(node+16,'<Q')[0]==parent
  left,right=m.read(node,'<QQ');visit(left,node);rows.append((key(node),value(node)));visit(right,node)
 visit(root,address+8)
 assert count==len(rows) and (begin==address+8 if not rows else begin==min(seen,key=lambda n:key(n)))
 assert [r[0] for r in rows]==sorted(set(r[0] for r in rows));return rows

def upgrade_legacy_fixture(m,root):
 # Actions stopped before the corrected fixture could be compiled. Adapt ONLY
 # the synthetic host fixture's old id spelling; use the unchanged original
 # string hash and rebuild its borrowed buckets. Never edits executable bytes.
 data=m.lookup(root,'data');vector=m.read(data,'<Q')[0];begin,end,_=m.read(vector,'<QQQ')
 def rename(table):
  buckets,count,head,size=m.read(table,'<QQQQ');nodes=[]
  while head:
   assert len(nodes)<size;nodes.append(head);head=m.read(head,'<Q')[0]
  assert len(nodes)==size
  for node in nodes:
   if m.string_bytes(node+16)==b'id':m.string(node+16,b'world_id')
  groups={}
  for node in nodes:
   hash=m.call(0x2cb28,table+24,node+16);m.put(node+8,'<Q',hash);groups.setdefault(hash%count,[]).append(node)
  ordered=[n for bucket in sorted(groups) for n in groups[bucket]]
  m.u.mem_write(buckets,bytes(count*8));previous=table+16
  for i,node in enumerate(ordered):
   bucket=m.read(node+8,'<Q')[0]%count
   if not m.read(buckets+bucket*8,'<Q')[0]:m.put(buckets+bucket*8,'<Q',previous)
   m.put(previous,'<Q',node);previous=node
  m.put(previous,'<Q',0)
 for at in range(begin,end,16):
  world=m.map(at);rename(world)
  areas=m.lookup(world,'areas');v=m.read(areas,'<Q')[0];start,finish,_=m.read(v,'<QQQ')
  for row in range(start,finish,16):rename(m.map(row))

def check(binary,snapshot,ipa,legacy_fixture=False):
 m=QuestMachine(binary,snapshot,ipa);root=m.map(m.lookup(m.snapshot['map'],'quest_progress'))
 if legacy_fixture:upgrade_legacy_fixture(m,root)
 m.call(0x59a82c,m.heap+0xc000,root);assert m.maps
 def pointers(node):
  begin,end,capacity=m.read(node+0x38,'<QQQ');assert begin<=end<=capacity and (end-begin)%8==0
  return [m.read(p,'<Q')[0] for p in range(begin,end,8)]
 cache=tree(m,m.maps['levels'],lambda n:m.string_bytes(n+0x20).decode(),pointers)
 assert len(cache)==1 and cache[0][0]=='1_1_1',cache
 records=[]
 for p in cache[0][1]:
  key,level,playable=m.read(p,'<IBB');plays,clears,daily=m.read(p+8,'<iii');rank=m.read(p+0x19,'<B')[0]
  objectives=tree(m,p+0x20,lambda n:m.read(n+0x19,'<B')[0],lambda n:m.read(n+0x1a,'<B')[0])
  records.append(dict(quest_key=key,level=level,playable=bool(playable),play_count=plays,clear_count=clears,play_count_in_day=daily,clear_rank=rank,objectives=objectives))
 expected=[dict(quest_key=7,level=1,playable=True,play_count=3,clear_count=2,play_count_in_day=1,clear_rank=2,objectives=[(1,1),(2,0),(3,1)]),
 dict(quest_key=8,level=2,playable=True,play_count=1,clear_count=0,play_count_in_day=1,clear_rank=2,objectives=[(1,0),(2,0),(3,0)])]
 assert records==expected,records
 assert m.loaded[8]["sha256"]=="c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b"
 return dict(native_sha256=NATIVE_SHA,synthetic_snapshot_sha256=hashlib.sha256(snapshot.read_bytes()).hexdigest(),original_parser='0x59a82c',cache_key=cache[0][0],records=records,
  synthetic_legacy_fixture_field_upgrade=legacy_fixture,modeled=sorted(m.modeled),loaded_masters=m.loaded,physical_device_test=False,account_or_formation_accessed=False,original_success_callback_invoked=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path);p.add_argument('--legacy-fixture',action='store_true');a=p.parse_args()
 text=json.dumps(check(a.binary,a.snapshot,a.ipa,a.legacy_fixture),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
