"""Execute original build609 GameApi tutorial request producers, without saves.

The driver boundary is observed instead of performing HTTP or native callbacks.
Original request map construction and closure construction/cleanup execute.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import (
    UC_ARM64_REG_PC, UC_ARM64_REG_SP, UC_ARM64_REG_X0, UC_ARM64_REG_X1,
    UC_ARM64_REG_X3, UC_ARM64_REG_X4, UC_ARM64_REG_X5, UC_ARM64_REG_X8,
    UC_ARM64_REG_X29, UC_ARM64_REG_X30,
)
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000)
    m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
    driver,table=m.heap+0xa000,m.heap+0xb000
    m.put(driver,'<Q',table);m.put(m.api+0x10,'<Q',driver);m.put(m.api+0x80,'<Q',100000001)
    for slot,rva in [(91,0x1df4a8),(93,0x1df4c8)]:m.put(table+slot*8,'<Q',m.base+rva)
    m.put(m.base+0x1559c70,'<QQQQf',0,0,0,0,1.0)
    seen=[]
    def observe(u,address,size,_):
        off=address-m.base
        if off not in (0x1df4a8,0x1df4c8):return
        assert u.reg_read(UC_ARM64_REG_X0)==driver
        assert u.reg_read(UC_ARM64_REG_X3)==100000001
        body=u.reg_read(UC_ARM64_REG_X4);container=u.reg_read(UC_ARM64_REG_X5)
        target=m.read(container+24,'<Q')[0];vtable=m.read(target,'<Q')[0]-m.base
        node=m.read(body+16,'<Q')[0];fields={}
        while node:
            assert len(fields)<3
            key=m.string_bytes(node+16).decode()
            value,tag=m.read(node+40,'<qi');assert tag in (2,3,4,5),(key,value,tag)
            fields[key]=value;node=m.read(node,'<Q')[0]
        kind=fields['tutorial_type']
        key='tutorial_version' if off==0x1df4a8 else 'step'
        assert set(fields)=={'tutorial_type',key};value=fields[key]
        record=dict(driver=hex(off),type=kind,field=key,value=value,callback_vtable=hex(vtable))
        if key=='tutorial_version':
            assert m.read(target+8,'<Q')[0]==m.api
            assert m.read(target+16,'<II')==(kind,value)
            record['captured_type_version_match']=True
        seen.append(record);m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,observe)
    for kind in range(1,20):
        m.call(0x410578,m.api,kind,1)
        m.call(0x410748,m.api,kind,4)
        assert seen[-2]['callback_vtable']=='0x11bafa8' and seen[-2]['value']==1
        assert seen[-1]['callback_vtable']=='0x11bb028' and seen[-1]['value']==4
        assert seen[-2]['type']==seen[-1]['type']==kind
    assert len(seen)==38
    return dict(native_sha256=NATIVE_SHA,requests=seen,modeled=sorted(m.modeled|{'driver_boundary','dyld_stack_guard_binding'}),
                physical_device_test=False,account_or_formation_accessed=False)

def check_status_up_close(binary,snapshot):
    m=Machine(binary,snapshot,None)
    popup,widget,menu,empty,guide=(m.heap+i for i in (0xa000,0xb000,0xc000,0xd000,0xe000))
    popup_table,widget_table,driver,driver_table=(m.heap+i for i in (0x20000,0x21000,0x22000,0x23000))
    # Execute both original listeners with one Close widget. Host boundaries
    # stand in for Cocos object retrieval, native touch state, and event delivery.
    root_widget,children,touch,name,position,anchor=(m.stack+i for i in range(0x500,0x680,0x40))
    for obj,table in ((popup,popup_table),(widget,widget_table),(driver,driver_table)):
        m.put(obj,'<Q',table)
    for table,offset,entry in ((popup_table,0x210,root_widget),(widget_table,0x228,children),
                               (widget_table,0x560,touch),(widget_table,0x2b0,name),
                               (widget_table,0x248,position),(widget_table,0xa8,anchor),
                               (driver_table,0x2e8,m.base+0x1df4c8)):
        m.put(table+offset,'<Q',entry)
    m.put(m.api+0x10,'<Q',driver)
    m.put(m.api+0x80,'<Q',100000001)
    m.put(m.base+0x139d758,'<Q',guide)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000)
    m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
    m.put(m.base+0x1559c70,'<QQQQf',0,0,0,0,1.0)
    m.put(widget+0x100,'<I',0)
    m.put(empty,'<QQQ',0,0,0)

    defer=False
    events=[]
    requests=[]
    def observe(u,address,size,_):
        offset=address-m.base
        if offset==0x1df4c8:
            sp,fp,link=(u.reg_read(reg) for reg in (UC_ARM64_REG_SP,UC_ARM64_REG_X29,UC_ARM64_REG_X30))
            assert link==m.base+0x41083c and fp-sp==0x90
            assert m.read(fp+8,'<Q')==(m.base+0x23b98c,)
            requests.append(m.read(guide+0x18,'<I')[0])
            events.append('clear-request')
            if not defer:
                u.reg_write(UC_ARM64_REG_X0,popup)
                u.reg_write(UC_ARM64_REG_PC,m.base+0x23b624)
                return
        elif offset==0x1eb20c or offset in (0x4687dc,0x89140):
            pass
        elif offset==0x4678c0:
            u.reg_write(UC_ARM64_REG_X0,menu)
        elif address==root_widget:
            u.reg_write(UC_ARM64_REG_X0,widget)
        elif offset==0x15a0ec:
            assert m.string_bytes(u.reg_read(UC_ARM64_REG_X1))==b'button_close'
            u.reg_write(UC_ARM64_REG_X0,widget)
        elif offset==0xdaf4cc:
            assert u.reg_read(UC_ARM64_REG_X0)==widget
        elif address==children:
            u.reg_write(UC_ARM64_REG_X0,empty)
        elif address==touch:
            assert u.reg_read(UC_ARM64_REG_X0)==widget
            enabled=u.reg_read(UC_ARM64_REG_X1)
            m.put(widget+0x100,'<I',enabled)
            events.append('close-enabled' if enabled else 'close-disabled')
        elif address==name:
            m.string(u.reg_read(UC_ARM64_REG_X8),b'button_close')
        elif address in (position,anchor):
            u.reg_write(UC_ARM64_REG_X0,0)
        elif offset==0x9f7780:
            m.put(u.reg_read(UC_ARM64_REG_X8),'<Q',0)
        elif offset==0xd2d8:
            events.append('guide-hand')
        else:
            return
        m.finish_host()

    m.u.hook_add(UC_HOOK_CODE,observe)
    for kind in (9,19):
        m.put(guide+0x18,'<I',kind)
        events.clear()
        defer=False
        m.call(0x23b96c,popup)
        assert events==['clear-request','close-enabled','guide-hand','close-disabled']
        assert m.read(widget+0x100,'<I')==(0,)
        events.clear()
        defer=True
        m.call(0x23b96c,popup)
        assert events==['clear-request','close-disabled']
        m.call(0x23b624,popup)
        assert events==['clear-request','close-disabled','close-enabled','guide-hand']
        assert m.read(widget+0x100,'<I')==(1,)
    assert requests==[9,9,19,19]
    return dict(native_status_up_clear_types=[9,19],inline_reply_left_close_disabled=True,
                deferred_reply_enabled_close=True,caller_frame_verified=True)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    report=check(a.binary,a.snapshot)
    report['status_up_close']=check_status_up_close(a.binary,a.snapshot)
    result=json.dumps(report,indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
