"""Pin the authorized archived weapon reconstruction in the signed native code."""
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
source = json.loads((root / 'ios/data/archived-weapon-pool-v1.json').read_text(encoding='utf8'))
assert source['ruleStatus'] == 'archived-reconstruction-not-verified-official-server'
canonical = json.dumps(source, sort_keys=True, ensure_ascii=False, separators=(',', ':'))
digest = hashlib.sha256(canonical.encode()).hexdigest()
rows = sorted((r['equipmentId'], r['rarity']) for g in source['groups'] for r in g['weapons'])
assert len(rows) == len({r[0] for r in rows}) == 63
header = '''#pragma once
#include <cstdint>
namespace saomd {
// Authorized archive reconstruction, not verified original server rules.
inline constexpr const char *ArchivedWeaponCatalogueDigest="'''+digest+'''";
struct ArchivedWeaponMaster {std::uint32_t master,rarity;};
inline constexpr ArchivedWeaponMaster ArchivedWeaponMasters[]={
'''+''.join(' {%d,%d},\n'%r for r in rows)+'''};
inline bool archivedWeaponMatches(std::uint32_t master,std::uint32_t rarity){
 for(const auto &row:ArchivedWeaponMasters)if(row.master==master)return row.rarity==rarity;
 return false;
}
}
'''
(root / 'ios/native/ArchivedWeaponCatalog.hpp').write_text(header, newline='\n')
print(json.dumps({'catalogue_digest': digest, 'weapons': len(rows)}))
