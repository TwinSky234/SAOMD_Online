"""Exact build555 registered main-story master contract.

Reads the original quest/quest_appearance/quest_level FlatBuffers from the
repository. No database, device, APK, save, wallet, ownership or Scout write.

P4.36 intentionally supports ONLY the original SAO/ALO/GGO main-story chain
(worlds 1001/1002/1003), not event/ranking worlds.
"""
from __future__ import annotations
import hashlib,json
from pathlib import Path
from fb.fb import Data,loadSchema,tojson

ROOT=Path(__file__).resolve().parents[1]
ASSETS=ROOT/"split_InstallTimeAssetPack"/"assets"
SCHEMAS=ROOT/"fb"
WORLD_IDS=(1001,1002,1003)
ROOT_QUEST=1001001
MISSION_QUEST=1002001
FINAL_QUEST=1044004
FINAL_TAG="Story 14-4"
EXPECTED_QUESTS=249
EXPECTED_APPEARANCE_ROWS=498
EXPECTED_BATTLES=137
EXPECTED_STORIES=112

def sha(path:Path)->str:
 return hashlib.sha256(path.read_bytes()).hexdigest()

def decode(name:str):
 path=ASSETS/(name+".bin")
 schema=loadSchema(str(SCHEMAS/(name+".schema")))
 return tojson(Data(path.read_bytes(),"xxtea",schema=schema).getRoot())

def build_contract():
 quests_raw=decode("quest")
 appearance_raw=decode("quest_appearance")
 levels_raw=decode("quest_level")
 quests={
  int(q["quest_id"]):q for q in quests_raw["items"]
  if int(q["world_id"]) in WORLD_IDS
 }
 if len(quests)!=EXPECTED_QUESTS:
  raise ValueError(f"main story quest count drift: {len(quests)}")
 if any(q.get("type") not in ("Quest","Story") for q in quests.values()):
  raise ValueError("main story contains unexpected quest type")

 appearances=[
  {"stage_id":int(a["stage_id"]),"quest_id":int(a["quest_id"]),
   "required_cleared_quest":int(a.get("required_cleared_quest") or 0)}
  for a in appearance_raw["items"] if int(a["quest_id"]) in quests
 ]
 if len(appearances)!=EXPECTED_APPEARANCE_ROWS:
  raise ValueError(f"main story appearance row count drift: {len(appearances)}")
 if len({a["stage_id"] for a in appearances})!=len(appearances):
  raise ValueError("duplicate main story stage id")

 first={}
 for qid in quests:
  rows=[a for a in appearances if a["quest_id"]==qid and a["required_cleared_quest"]!=qid]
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
 if chain[-1]!=FINAL_QUEST or quests[FINAL_QUEST].get("tag")!=FINAL_TAG:
  raise ValueError("main story final node drift")

 battle_ids={qid for qid,q in quests.items() if q["type"]=="Quest"}
 story_ids=set(quests)-battle_ids
 if (len(battle_ids),len(story_ids))!=(EXPECTED_BATTLES,EXPECTED_STORIES):
  raise ValueError("battle/story count drift")

 level_map={int(row["quest_id"]):row for row in levels_raw["items"]}
 for qid in battle_ids:
  row=level_map.get(qid)
  if row is None:raise ValueError(f"battle quest {qid} missing quest_level")
  difficulties=sorted(int(x["difficulty"]) for x in row["levels"])
  if difficulties!=[1,2]:
   raise ValueError(f"battle quest {qid} difficulty drift: {difficulties}")

 if first[MISSION_QUEST]["required_cleared_quest"]!=ROOT_QUEST:
  raise ValueError("Quest 2-1 prerequisite drift")
 mission_index=chain.index(MISSION_QUEST)
 if mission_index!=1:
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
  "earlyChain":[
    {"questId":qid,"tag":quests[qid].get("tag"),
     "type":quests[qid].get("type"),
     "firstStageId":first[qid]["stage_id"],
     "requiredClearedQuest":first[qid]["required_cleared_quest"]}
    for qid in chain[:12]
  ]
 }

if __name__=="__main__":
 print(json.dumps(build_contract(),indent=2))
