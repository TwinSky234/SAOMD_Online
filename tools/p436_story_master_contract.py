"""Exact build555 registered main-story master contract.

Reads the original quest/quest_appearance/quest_level FlatBuffers directly
with a tiny bounded decoder. No third-party Python package, database, device,
APK, save, wallet, ownership or Scout write is required.

P4.36 supports ONLY the original SAO/ALO/GGO main-story chain
(worlds 1001/1002/1003), not event/ranking worlds.
"""
from __future__ import annotations
import hashlib,json,struct
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
ASSETS=ROOT/"split_InstallTimeAssetPack"/"assets"
WORLD_IDS=(1001,1002,1003)
ROOT_QUEST=1001001
MISSION_QUEST=1002001
FINAL_QUEST=1044004
FINAL_TAG="Story 14-4"
EXPECTED_QUESTS=249
EXPECTED_APPEARANCE_ROWS=498
EXPECTED_BATTLES=137
EXPECTED_STORIES=112
MAX_VECTOR=20000

class FB:
 def __init__(self,data:bytes):
  if not isinstance(data,bytes) or len(data)<16:raise ValueError("flatbuffer missing")
  self.b=data
 def u8(self,p):self._range(p,1);return self.b[p]
 def u16(self,p):self._range(p,2);return struct.unpack_from("<H",self.b,p)[0]
 def u32(self,p):self._range(p,4);return struct.unpack_from("<I",self.b,p)[0]
 def i32(self,p):self._range(p,4);return struct.unpack_from("<i",self.b,p)[0]
 def _range(self,p,n):
  if not isinstance(p,int) or p<0 or n<0 or p+n>len(self.b):
   raise ValueError("flatbuffer pointer outside file")
 def root(self):
  p=self.u32(0)
  self._range(p,4)
  return p
 def field(self,table,index):
  vtable=table-self.i32(table)
  self._range(vtable,4)
  length=self.u16(vtable)
  if length<4 or vtable+length>len(self.b):raise ValueError("invalid vtable")
  entry=vtable+4+index*2
  if entry+2>vtable+length:return None
  off=self.u16(entry)
  if off==0:return None
  p=table+off
  self._range(p,1)
  return p
 def scalar_u32(self,table,index,default=0):
  p=self.field(table,index);return default if p is None else self.u32(p)
 def scalar_u8(self,table,index,default=0):
  p=self.field(table,index);return default if p is None else self.u8(p)
 def string(self,table,index,default=""):
  p=self.field(table,index)
  if p is None:return default
  start=p+self.u32(p);n=self.u32(start)
  if n>1_000_000:raise ValueError("oversized flatbuffer string")
  self._range(start+4,n)
  return self.b[start+4:start+4+n].decode("utf-8")
 def table_vector(self,table,index):
  p=self.field(table,index)
  if p is None:return []
  vec=p+self.u32(p);n=self.u32(vec)
  if n>MAX_VECTOR:raise ValueError("oversized flatbuffer vector")
  out=[]
  for i in range(n):
   e=vec+4+i*4;target=e+self.u32(e)
   self._range(target,4);out.append(target)
  return out

def sha(path:Path)->str:
 return hashlib.sha256(path.read_bytes()).hexdigest()

def quest_rows():
 fb=FB((ASSETS/"quest.bin").read_bytes())
 out=[]
 for t in fb.table_vector(fb.root(),0):
  out.append({
   "world_id":fb.scalar_u32(t,0),
   "no":fb.scalar_u32(t,2),
   "quest_id":fb.scalar_u32(t,3),
   "chapter_id":fb.scalar_u32(t,4),
   "name":fb.string(t,6),
   "tag":fb.string(t,7),
   "type":fb.string(t,8),
  })
 return out

def appearance_rows():
 fb=FB((ASSETS/"quest_appearance.bin").read_bytes())
 return [{
   "stage_id":fb.scalar_u32(t,0),
   "quest_id":fb.scalar_u32(t,1),
   "required_cleared_quest":fb.scalar_u32(t,4),
 } for t in fb.table_vector(fb.root(),0)]

def quest_level_rows():
 fb=FB((ASSETS/"quest_level.bin").read_bytes())
 out={}
 for q in fb.table_vector(fb.root(),0):
  qid=fb.scalar_u32(q,0)
  levels=fb.table_vector(q,1)
  out[qid]=sorted(fb.scalar_u8(level,1) for level in levels)
 return out

def build_contract():
 quests={
  q["quest_id"]:q for q in quest_rows()
  if q["world_id"] in WORLD_IDS
 }
 if len(quests)!=EXPECTED_QUESTS:
  raise ValueError(f"main story quest count drift: {len(quests)}")
 if any(q["type"] not in ("Quest","Story") for q in quests.values()):
  raise ValueError("main story contains unexpected quest type")

 appearances=[a for a in appearance_rows() if a["quest_id"] in quests]
 if len(appearances)!=EXPECTED_APPEARANCE_ROWS:
  raise ValueError(f"main story appearance row count drift: {len(appearances)}")
 if len({a["stage_id"] for a in appearances})!=len(appearances):
  raise ValueError("duplicate main story stage id")

 first={}
 for qid in quests:
  rows=[a for a in appearances
        if a["quest_id"]==qid and a["required_cleared_quest"]!=qid]
  if len(rows)!=1:
   raise ValueError(f"quest {qid} does not have one exact first-unlock row")
  first[qid]=rows[0]
 roots=sorted(qid for qid,a in first.items() if a["required_cleared_quest"]==0)
 if roots!=[ROOT_QUEST]:
  raise ValueError("main story root drift: "+repr(roots))

 successors={}
 for qid,a in first.items():
  req=a["required_cleared_quest"]
  if req==0:continue
  if req not in quests:
   raise ValueError(f"quest {qid} prerequisite outside main story: {req}")
  if req in successors:
   raise ValueError(f"branching main story predecessor {req}")
  successors[req]=qid

 chain=[];current=ROOT_QUEST;seen=set()
 while True:
  if current in seen:raise ValueError("cycle in main story")
  seen.add(current);chain.append(current)
  nxt=successors.get(current)
  if nxt is None:break
  current=nxt
 if len(chain)!=EXPECTED_QUESTS or set(chain)!=set(quests):
  raise ValueError("main story is not one complete 249-node chain")
 if chain[-1]!=FINAL_QUEST or quests[FINAL_QUEST]["tag"]!=FINAL_TAG:
  raise ValueError("main story final node drift")

 battle_ids={qid for qid,q in quests.items() if q["type"]=="Quest"}
 story_ids=set(quests)-battle_ids
 if (len(battle_ids),len(story_ids))!=(EXPECTED_BATTLES,EXPECTED_STORIES):
  raise ValueError("battle/story count drift")

 level_map=quest_level_rows()
 for qid in battle_ids:
  difficulties=level_map.get(qid)
  if difficulties!=[1,2]:
   raise ValueError(f"battle quest {qid} difficulty drift: {difficulties}")

 if first[MISSION_QUEST]["required_cleared_quest"]!=ROOT_QUEST:
  raise ValueError("Quest 2-1 prerequisite drift")
 if chain.index(MISSION_QUEST)!=1:
  raise ValueError("Quest 2-1 is no longer second main-story node")

 return {
  "scope":"p436-build555-main-story-master-contract",
  "build":555,
  "worldIds":list(WORLD_IDS),
  "questCount":len(quests),
  "appearanceRowCount":len(appearances),
  "battleQuestCount":len(battle_ids),
  "storyNodeCount":len(story_ids),
  "rootQuestId":ROOT_QUEST,
  "missionUnlockQuestId":MISSION_QUEST,
  "finalQuestId":FINAL_QUEST,
  "finalTag":FINAL_TAG,
  "linearChain":True,
  "branchingPredecessors":0,
  "missingPredecessors":0,
  "allBattleDifficulties":[1,2],
  "questAssetSha256":sha(ASSETS/"quest.bin"),
  "questAppearanceAssetSha256":sha(ASSETS/"quest_appearance.bin"),
  "questLevelAssetSha256":sha(ASSETS/"quest_level.bin"),
  "chainSha256":hashlib.sha256(
    ",".join(map(str,chain)).encode("ascii")).hexdigest(),
  "earlyChain":[{
    "questId":qid,"tag":quests[qid]["tag"],"type":quests[qid]["type"],
    "firstStageId":first[qid]["stage_id"],
    "requiredClearedQuest":first[qid]["required_cleared_quest"]
  } for qid in chain[:12]]
 }

if __name__=="__main__":
 print(json.dumps(build_contract(),indent=2))
