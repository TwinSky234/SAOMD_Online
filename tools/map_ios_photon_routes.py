"""Pin original iOS SDK argument boundaries, not Android offsets or live hooks."""
import argparse,hashlib,json,struct
from pathlib import Path
import lief

FUNCTIONS={
 'client_constructor':0x790650,'client_connect':0x790dac,
 'sdk_string_from_wide':0x77b67c,'sdk_string_destructor':0x77b7e4,
 'authentication_constructor':0x7a08b4,'authentication_user_id_setter':0x7a0a98,
 'authentication_destructor':0x7a0e74,'authentication_copy':0x10e608,
 'select_region':0x7925d8,'network_connect_wrapper':0x10c8e4,
 'network_frame_dispatch':0x10d0f0,'sdk_peer_dispatch_wrapper':0x790f94,
 'connect_return':0x10dab0,'disconnect_return':0x10db98,
 'client_common_destructor':0x790a34,'client_destructor':0x790d60,'client_deleting_destructor':0x790d6c,
 'packet_uid_getter':0x1b7030,'packet_byte_field_lookup':0x1b1844,'packet_object_constructor':0x7738a0,
 'packet_object_destructor':0x773a40,'packet_hashtable_put':0x773214,'packet_object_type':0x7739e4,'packet_object_dimensions':0x773a04,
}
def recover(path):
    raw=path.read_bytes();digest=hashlib.sha256(raw).hexdigest()
    assert digest=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    m=lief.MachO.parse(str(path)).at(0);base=m.imagebase
    def read(offset,n):
        address=base+offset;s=next(s for s in m.segments if s.virtual_address<=address<s.virtual_address+s.file_size)
        return raw[s.file_offset+address-s.virtual_address:][:n]
    calls=[]
    for site,target in [(0x10c794,0x790650),(0x10ca34,0x790dac),(0x10caf0,0x790dac),(0x10ce00,0x7925d8)]:
        ins=struct.unpack('<I',read(site,4))[0];assert ins>>26==0b100101
        immediate=ins&0x3ffffff
        if immediate&(1<<25):immediate-=1<<26
        assert site+immediate*4==target
        calls.append(dict(site=hex(site),target=hex(target),return_address=hex(site+4)))
    # Exact original field access in the user ID setter; no GameApi/account or
    # formation offset is supplied to the argument-preparation helper.
    assert read(0x7a0aa8,4)==bytes.fromhex('60820191') # add x0,x19,#0x60; +0x48 is the token
    assert read(0x7a08d8,8)==bytes.fromhex('e81f003268220039') # auth type255
    return dict(native_build=609,native_sha256=digest,enabled=False,network_attempted=False,
      physical_device_validated=False,callbacks_fabricated=False,
      functions={name:dict(rva=hex(offset),prefix16=read(offset,16).hex()) for name,offset in FUNCTIONS.items()},
      original_call_sites=calls,authentication_size=120,sdk_string_size=24,
      user_id_setter_field=96,token_field=72,default_auth_type=255,
      original_custom_auth_server=read(0xf976a6,80).split(b'\0')[0].decode(),
      limitation='Argument/ownership boundaries only. Native scheduling, callbacks, room roster and battle protocol remain unconnected.')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    result=recover(a.binary);a.out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(dict(functions=len(FUNCTIONS),call_sites=len(result['original_call_sites']),enabled=False)))
