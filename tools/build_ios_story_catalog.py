"""Export numeric main-story identities from the original IPA; no player data."""
import argparse,hashlib,json,sys,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT));sys.path.insert(0,str(ROOT/'tools'))
from flatbuffer import Decoder
HASHES={'quest':'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b','quest_level':'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc'}
def build(ipa,header):
 tables={}
 with zipfile.ZipFile(ipa)as z:
  for name,digest in HASHES.items():
   raw=z.read('Payload/QAGL.app/en/data/'+name+'.bin');assert hashlib.sha256(raw).hexdigest()==digest
   tables[name]=Decoder(raw,json.loads((ROOT/'fb'/f'{name}.schema').read_text())).decode()['items']
 quests=sorted((q for q in tables['quest']if q['world_id']in[1001,1002,1003]),key=lambda q:q['quest_id'])
 assert len(quests)==249 and sum(q['type']=='Quest'for q in quests)==137 and sum(q['type']=='Story'for q in quests)==112
 levels={q['quest_id']:q['levels']for q in tables['quest_level']}
 rows=[]
 for q in quests:
  assert sorted(l['difficulty']for l in levels[q['quest_id']])==[1,2]
  assert isinstance(q['tag'],str) and 0<len(q['tag'])<=64
  rows.append(' {%d,%d,%d,%s,%s},\n'%(q['quest_id'],q['world_id'],q['chapter_id'],'true'if q['type']=='Story'else'false',json.dumps(q['tag'],ensure_ascii=True)))
 text='''#pragma once
#include <cstdint>
#include <algorithm>
#include <iterator>
namespace saomd {
// Generated identities and exact display tags from the hash-pinned original IPA.
// Display labels are not quest-unlock or completion state.
struct StoryQuestMaster {std::uint32_t quest,world,chapter;bool story;const char *label;};
inline constexpr StoryQuestMaster StoryQuestMasters[]={
'''+''.join(rows)+'''};
inline const StoryQuestMaster *storyQuestMaster(std::uint32_t quest){
 auto first=std::begin(StoryQuestMasters),last=std::end(StoryQuestMasters);
 auto row=std::lower_bound(first,last,quest,[](const auto &a,auto id){return a.quest<id;});
 return row!=last&&row->quest==quest?row:nullptr;
}
}
'''
 header.write_text(text,newline='\n')
 return dict(quest_count=249,battles=137,stories=112,sources=HASHES,header_sha256=hashlib.sha256(text.encode()).hexdigest(),player_data_accessed=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('ipa',type=Path);p.add_argument('--header',type=Path,required=True);a=p.parse_args();print(json.dumps(build(a.ipa,a.header),indent=2))
