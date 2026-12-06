#include "NativeOwnedSaveData.hpp"
#include "NativeFormationData.hpp"
#import <CommonCrypto/CommonDigest.h>
static NSString *ownerText(std::uint64_t owner){return [NSString stringWithFormat:@"%llu",static_cast<unsigned long long>(owner)];}
static NSDictionary *digest(NSMutableDictionary *body,NSString *key){
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];if(!bytes)return nil;
  unsigned char out[CC_SHA256_DIGEST_LENGTH];CC_SHA256(bytes.bytes,(CC_LONG)bytes.length,out);NSMutableString *sha=[NSMutableString string];
  for(unsigned i=0;i<sizeof(out);++i)[sha appendFormat:@"%02x",out[i]];body[key]=sha;return [body copy];
}
NSDictionary *SAONativeCharacterSaveWitness(const saomd::NativeCharacterSaveState &state){
  NSMutableArray *records=[NSMutableArray array];
  for(const auto &r:state.records){
    NSMutableArray *abilities=[NSMutableArray array],*active=[NSMutableArray array],*passive=[NSMutableArray array],*groups=[NSMutableArray array],*colors=[NSMutableArray array],*slots=[NSMutableArray array],*sorties=[NSMutableArray array],*activeMasters=[NSMutableArray array],*passiveMasters=[NSMutableArray array];
    for(auto n:r.abilities)[abilities addObject:@(n)];for(auto n:r.activeLevels)[active addObject:@(n)];for(auto n:r.passiveStatus)[passive addObject:@(n)];
    for(auto n:r.metadata.evolutionGroups)[groups addObject:@(n)];for(auto n:r.metadata.colors)[colors addObject:@(n)];
    for(auto n:r.activeMasters)[activeMasters addObject:@(n)];for(auto n:r.passiveMasters)[passiveMasters addObject:@(n)];
    for(const auto &s:r.metadata.slots)[slots addObject:@{@"slot":@(s.slot),@"master_slot_skill_id":@(s.master),@"level":@(s.level),@"max_level":@(s.maxLevel)}];
    for(const auto &s:r.metadata.sorties)[sorties addObject:@{@"quest_key":@(s.quest),@"used_count":@(s.used),@"dead_count":@(s.dead),@"limit":@(s.limit)}];
    const auto &d=r.metadata.dungeon;
    [records addObject:@{@"id":@(r.id),@"master_character_id":@(r.master),@"level":@(r.level),@"exp":@(r.exp),@"max_exp":@(r.maxExp),
      @"unlocked_limit_break_node_count":@(r.limitBreak),@"unlocked_ability_release_level":@(r.abilityRelease),@"selected_illustration_number":@(r.illustration),
      @"is_used_restricted_item":@(r.restrictedItem),@"evolution_master_character_id":@(r.evolution),@"selected_color_number":@(r.color),
      @"condition_status_main":@(r.conditionMain),@"condition_status_assist":@(r.conditionAssist),@"native_active_skill_levels":active,@"native_passive_skill_status":passive,
      @"native_ability_values":abilities,@"native_active_skill_master_ids":activeMasters,@"native_passive_skill_master_ids":passiveMasters,
      @"disable_acceleration_skill":@(r.disableAcceleration),@"master_character_evolve_item_group_id":groups,@"selectable_color_number":colors,@"slot_skill":slots,
      @"dungeon_status":@{@"master_event_id":@(d.quest),@"used_count":@(d.used),@"dead_count":@(d.dead),@"limit_sortie_time":@(d.limit)},@"sortie_status":sorties}];
  }
  return digest([@{@"schema":@2,@"scope":@"build609-native-character-save-witness",@"complete_character_export":@NO,@"native_owner":ownerText(state.owner),@"records":records}mutableCopy],@"character_digest");
}
NSDictionary *SAONativeInventoryWitness(std::uint64_t owner,std::int32_t diamonds,const std::vector<saomd::ScoutItemRow> &items){
  if(diamonds<0)return nil;auto ordered=items;std::sort(ordered.begin(),ordered.end(),[](const auto &a,const auto &b){return a.master<b.master;});
  NSMutableArray *rows=[NSMutableArray array];std::uint32_t last=0;
  for(const auto &item:ordered){if(!item.master||item.master>INT32_MAX||item.amount>INT32_MAX||item.master==last)return nil;last=item.master;
    [rows addObject:@{@"master_item_id":@(item.master),@"amount":@(item.amount)}];}
  return digest([@{@"schema":@1,@"scope":@"build609-native-item-wallet-witness",@"native_owner":ownerText(owner),@"diamonds":@(diamonds),@"items":rows}mutableCopy],@"inventory_digest");
}
extern "C" NSDictionary *sao_read_original_character_save_witness(std::uintptr_t image) noexcept{
  if(!image||!NSThread.isMainThread)return nil;
  try{auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();return SAONativeCharacterSaveWitness(saomd::readNativeCharacterSave(api,
    reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74),
    reinterpret_cast<saomd::ScoutMasterGetter>(image+0x36148),reinterpret_cast<saomd::NativeFlagGetter>(image+0x9494),
    reinterpret_cast<saomd::NativeActiveSkillMasters>(image+0x230f74),reinterpret_cast<saomd::NativePassiveSkillMasters>(image+0x231608)));}catch(...){return nil;}
}
extern "C" NSDictionary *sao_read_original_inventory_witness(std::uintptr_t image) noexcept{
  if(!image||!NSThread.isMainThread)return nil;
  try{auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)return nil;
    auto owner=saomd::scoutRead<std::uint64_t>(api,0x80);
    auto items=saomd::readScoutItems(api,reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74),true);
    if(owner!=saomd::scoutRead<std::uint64_t>(api,0x80)||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)return nil;
    return SAONativeInventoryWitness(owner,saomd::scoutRead<std::int32_t>(api,0x620),items);
  }catch(...){return nil;}
}

NSDictionary *SAONativeTutorialWitness(std::uint64_t owner,const std::vector<saomd::NativeTutorialRow> &records){
 if(records.size()>4096)return nil;NSMutableArray *rows=[NSMutableArray array];std::uint64_t previous=0;bool first=true;
 for(const auto &r:records){if(!first&&r.type<=previous)return nil;first=false;previous=r.type;
  [rows addObject:@{@"tutorial_type":@(r.type),@"tutorial_version":@(r.version),@"step":@(r.step),@"clear_state":@(r.cleared)}];}
 return digest([@{@"schema":@1,@"scope":@"build609-native-tutorial-cache-witness",@"complete_progress_export":@NO,@"native_owner":ownerText(owner),@"records":rows}mutableCopy],@"tutorial_digest");
}
extern "C" NSDictionary *sao_read_original_tutorial_witness(std::uintptr_t image) noexcept{
 if(!image||!NSThread.isMainThread)return nil;
 try{
  // Observe the existing singleton directly; never instantiate/clear tutorial state.
  auto manager=saomd::scoutRead<const void *>(reinterpret_cast<void *>(image),0x139d758);
  if(!manager)return nil;
  auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)return nil;
  auto owner=saomd::scoutRead<std::uint64_t>(api,0x80);auto rows=saomd::readNativeTutorialProgress(manager);
  if(manager!=saomd::scoutRead<const void *>(reinterpret_cast<void *>(image),0x139d758)||owner!=saomd::scoutRead<std::uint64_t>(api,0x80))return nil;
  return SAONativeTutorialWitness(owner,rows);
 }catch(...){return nil;}
}

NSDictionary *SAONativeQuestWitness(const saomd::NativeQuestProgress &state){
 if(state.groups.size()>4096)return nil;NSMutableArray *groups=[NSMutableArray array];std::string previous;std::size_t total=0;
 for(const auto &g:state.groups){
  if(!saomd::nativeQuestCacheKey(g.key)||(!previous.empty()&&g.key<=previous))return nil;previous=g.key;
  NSMutableArray *records=[NSMutableArray array];std::unordered_set<std::uint64_t> ids;
  for(const auto &r:g.records){
   if(++total>50000||!r.key||!ids.insert((std::uint64_t(r.key)<<8)|r.level).second||r.objectives.size()>256)return nil;
   int last=-1;for(auto o:r.objectives){if(o.id<=last)return nil;last=o.id;}
   NSMutableArray *objectives=[NSMutableArray array];
   for(auto o:r.objectives)[objectives addObject:@{@"id":@(o.id),@"cleared":@(o.cleared)}];
   [records addObject:@{@"quest_key":@(r.key),@"level":@(r.level),@"clear_rank":@(r.rank),@"playable":@(r.playable),
    @"play_count":@(r.plays),@"clear_count":@(r.clears),@"play_count_in_day":@(r.dailyPlays),@"campaign_id":@(r.campaign),
    @"remaining_time":@(r.remaining),@"opened_at":[NSString stringWithFormat:@"%lld",static_cast<long long>(r.opened)],
    @"closed_at":[NSString stringWithFormat:@"%lld",static_cast<long long>(r.closed)],@"objectives":objectives}];
  }
  [groups addObject:@{@"cache_key":[NSString stringWithUTF8String:g.key.c_str()],@"records":records}];
 }
 return digest([@{@"schema":@1,@"scope":@"build609-native-quest-cache-witness",@"complete_progress_export":@NO,
  @"native_owner":ownerText(state.owner),@"groups":groups}mutableCopy],@"quest_digest");
}
extern "C" NSDictionary *sao_read_original_quest_witness(std::uintptr_t image) noexcept{
 if(!image||!NSThread.isMainThread)return nil;
 try{auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();return SAONativeQuestWitness(saomd::readNativeQuestProgress(api));}catch(...){return nil;}
}

NSDictionary *SAONativeTitleWitness(std::uint64_t owner,const std::vector<saomd::NativeTitleRow> &titles){
 NSMutableArray *rows=[NSMutableArray array];for(const auto &t:titles){NSMutableArray *parties=[NSMutableArray array];for(auto id:t.parties)[parties addObject:@(id)];
  [rows addObject:@{@"id":@(t.id),@"master_title_id":@(t.master),@"slot_id":@(t.slot),@"received_time":@(t.received),@"party_ids":parties}];}
 return digest([@{@"schema":@1,@"scope":@"build609-native-title-witness",@"native_owner":ownerText(owner),@"records":rows}mutableCopy],@"title_digest");
}
extern "C" NSDictionary *sao_read_original_claim_witness(std::uintptr_t image) noexcept {
 if(!image||!NSThread.isMainThread)return nil;
 try{auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)return nil;
  auto inventory=sao_read_original_inventory_witness(image),formation=sao_read_original_formation_witness(image);
  if(!inventory||!formation||![inventory[@"native_owner"]isEqual:formation[@"native_owner"]])return nil;
  auto titles=saomd::readNativeTitles(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c));
  auto normal=saomd::readNativeMissionStatuses(api,false),daily=saomd::readNativeMissionStatuses(api,true);
  NSMutableArray *normalRows=[NSMutableArray array],*dailyRows=[NSMutableArray array];
  for(auto r:normal)[normalRows addObject:@{@"id":@(r.id),@"status":@(r.status)}];for(auto r:daily)[dailyRows addObject:@{@"id":@(r.id),@"status":@(r.status)}];
  auto owner=saomd::scoutRead<std::uint64_t>(api,0x80);auto giftCount=saomd::scoutRead<std::int32_t>(api,0x624);
  if(giftCount<0||![ownerText(owner)isEqual:inventory[@"native_owner"]])return nil;
  return @{@"native_owner":inventory[@"native_owner"],@"formation_digest":formation[@"formation_digest"],@"wallet":inventory[@"diamonds"],@"items":inventory[@"items"],
   @"titles":SAONativeTitleWitness(owner,titles)[@"records"],@"normal_missions":normalRows,@"daily_missions":dailyRows,@"gift_count":@(giftCount)};
 }catch(...){return nil;}
}
