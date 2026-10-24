"""Pin and record build555's version-key failure before downloader creation.

Static control-flow evidence plus strict reference metadata decoding; not an
Android test or an assertion that a different version row would be compatible.
"""
import argparse
import hashlib
import io
import json
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN
from elftools.elf.elffile import ELFFile
from ccz import decode
from flatbuffer import Decoder

ENGINE='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
MASTER='9f15b5b69788bf47d4d8cf4f63c0dcef35892327e00f28c9bb9446a4297af9ad'


def audit(engine, master, schema, selector='3.0.2'):
    raw=engine.read_bytes(); metadata=master.read_bytes()
    if hashlib.sha256(raw).hexdigest()!=ENGINE or hashlib.sha256(metadata).hexdigest()!=MASTER:
        raise ValueError('unrecognized evidence input')
    elf=ELFFile(io.BytesIO(raw)); dis=Cs(CS_ARCH_ARM64,CS_MODE_LITTLE_ENDIAN)
    def read(at,n):
        seg=next(s for s in elf.iter_segments() if s['p_type']=='PT_LOAD' and
                 s['p_vaddr']<=at and at+n<=s['p_vaddr']+s['p_filesz'])
        off=at-seg['p_vaddr']+seg['p_offset'];return raw[off:off+n]
    def window(a,b):
        return [dict(address=hex(i.address),mnemonic=i.mnemonic,operands=i.op_str)
                for i in dis.disasm(read(a,b-a),a)]
    if read(0x1053b74,4)!=bytes.fromhex('e00314aa'):
        raise ValueError('unexpected asset URL callsite')
    payload=decode(metadata) if metadata[:4] in (b'CCZp',b'CCZ!') else metadata
    decoded=Decoder(payload,json.loads(schema.read_text())).decode()
    rows=decoded['f000'];parts=selector.split('.')
    if len(parts)<2 or not all(x.isdigit() for x in parts):raise ValueError('invalid content selector')
    key='/'.join(parts[:2]);match=next((r for r in rows if r['f000']==key),None)
    return dict(scope='static-native-asset-initialization-audit',engine_sha256=ENGINE,
                reference_master_sha256=MASTER,observed_selector_from_v109=selector,
                lookup_key=key,available_keys=[r['f000'] for r in rows],row_present=match is not None,
                retired_base=read(0x1bd3bd8,80).split(b'\0')[0].decode(),
                evidence={'split_on_dot':window(0x1053e40,0x1053e50),
                          'join_first_two_with_slash':window(0x1053e60,0x1053e9c),
                          'lookup_and_null_failure':window(0x1053ffc,0x1054020),
                          'null_exit':window(0x1054068,0x1054070),
                          'bsearch':window(0x1054e50,0x1054e7c),
                          'p100057_on_init_false':window(0x1053a9c,0x1053ab8)},
                no_version_rows_fabricated=True,native_downloader_verified=False)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    for n in ['engine','master','schema','output']:p.add_argument('--'+n,type=Path,required=True)
    a=p.parse_args();result=audit(a.engine,a.master,a.schema)
    a.output.write_text(json.dumps(result,indent=2)+'\n',encoding='utf8')
    print(json.dumps({k:result[k] for k in ['lookup_key','available_keys','row_present']}))
