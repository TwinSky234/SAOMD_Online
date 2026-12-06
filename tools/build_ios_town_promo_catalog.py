"""Extract original iOS Scout-promotion identities; never reads a player save."""
import argparse,hashlib,json,sys,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT),str(ROOT/'tools')]
from flatbuffer import Decoder
PIN='c277c4338dd4f3a20d49946c112f1319b2efb91b678523041a07af50cf9b72f4'
def build(ipa,header):
 with zipfile.ZipFile(ipa)as z:raw=z.read('Payload/QAGL.app/en/data/banner.bin')
 assert hashlib.sha256(raw).hexdigest()==PIN
 rows=Decoder(raw,json.loads((ROOT/'fb/banner.schema').read_text())).decode()['items']
 rows=sorted((r for r in rows if (r['type']==1 or (r['type']==2 and r['id'] in (6,11,16,110041)))
              and r['image'].startswith('images/lottery/') and r['image'].endswith('.png')),key=lambda r:r['id'])
 assert len({r['id']for r in rows})==len(rows)
 text='''#pragma once
#include <cstdint>
#include <algorithm>
#include <iterator>
namespace saomd {
// Exact master IDs/images/targets from original banner.bin; not server odds.
struct TownPromoMaster {std::uint32_t id,target;const char *image;std::uint8_t type=1;};
inline constexpr TownPromoMaster TownPromoMasters[]={
'''+''.join(' {%d,%d,%s%s},\n'%(r['id'],r['f004'],json.dumps(r['image']),',2' if r['type']==2 else '')for r in rows)+'''};
inline const TownPromoMaster *townPromoMaster(std::uint32_t id){
 auto first=std::begin(TownPromoMasters),last=std::end(TownPromoMasters);
 auto row=std::lower_bound(first,last,id,[](const auto &a,auto n){return a.id<n;});
 return row!=last&&row->id==id?row:nullptr;
}
}
'''
 header.write_text(text,newline='\n');return {'original_banner_sha256':PIN,'scout_promos':len(rows),'header_sha256':hashlib.sha256(text.encode()).hexdigest()}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('ipa',type=Path);p.add_argument('--header',type=Path,required=True);a=p.parse_args();print(json.dumps(build(a.ipa,a.header)))
