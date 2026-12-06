"""Export condition-free event eligibility from the four pinned original masters.

This never unlocks a quest or overrides native admission. The directory uses a
one-based index; original iOS requests/models use the master difficulty byte
(live quest4202021 sends2, corresponding to directory index1).
No game binary/resource bytes or player data are written to the source header.
"""
import argparse,collections,hashlib,json,zipfile
from pathlib import Path
from p436_story_master_contract import FB
HASHES={'quest':'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b','quest_level':'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc','quest_condition':'184cc944401c825b98648190804634456c37bc99ef325a45b0fe34464f90b409','event_quest_2':'8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4'}
def build(ipa):
    tables={}
    with zipfile.ZipFile(ipa)as z:
        for name,digest in HASHES.items():
            data=z.read('Payload/QAGL.app/en/data/'+name+'.bin')
            assert hashlib.sha256(data).hexdigest()==digest,name
            tables[name]=FB(data)
    levels={};f=tables['quest_level']
    for t in f.table_vector(f.root(),0):
        q=f.scalar_u32(t,0);assert q not in levels
        levels[q]=[(f.scalar_u8(l,1),f.scalar_u32(l,8))for l in f.table_vector(t,1)]
    conditions={};f=tables['quest_condition']
    for t in f.table_vector(f.root(),0):
        q=f.scalar_u32(t,0);assert q not in conditions
        conditions[q]=[f.scalar_u8(c,1)for c in f.table_vector(t,1)]
    events=collections.defaultdict(set);f=tables['event_quest_2']
    for t in f.table_vector(f.root(),0):
        event=f.scalar_u32(t,0)
        for q in f.table_vector(t,1):
            assert f.scalar_u32(q,1)==event
            events[f.scalar_u32(q,0)].add(event)
    approved=[];seen=set();f=tables['quest']
    for t in f.table_vector(f.root(),0):
        q=f.scalar_u32(t,3);assert q not in seen;seen.add(q);ls=levels.get(q,[])
        if len(events[q])!=1 or conditions.get(q,[]) or not ls:
            continue
        event=next(iter(events[q]))
        mode=f.scalar_u8(t,5)
        # QuestBoardPeriodTopLayer includes native difficulty 2 and 3 rows
        # for the weekday enhancement events (including the mode-5 rows).
        weekday=40010101<=event<=40010701 and (event-40010101)%100==0
        board_enhancement=weekday and mode==5 and all(d in (2,3) for d,_ in ls)
        if (mode==3 or board_enhancement) and len({d for d,_ in ls})==len(ls) and all(0<d<256 and stage>0 for d,stage in ls):
            assert len(ls)==1, "Export each original difficulty explicitly before enabling multi-level create"
            approved.append((q,len(ls),ls[0][0],event))
    return sorted(approved)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('ipa',type=Path);p.add_argument('--header',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
    rows=build(a.ipa)
    header='#pragma once\n#include <cstdint>\n#include <algorithm>\n#include <iterator>\nnamespace saomd {\n// Generated from original build609 masters; excludes every entry-condition quest.\nstruct CoopFreeLevel {std::uint32_t quest;std::uint8_t levels,masterDifficulty;std::uint32_t event;};\ninline constexpr CoopFreeLevel CoopFreeLevels[]={\n'
    header+=''.join(' {%d,%d,%d,%d},\n'%row for row in rows)
    header+='};\ninline bool conditionFreeCoopQuest(std::uint32_t quest,std::uint8_t nativeLevel){\n auto first=std::begin(CoopFreeLevels),last=std::end(CoopFreeLevels);\n auto row=std::lower_bound(first,last,quest,[](const auto &a,std::uint32_t b){return a.quest<b;});\n return row!=last&&row->quest==quest&&nativeLevel>0&&nativeLevel<=row->levels;\n}\ninline std::uint8_t conditionFreeCoopDifficulty(std::uint32_t quest,std::uint8_t nativeLevel){\n auto first=std::begin(CoopFreeLevels),last=std::end(CoopFreeLevels);\n auto row=std::lower_bound(first,last,quest,[](const auto &a,std::uint32_t b){return a.quest<b;});\n return row!=last&&row->quest==quest&&nativeLevel==1&&row->levels==1?row->masterDifficulty:0;\n}\ninline std::uint32_t conditionFreeCoopEvent(std::uint32_t quest){\n auto first=std::begin(CoopFreeLevels),last=std::end(CoopFreeLevels);\n auto row=std::lower_bound(first,last,quest,[](const auto &a,std::uint32_t b){return a.quest<b;});\n return row!=last&&row->quest==quest?row->event:0;\n}\n}\n'
    header=header.replace('// Generated from original build609 masters; excludes every entry-condition quest.','// Generated from original build609 masters; excludes every entry-condition quest.\n// Directory/Android uses a one-based level index. The iOS request and model\n// carry the original master difficulty byte (confirmed by the live request).')
    header=header.rsplit('\n}\n',1)[0]+'''
inline std::uint8_t originalCoopDifficulty(std::uint32_t quest,std::uint8_t nativeDifficulty){
 auto expected=conditionFreeCoopDifficulty(quest,1);
 return expected&&nativeDifficulty==expected?expected:0;
}
inline std::uint8_t directoryCoopLevel(std::uint32_t quest,std::uint8_t nativeDifficulty){
 return originalCoopDifficulty(quest,nativeDifficulty)?1:0;
}
inline std::uint8_t originalCoopLevelFromDirectory(std::uint32_t quest,std::uint8_t level,std::uint8_t difficulty){
 auto expected=conditionFreeCoopDifficulty(quest,level);
 return expected&&difficulty==expected?expected:0;
}
}
'''
    a.header.write_text(header,encoding='utf8')
    report=dict(sources=HASHES,quests=len(rows),all_original_entry_conditions_excluded=True,directory_level_is_one_based_index=True,ios_native_level_is_master_difficulty=True,
        header_sha256=hashlib.sha256(header.encode()).hexdigest(),original_UI_or_admission_overridden=False,game_binary_bytes_exported=False,player_data_accessed=False)
    a.report.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
