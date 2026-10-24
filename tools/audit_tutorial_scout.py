"""Audit the verified tutorial routes, empty driver slots and original banner artwork."""
import argparse,hashlib,json,zipfile
from pathlib import Path
from elftools.elf.elffile import ELFFile
from ccz import decode
from saomd240_archive import verify,APK_SIZE,APK_SHA256

ENGINE_SHA='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
def audit(engine,apk):
    if hashlib.sha256(engine.read_bytes()).hexdigest()!=ENGINE_SHA:raise ValueError('wrong game engine')
    verify(apk,APK_SIZE,APK_SHA256)
    with engine.open('rb') as f:
        elf=ELFFile(f)
        def read(address):
            for segment in elf.iter_segments():
                if segment['p_type']=='PT_LOAD' and segment['p_vaddr']<=address<segment['p_vaddr']+segment['p_filesz']:
                    start=address-segment['p_vaddr'];return segment.data()[start:start+4]
            raise ValueError('unmapped instruction')
        instructions={0x12c7790:'c0035fd6',0x12c7798:'c0035fd6',0xc4420c:'e1031e32',0xc44398:'e3031e32'}
        for address,expected in instructions.items():
            if read(address).hex()!=expected:raise ValueError('tutorial instruction mismatch at '+hex(address))
    with zipfile.ZipFile(apk) as archive:
        logical='images/lottery/image_lottery_tutorial_4005_s.png'
        raw=archive.read('assets/en/'+logical)
        meta=json.loads(archive.read('assets/en/project.manifest'))['assets'][logical]
        if meta['size']!=len(raw) or meta['md5']!=hashlib.md5(raw).hexdigest():raise ValueError('original artwork mismatch')
    return {'scope':'tutorial-scout-static-audit-v117','engine_sha256':ENGINE_SHA,
        'list_request':{'caller_rva':'0xc4420c','type':4,'target_rva':'0xdecce0','dummy_slot':'0x298','dummy_target_rva':'0x12c7790','instruction':'ret'},
        'draw_request':{'caller_rva':'0xc44398','route':4,'target_rva':'0xded2d8','dummy_slot':'0x2a8','dummy_target_rva':'0x12c7798','instruction':'ret'},
        'original_art':{'logical_path':logical,'bytes':len(raw),'md5':hashlib.md5(raw).hexdigest(),'sha256':hashlib.sha256(raw).hexdigest(),'decoded_sha256':hashlib.sha256(decode(raw)).hexdigest(),'matches_original_manifest':True},
        'art_does_not_establish':['server_banner_info','starter_pool','roll_weights','delivery_receipt','tutorial_completion'],
        'live_game_executed':False,'database_written':False,'existing_accounts_changed':False}

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    for name in ['engine','apk','output']:p.add_argument('--'+name,type=Path,required=True)
    a=p.parse_args();result=audit(a.engine,a.apk);a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
