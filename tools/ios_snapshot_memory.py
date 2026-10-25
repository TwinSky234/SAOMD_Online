"""Relocate synthetic Darwin allocations away from the original game image.

ASLR on the hosted Mac can put the test heap inside build609's fixed address
range. Move captured data pages and their pointers, preserving object bytes,
page adjacency and offsets. No game code, vtables or ABI fields are fabricated.
"""
import struct

def relocate_snapshot(data):
    pages=set()
    for r in data['regions']:
        n=len(bytes.fromhex(r['hex']))
        pages.update(range(r['address']&~4095,(r['address']+n+4095)&~4095,4096))
    page_map={p:0x4000000000+i*4096 for i,p in enumerate(sorted(pages))}
    def address(p):
        return page_map.get(p&~4095,p&~4095)+(p&4095)
    regions=[]
    for r in data['regions']:
        raw=bytearray.fromhex(r['hex'])
        for i in range((-r['address'])%8,len(raw)-7,8):
            p=struct.unpack_from('<Q',raw,i)[0]
            if p&~4095 in page_map:struct.pack_into('<Q',raw,i,address(p))
        # Split at page boundaries because distant source pages may become
        # adjacent; contiguous captured source pages stay contiguous as well.
        regions.append(dict(address=address(r['address']),hex=raw.hex()))
    return {**data,'map':address(data['map']),
      'queries':[{**q,'address':address(q['address'])} for q in data['queries']],
      'regions':regions}
