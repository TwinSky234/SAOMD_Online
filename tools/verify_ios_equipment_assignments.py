"""Execute build609 equipment lookup/setter with synthetic memory only.

Only GameApi singleton and downstream stat recomputation are modeled. The
original setter and actual equipment registry search execute unchanged. This
does not touch a phone, mutate a save or prove equipment master/level export.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    character,ids,pointers,registry=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000,m.heap+0xd000
    equipment=[m.heap+0xe000+i*64 for i in range(3)]
    m.put(m.api+0x188,'<QQQ',registry,registry+24,registry+24)
    m.put(registry,'<QQQ',*equipment)
    for obj,id in zip(equipment,[17,19,20]):m.put(obj+8,'<I',id)
    m.put(character+0x300,'<QQQ',ids,ids+12,ids+12);m.put(character+0x318,'<QQQ',pointers,pointers+24,pointers+24)
    m.put(character+0x10,'<I',9);m.put(character+0x68,'<Q',77);m.put(m.api+0x80,'<Q',77)
    recomputes=[]
    def hook(u,address,size,_):
        if address!=m.base+0x2307b4:return
        recomputes.append(u.reg_read(UC_ARM64_REG_X0));m.modeled.add('downstream_character_stat_recomputation');m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    before_api=bytes(m.u.mem_read(m.api,0x700));before_registry=bytes(m.u.mem_read(registry,24));cases=[]
    for slot,id,expected in [(1,17,equipment[0]),(2,19,equipment[1]),(3,20,equipment[2]),(3,0,0),(1,20,equipment[2])]:
        before=bytes(m.u.mem_read(character,0x340));old_ids=bytes(m.u.mem_read(ids,12));old_ptr=bytes(m.u.mem_read(pointers,24))
        m.call(0x230dec,character,slot,id)
        assert m.read(ids+(slot-1)*4,'<I')[0]==id and m.read(pointers+(slot-1)*8,'<Q')[0]==expected
        assert bytes(m.u.mem_read(character,0x340))==before
        assert all(x==y for i,(x,y) in enumerate(zip(old_ids,bytes(m.u.mem_read(ids,12)))) if not (slot-1)*4<=i<slot*4)
        assert all(x==y for i,(x,y) in enumerate(zip(old_ptr,bytes(m.u.mem_read(pointers,24)))) if not (slot-1)*8<=i<slot*8)
        cases.append(dict(slot=slot,equipment_id=id,registry_object_resolved=expected!=0,other_slots_unchanged=True))
    assert bytes(m.u.mem_read(m.api,0x700))==before_api and bytes(m.u.mem_read(registry,24))==before_registry
    assert len(recomputes)==len(cases) and all(x==character for x in recomputes)
    assert m.call(0x406910,m.api,999)==0
    return dict(native_sha256=NATIVE_SHA,original_setter='0x230dec',original_lookup='0x406910',
        api_registry_offset='0x188',equipment_id_offset='0x8',character_ids_offset='0x300',character_pointers_offset='0x318',
        cases=cases,modeled=sorted(m.modeled),actual_save_or_account_accessed=False,physical_device_test=False,complete_equipment_export=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
