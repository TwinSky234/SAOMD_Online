"""Run the unchanged iOS Scout result parser on synthetic weapon payloads.

The parser's result is borrowed only during its callback. This verifies the
single/eleven layouts, including retained per-item maps, without any account.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def verify(binary,snapshot,count):
    m=Machine(binary,snapshot,None)
    payload=m.map(m.lookup(m.snapshot['map'],f'weapon_draw_{count}'))
    carrier,callback,table,status=[m.heap+n for n in (0x1000,0x1800,0x1900,0x4800)]
    trap=m.stack+0x300
    m.put(carrier+40,'<Q',callback);m.put(callback,'<Q',table);m.put(table+48,'<Q',trap)
    m.put(status,'<i',200);m.put(m.base+0x1090768,'<Q',m.heap+0x9000)
    m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
    calls=[]
    def hook(u,address,size,_):
        if address==m.base+0x89150:m.finish_host()
        elif address==trap:
            result,ok,code=[u.reg_read(r) for r in (UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3)]
            assert m.read(ok,'<B')==(1,) and m.read(code,'<i')==(200,)
            start,end,cap=m.read(result,'<QQQ');assert end-start==88*count and cap>=end
            for i,at in enumerate(range(start,end,88)):
                assert m.read(at,'<8i')==(1300124,9+i,0,1,1,1,4,0)
                assert m.read(at+32,'<BB')==(int(i==0),0)
                node=m.read(at+40+16,'<Q')[0];fields={};seen=set()
                while node:
                    assert node not in seen and len(seen)<32;seen.add(node)
                    inline=bytes(u.mem_read(node+16,24));length=inline[23]
                    if length&128:
                        pointer,length,_=m.read(node+16,'<QQQ');key=bytes(u.mem_read(pointer,length)).decode()
                    else:key=inline[:length].decode()
                    if m.read(node+48,'<i')[0] in (2,3):fields[key]=m.read(node+40,'<i')[0]
                    node=m.read(node,'<Q')[0]
                assert fields['master_data_id']==1300124 and fields['user_data_id']==9+i and fields['level']==1
            assert m.read(result+32,'<i')==(485 if count==1 else 350,)
            calls.append(count);m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    before=bytes(m.u.mem_read(m.api,0x700))
    m.call(0x5c453c,carrier,0,payload,status)
    assert calls==[count] and bytes(m.u.mem_read(m.api,0x700))==before
    return {'count':count,'result_stride':88,'retained_maps_verified':True,
            'callback_count':len(calls),'account_memory_unchanged':True,'modeled':sorted(m.modeled)}

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path)
    p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    report={'native_sha256':NATIVE_SHA,'parser':'0x5c453c','real_account_used':False,
            'network':False,'physical_device_verified':False,'cases':[verify(a.binary,a.snapshot,n) for n in (1,11)]}
    a.out.write_text(json.dumps(report,indent=2)+'\n')
    print('PASS: original weapon draw parser returns 1/11 distinct records and retained maps; account unchanged.')
