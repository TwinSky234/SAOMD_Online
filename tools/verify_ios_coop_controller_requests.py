"""Trace original create/join request construction without a server or save."""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
    driver,table,preferences,comment=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000,m.heap+0xd000
    trap=m.stack+0x300;m.put(driver,'<Q',table)
    for slot in (50,54,55):m.put(table+slot*8,'<Q',trap)
    m.put(m.base+0x1559c70,'<QQQQfI',0,0,0,0,1.0,0) # dyld-initialized empty ValueMap
    m.put(m.api+0x10,'<Q',driver);m.put(m.api+0x80,'<Q',123456789)
    m.string(m.api+0x68,b'isolated');m.string(comment,b'Hello')
    before=bytes(m.u.mem_read(m.api,0x700))
    calls=[]
    def hook(u,address,size,_):
        if address in (m.base+0x3fc8c8,m.base+0xdaf01c):
            source=u.reg_read(UC_ARM64_REG_X1);m.string(u.reg_read(UC_ARM64_REG_X0),bytes(u.mem_read(source,256)).split(b'\0')[0])
        elif address==m.base+0xbbb428:u.reg_write(UC_ARM64_REG_X0,preferences)
        elif address==m.base+0xbbac6c:m.string(u.reg_read(UC_ARM64_REG_X8),b'original-assets-version')
        elif address==trap:
            body=u.reg_read(UC_ARM64_REG_X4);fields={};node=m.read(body+16,'<Q')[0]
            while node:
                key=m.string_bytes(node+16).decode();value=node+40;bits,tag,_=m.read(value,'<Qii')
                assert tag in (2,3,9),(key,tag)
                fields[key]=m.string_bytes(bits).decode()if tag==9 else bits
                node=m.read(node,'<Q')[0]
            callback=u.reg_read(UC_ARM64_REG_X5);callable=m.read(callback+24,'<Q')[0]
            calls.append(dict(uri=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode(),uid=u.reg_read(UC_ARM64_REG_X3),fields=fields,
                callback_vtable=hex(m.read(callable,'<Q')[0]-m.base),return_address=hex(u.reg_read(UC_ARM64_REG_X30)-m.base)))
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    # Original GameApi create API: quest, master difficulty, three locks, comment,
    # master event. No room number is supplied by this controller request.
    for r,v in [(UC_ARM64_REG_X4,0),(UC_ARM64_REG_X5,0),(UC_ARM64_REG_X6,comment),(UC_ARM64_REG_X7,0)]:m.u.reg_write(r,v)
    m.call(0x40aa08,m.api,4202021,2,0)
    m.call(0x40c150,m.api,43463)
    m.string(comment,b'43463');m.call(0x40c350,m.api,comment)
    m.call(0x40be70,m.api,1,0,0)
    assert calls[:3]==[
        dict(uri='quest-board',uid=123456789,fields=dict(quest_key=4202021,level=2,user_slot1_lock=0,user_slot2_lock=0,user_slot3_lock=0,comment='Hello',master_event_id=0,assets_version='original-assets-version'),callback_vtable='0x11b9998',return_address='0x40ac74'),
        dict(uri='quest-board/join',uid=123456789,fields=dict(id=43463,assets_version='original-assets-version'),callback_vtable='0x11b9d58',return_address='0x40c264'),
        dict(uri='quest-board/join',uid=123456789,fields=dict(room_key='43463',assets_version='original-assets-version'),callback_vtable='0x11b9e68',return_address='0x40c464')],calls
    assert calls[3]==dict(uri='quest-board/party/search',uid=123456789,fields={},callback_vtable='0x11b9cc8',return_address='0x40c048')
    assert len(calls)==4
    assert before==bytes(m.u.mem_read(m.api,0x700))
    return dict(native_sha256=NATIVE_SHA,original_requests=calls,GameApi_unchanged=True,
        modeled=['libc/allocation/C_string_assignment','AssetsVersion_preference','dyld_empty_ValueMap','driver_request_boundary'],
        controller_hooks_installed=False,actual_network=False,actual_account_or_formation_access=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
