"""Execute original equipment decode and stat calculation using real IPA masters.

Only imports, allocation/RNG and original master-file I/O are provided by the
shared CPU fixture. No decoder, master lookup, protected-value or stat method
is replaced. No phone, account or save is read or changed.
"""
import argparse,json
from pathlib import Path
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot,ipa):
    m=Machine(binary,snapshot,ipa);obj=m.heap+0xa000
    m.u.mem_write(obj-16,b'G'*16);m.u.mem_write(obj+0x1b0,b'H'*16)
    m.call(0x6f8700,obj+0x18)
    fields=m.map(m.lookup(m.snapshot['map'],'equipment_hydration'));m.call(0x6d9db0,obj,fields)
    def state():return dict(id=m.read(obj+8,'<I')[0],level=m.read(obj+0xc,'<i')[0],master_equipment_id=m.read(obj+0x10,'<I')[0],
        favorite=m.read(obj+0x1a8,'<B')[0],stats=[m.call(0xcc74,obj+0x18+40*i) for i in range(10)])
    first=state();assert (first['id'],first['master_equipment_id'],first['level'],first['favorite'])==(777,1100011,1,1)
    # The first original master has zero base stats. Do not invent positive
    # stats for it; also verify a second actual master with nonzero stats below.
    assert first['stats']==[0]*10
    cached_master=m.read(obj,'<Q')[0];assert cached_master
    fields=m.map(m.lookup(m.snapshot['map'],'equipment_overlay'));m.call(0x6d9db0,obj,fields)
    later=state();assert (later['id'],later['master_equipment_id'],later['level'],later['favorite'])==(777,1100011,20,0)
    assert m.read(obj,'<Q')[0]==cached_master
    fields=m.map(m.lookup(m.snapshot['map'],'equipment_hydration'))
    m.put(m.lookup(fields,'master_equipment_id'),'<i',1100021)
    m.call(0x6d9db0,obj,fields);other=state()
    assert other['master_equipment_id']==1100021 and other['level']==1 and other['favorite']==1
    assert any(other['stats']) and all(0<=n<1000000 for n in other['stats'])
    assert bytes(m.u.mem_read(obj-16,16))==b'G'*16 and bytes(m.u.mem_read(obj+0x1b0,16))==b'H'*16
    assert m.loaded[18]['sha256']=='749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb'
    assert m.loaded[104]['sha256']=='14ec5ee27e34a2c8c9c0133d6135da1fa47c2e47a9ff24218cb0f8e3d5aaece2'
    assert {r['key'] for r in m.field_reads}=={'id','master_equipment_id','level','favorite'}
    return dict(native_sha256=NATIVE_SHA,original_decoder='0x6d9db0',original_stats_constructor='0x6f8700',
        original_stats_calculation='0x6f8704',initial=first,overlay=later,second_original_master=other,missing_ID_and_master_retained=True,
        object_guards_preserved=True,files=list(m.loaded.values()),field_reads=m.field_reads,modeled=sorted(m.modeled),
        actual_account_or_save_accessed=False,physical_device_test=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot,a.ipa),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
