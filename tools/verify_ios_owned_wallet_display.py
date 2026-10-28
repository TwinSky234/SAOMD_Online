"""Pin the original offline-placeholder/native-wallet branches without game writes."""
import argparse,json,re,hashlib
from pathlib import Path
import lief,capstone

def verify(binary,header):
 raw=binary.read_bytes();assert hashlib.sha256(raw).hexdigest()=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
 image=lief.MachO.parse(str(binary)).at(0);base=image.imagebase
 dis=capstone.Cs(capstone.CS_ARCH_ARM64,capstone.CS_MODE_ARM)
 source=header.read_text().split('sites{',1)[1].split('};',1)[0];sites=[int(x,16) for x in re.findall(r'0x[0-9a-f]+',source)];assert len(sites)==len(set(sites))==35
 def instructions(at,n):return list(dis.disasm(bytes(image.get_content_from_virtual_address(base+at,n)),at))
 checks=[]
 for site in sites:
  call,branch,placeholder,jump=instructions(site-4,16)
  assert call.mnemonic=='bl' and call.op_str=='#0x665198'
  assert branch.mnemonic=='tbz' and branch.op_str.startswith('w0, #0, ')
  assert placeholder.mnemonic=='mov' and placeholder.op_str.endswith(', #0x3e8')
  target=int(branch.op_str.rsplit('#',1)[1],16);load=instructions(target,4)[0]
  assert load.mnemonic=='ldr' and load.op_str.endswith(', #0x620]')
  assert load.op_str.split(',')[0]==placeholder.op_str.split(',')[0]
  checks.append({'return_address':hex(site),'actual_wallet_read':hex(target)})
 return {'native_sha256':hashlib.sha256(raw).hexdigest(),'verified_display_branches':checks,'count':len(checks),'global_offline_mode_changed':False,'account_or_formation_written':False,'physical_ui_test':False}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args();r=verify(a.binary,Path('ios/native/OwnedWalletDisplay.hpp'));a.out.write_text(json.dumps(r,indent=2)+'\n');print('PASS: 35 original wallet branches pinned; no account writes.')
