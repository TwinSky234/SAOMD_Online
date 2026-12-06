#include "../native/NativeOwnedSaveData.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool b){if(!b)std::abort();++checks;}
int main(){@autoreleasepool{
 saomd::NativeCharacterSaveRecord row;row.id=41;row.master=35001;row.level=80;row.exp=1234;row.maxExp=5000;row.limitBreak=2;row.abilityRelease=3;
 row.passiveStatus[0]=UINT32_MAX;row.metadata.colors={0};row.metadata.slots={{1,70001,4,6}};row.metadata.evolutionGroups={11,12};row.metadata.dungeon={123,4,1,900};
 row.activeMasters={312011,322011,341011};row.passiveMasters={2101015,32305,50000302};row.disableAcceleration=true;
 saomd::NativeCharacterSaveState state{UINT64_MAX,{row}};auto witness=SAONativeCharacterSaveWitness(state);NSDictionary *record=witness[@"records"][0];
 require([witness[@"native_owner"]isEqual:@"18446744073709551615"]&&[record[@"exp"]isEqual:@1234]&&[record[@"unlocked_limit_break_node_count"]isEqual:@2]);
 require([record[@"native_passive_skill_status"][0]unsignedLongLongValue]==UINT32_MAX&&[record[@"slot_skill"][0][@"max_level"]isEqual:@6]);
 require([record[@"selectable_color_number"]isEqual:@[@0]]&&[record[@"dungeon_status"][@"limit_sortie_time"]isEqual:@900]);
 require([record[@"native_active_skill_master_ids"]isEqual:@[@312011,@322011,@341011]]&&[record[@"native_passive_skill_master_ids"][2]isEqual:@50000302]&&[record[@"disable_acceleration_skill"]isEqual:@YES]);
 require([SAONativeCharacterSaveWitness(state)[@"character_digest"]isEqual:witness[@"character_digest"]]);state.records[0].exp++;
 require(![SAONativeCharacterSaveWitness(state)[@"character_digest"]isEqual:witness[@"character_digest"]]);
 auto inventory=SAONativeInventoryWitness(UINT64_MAX,17,{{2003,0},{1001,50}});
 require([inventory[@"diamonds"]isEqual:@17]&&[inventory[@"items"][0][@"master_item_id"]isEqual:@1001]&&[inventory[@"items"][1][@"amount"]isEqual:@0]);
 require(!SAONativeInventoryWitness(77,-1,{}));require(!SAONativeInventoryWitness(77,0,{{2003,0},{2003,1}}));
 require(!SAONativeInventoryWitness(77,0,{{0,1}}));require(![SAONativeInventoryWitness(UINT64_MAX,18,{{2003,0},{1001,50}})[@"inventory_digest"]isEqual:inventory[@"inventory_digest"]]);
 auto tutorials=SAONativeTutorialWitness(UINT64_MAX,{{3,1,4,true},{7,2,8,false}});
 require([tutorials[@"native_owner"]isEqual:@"18446744073709551615"]&&[tutorials[@"records"][1][@"clear_state"]isEqual:@NO]);
 require([SAONativeTutorialWitness(77,{})[@"records"]count]==0);
 require(!SAONativeTutorialWitness(77,{{7,0,0,false},{3,0,0,true}}));
 require(!SAONativeTutorialWitness(77,{{3,0,0,false},{3,1,1,true}}));
 require([SAONativeTutorialWitness(77,{{UINT32_MAX,UINT32_MAX,UINT32_MAX,false}})[@"records"][0][@"step"]unsignedLongLongValue]==UINT32_MAX);
 require(![tutorials[@"tutorial_digest"]isEqual:SAONativeTutorialWitness(UINT64_MAX,{{3,1,4,true},{7,2,8,true}})[@"tutorial_digest"]]);
 saomd::NativeQuestRecord quest{};quest.key=7;quest.level=1;quest.playable=true;quest.plays=3;quest.clears=2;quest.objectives={{1,true},{2,false},{3,true}};
 quest.opened=INT64_MIN;quest.closed=INT64_MAX;saomd::NativeQuestProgress progress{UINT64_MAX,{{"1_1_1",{quest}}}};
 auto quests=SAONativeQuestWitness(progress);NSDictionary *savedQuest=quests[@"groups"][0][@"records"][0];
 require([quests[@"native_owner"]isEqual:@"18446744073709551615"]&&[quests[@"complete_progress_export"]isEqual:@NO]);
 require([savedQuest[@"objectives"][1][@"cleared"]isEqual:@NO]&&[savedQuest[@"clear_count"]isEqual:@2]);
 require([savedQuest[@"opened_at"]isEqual:@"-9223372036854775808"]&&[savedQuest[@"closed_at"]isEqual:@"9223372036854775807"]);
 progress.groups[0].records[0].clears++;require(![quests[@"quest_digest"]isEqual:SAONativeQuestWitness(progress)[@"quest_digest"]]);
 progress.groups[0].key="bad";require(!SAONativeQuestWitness(progress));progress.groups[0].key="1_1_1";
 progress.groups[0].records.push_back(quest);require(!SAONativeQuestWitness(progress));progress.groups[0].records.pop_back();
 progress.groups[0].records[0].objectives={{1,true},{1,false}};require(!SAONativeQuestWitness(progress));
 printf("PASS: %u native character metadata serialization, 64-bit ownership, wallet and zero-item preservation assertions.\n",checks);
}return 0;}
