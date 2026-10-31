"""Execute the original empty-response Scout parser; no account or network."""
import argparse,json
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def verify(binary,snapshot):
    m=Machine(binary,snapshot,None)
    carrier,callback,table,empty,status=m.heap+0x1000,m.heap+0x1800,m.heap+0x1900,m.heap+0x4000,m.heap+0x4800
    trap=m.stack+0x300
    m.put(carrier+40,'<Q',callback);m.put(callback,'<Q',table);m.put(table+48,'<Q',trap);m.put(status,'<i',503)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
    callbacks=[]
    def hook(u,address,size,_):
        if address==m.base+0x89150:m.finish_host()
        elif address==trap:
            result,ok,code=[u.reg_read(r)for r in [UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3]]
            assert m.read(result,'<QQQ')==(0,0,0)
            callbacks.append({'ok':m.read(ok,'<B')[0],'code':m.read(code,'<i')[0]});m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    before=bytes(m.u.mem_read(m.api,0x700))
    m.call(0x5c453c,carrier,0,empty,status)
    assert callbacks==[{'ok':0,'code':503}],callbacks
    assert bytes(m.u.mem_read(m.api,0x700))==before
    return {'native_sha256':NATIVE_SHA,'parser':'0x5c453c','empty_response_callbacks':callbacks,'account_model_unchanged':True,'physical_ui_verified':False,'network':False,'modeled':sorted(m.modeled)}

if __name__=='__main__':
    from pathlib import Path
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    result=verify(a.binary,a.snapshot);a.out.write_text(json.dumps(result,indent=2)+'\n');print('PASS: original Scout failure callback returns once with503 and an empty result; no account mutation.')
