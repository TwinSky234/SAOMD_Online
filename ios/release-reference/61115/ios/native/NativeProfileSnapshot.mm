#include "NativeProfileSnapshot.hpp"
#include "NativeJSON.hpp"
#include "NativeAppDefaults.hpp"
#include "NativeOwnedSaveData.hpp"
#include "NativeUserInfoData.hpp"
#include "NativeEquipmentData.hpp"
#include "NativeFormationData.hpp"
#include "QuestRankData.hpp"
#include "NativeTitles.hpp"
#include "PhotonOwnership.hpp"
#include "PhotonRuntime.h"
#include "OwnedCheckpointData.hpp"
#import "../backend/SAOProfileResumeCheckpoint.h"
namespace {
void require(bool value){if(!value)throw std::invalid_argument("Native roster checkpoint unavailable");}
NSDictionary *partyPayload(const saomd::NativeFormationRow &party){
 NSMutableArray *slots=[NSMutableArray arrayWithCapacity:3];
 for(unsigned i=0;i<3;++i)[slots addObject:@{@"slot_id":@(i+1),@"character_id":@(party.characters[i]),@"assist_character_id":@(party.assists[i])}];
 return @{@"party_id":@(party.id),@"info":slots};
}
}
NSURL *SAOProfileStateURL(NSString *name){
 NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject.URLByResolvingSymlinksInPath;
 return [[support URLByAppendingPathComponent:@"SAOMDOnline"]URLByAppendingPathComponent:name];
}
NSDictionary *SAONativeProfileSnapshot(std::uintptr_t image,const void *api,NSDictionary *preferences){
 require(image&&api&&NSThread.isMainThread&&preferences);
 auto number=reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74);
 auto unsignedNumber=reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c);
 auto roster=saomd::readScoutRoster(api,unsignedNumber,number);
 auto user=saomd::readNativeUserInfo(api,number);
 auto formation=saomd::readNativeFormations(api,roster);
 std::array<std::uint32_t,6> savedFloorSlots{};
 const auto castle=sao_saved_floor_formation(api,savedFloorSlots.data());
 std::optional<saomd::NativeFormationRow> extraParty;
 if(castle==0)extraParty=saomd::readNativeExtraFormation(api,formation,roster,saomd::shadowyCastlePartyId);
 if(castle>0)extraParty=saomd::NativeFormationRow{saomd::shadowyCastlePartyId,
  {savedFloorSlots[0],savedFloorSlots[1],savedFloorSlots[2]},
  {savedFloorSlots[3],savedFloorSlots[4],savedFloorSlots[5]}};
 auto gear=saomd::readNativeEquipment(api,roster);
 auto characters=saomd::readNativeCharacterSave(api,unsignedNumber,number,
  reinterpret_cast<saomd::ScoutMasterGetter>(image+0x36148),reinterpret_cast<saomd::NativeFlagGetter>(image+0x9494),
  reinterpret_cast<saomd::NativeActiveSkillMasters>(image+0x230f74),reinterpret_cast<saomd::NativePassiveSkillMasters>(image+0x231608));
 id selected=preferences[@"OfflinePartyId"];
 require([selected isKindOfClass:NSNumber.class]&&[selected unsignedIntValue]==formation.selected);
 NSMutableDictionary *info=[SAONativeUserInfoWitness(user)mutableCopy];require(info!=nil);
 for(NSString *key in @[@"schema",@"scope",@"complete_account_export",@"native_owner",@"user_info_digest"])[info removeObjectForKey:key];
 info[@"id"]=@(user.owner);info[@"guild_id"]=@(user.guild);
 NSMutableArray *parties=[NSMutableArray array],*rows=[NSMutableArray array],*equipment=[NSMutableArray array],*items=[NSMutableArray array],*titles=[NSMutableArray array],*locks=[NSMutableArray array];
 for(const auto &party:formation.formations)[parties addObject:partyPayload(party)];
 NSArray *extra=extraParty?@[partyPayload(*extraParty)]:@[];
 NSArray *saved=SAONativeCharacterSaveWitness(characters)[@"records"];require(saved.count==characters.records.size());
 for(NSDictionary *character in saved){NSMutableDictionary *row=[character mutableCopy];row[@"user_id"]=@(user.owner);
  NSMutableArray *active=[NSMutableArray array],*passive=[NSMutableArray array];
  NSArray *a=row[@"native_active_skill_master_ids"],*p=row[@"native_passive_skill_master_ids"];
  for(NSUInteger i=0;i<a.count;++i)[active addObject:@{@"master_active_skill_id":a[i],@"level":row[@"native_active_skill_levels"][i],@"disable_acceleration_skill":row[@"disable_acceleration_skill"]}];
  for(NSUInteger i=0;i<p.count;++i)[passive addObject:@{@"master_passive_skill_id":p[i],@"status":row[@"native_passive_skill_status"][i]}];
  row[@"active_skill"]=active;row[@"passive_skill"]=passive;
  bool found=false;for(const auto &assignment:gear.assignments)if(assignment.character==[row[@"id"]unsignedIntValue]){NSMutableArray *content=[NSMutableArray array];for(unsigned i=0;i<3;++i)[content addObject:@{@"slot_id":@(i+1),@"equipment_id":@(assignment.equipment[i])}];row[@"content"]=content;found=true;}
  require(found);[rows addObject:row];}
 for(const auto &row:gear.records)[equipment addObject:@{@"id":@(row.id),@"master_equipment_id":@(row.master),@"level":@(row.level),@"favorite":@(row.favorite)}];
 for(const auto &row:saomd::readScoutItems(api,number,true))[items addObject:@{@"master_item_id":@(row.master),@"amount":@(row.amount)}];
 for(const auto &row:saomd::readNativeTitles(api,unsignedNumber)){NSMutableArray *ids=[NSMutableArray array];for(auto id:row.parties)[ids addObject:@(id)];
  [titles addObject:@{@"id":@(row.id),@"master_title_id":@(row.master),@"received_time":@(row.received),@"slot_id":@(row.slot),@"party_ids":ids}];}
 for(NSString *key in preferences)if([key hasPrefix:@"function_lock_"]&&[preferences[key]boolValue]){
  NSString *suffix=[key substringFromIndex:14];NSScanner *scanner=[NSScanner scannerWithString:suffix];long long id=0;
  require([scanner scanLongLong:&id]&&scanner.isAtEnd&&id>0&&id<=UINT32_MAX);[locks addObject:@(id)];}
 [locks sortUsingSelector:@selector(compare:)];
 auto wallet=saomd::scoutRead<std::int32_t>(api,0x620);require(wallet>=0);
 return @{@"payload":@{@"user":@{@"info":info,@"data":@{}},@"character":rows,@"party":parties,@"extra_party":extra,@"equipment":equipment,@"item":items,@"title":titles,@"function_lock":locks},
  @"wallet":@(wallet),@"preferences":preferences,@"formation":SAONativeFormationWitness(formation)};
}
bool SAOLinkPrivateProfileEquipment(const saomd::StartupUserAllView &data){try{
 std::unordered_map<std::uint32_t,void *> gear;
 for(auto at=data.equipment[0];at<data.equipment[1];at+=8){auto object=saomd::scoutRead<void *>(reinterpret_cast<void *>(at),0);
  if(!object||!gear.emplace(saomd::scoutRead<std::uint32_t>(object,8),object).second)return false;}
 for(auto at=data.characters[0];at<data.characters[1];at+=8){auto object=saomd::scoutRead<void *>(reinterpret_cast<void *>(at),0);
  if(!object)return false;
  auto ids=saomd::characterRecords(object,0x300,4),pointers=saomd::characterRecords(object,0x318,8);if(ids.size()!=3||pointers.size()!=3)return false;
  for(unsigned i=0;i<3;++i){auto id=saomd::scoutRead<std::uint32_t>(reinterpret_cast<void *>(ids[i]),0);if(id&&!gear.count(id))return false;
   void *resolved=id?gear.at(id):nullptr;std::memcpy(reinterpret_cast<void *>(pointers[i]),&resolved,8);}
 }
 return true;
 }catch(...){return false;}}
bool SAORestorePrivateZeroItems(std::uintptr_t image,const saomd::StartupUserAllView &data,NSDictionary *payload){try{
 std::unordered_map<std::uint32_t,std::int32_t> expected;
 for(NSDictionary *row in payload[@"item"]){auto id=[row[@"master_item_id"]unsignedIntValue];auto n=[row[@"amount"]longLongValue];
  if(!id||id>INT32_MAX||n<0||n>INT32_MAX||!expected.emplace(id,(std::int32_t)n).second)return false;}
 if(data.items[1]<data.items[0]||(data.items[1]-data.items[0])/8!=expected.size())return false;
 std::unordered_set<std::uint32_t> seen;
 for(auto at=data.items[0];at<data.items[1];at+=8){auto object=saomd::scoutRead<unsigned char *>(reinterpret_cast<void *>(at),0);if(!object)return false;
  auto id=saomd::scoutRead<std::uint32_t>(object,0);if(!expected.count(id)||!seen.insert(id).second)return false;
  auto amount=reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74)(object+8);
  if(!expected.at(id)){if(amount!=1)return false;reinterpret_cast<void(*)(void *,std::int32_t)>(image+0x28680)(object+8,0);}
  else if(amount!=expected.at(id))return false;
 }
 return true;
 }catch(...){return false;}}
bool SAORestorePrivateProfileCells(std::uintptr_t image,const saomd::StartupUserAllView &data,NSDictionary *payload){
 // Only NEW objects returned by5a5d14 are allowed here. The caller proves
 // empty GameApi and separation before this function; never pass live models.
 try{
  auto b=data.characters[0],e=data.characters[1];if(e<b||(e-b)%8||(e-b)/8!=[payload[@"character"]count])return false;
  for(auto at=b;at<e;at+=8){auto object=saomd::scoutRead<unsigned char *>(reinterpret_cast<void *>(at),0);if(!object)return false;
   auto characterId=saomd::scoutRead<std::uint32_t>(object,0x10);NSDictionary *row=nil;
   for(NSDictionary *candidate in payload[@"character"])if([candidate[@"id"]unsignedIntValue]==characterId)row=candidate;
   if(!row)return false;
   for(NSArray *spec in @[@[@"native_ability_values",@10],@[@"native_active_skill_levels",@3],@[@"native_passive_skill_status",@3]]){
    NSArray *values=row[spec[0]];if(values.count!=[spec[1]unsignedIntegerValue])return false;
    for(NSUInteger i=0;i<values.count;++i){id n=values[i];if(![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID())return false;
     if([spec[0]isEqual:@"native_ability_values"]){if([n longLongValue]<INT32_MIN||[n longLongValue]>INT32_MAX)return false;
      reinterpret_cast<void(*)(void *,std::int32_t)>(image+0x28680)(object+0xc8+i*40,[n intValue]);}
     else {if([n longLongValue]<0||[n unsignedLongLongValue]>UINT32_MAX)return false;
      bool active=[spec[0]isEqual:@"native_active_skill_levels"];
      reinterpret_cast<void(*)(void *,std::uint32_t)>(image+(active?0xb9a0:0x2b754))(object+(active?0x330:0x3a8)+i*40,[n unsignedIntValue]);}
    }
   }
   for(auto offset:{0x2306cc,0x2307b4,0x230a60})reinterpret_cast<void(*)(void *)>(image+offset)(object);
  }
  return true;
 }catch(...){return false;}
}
NSDictionary *SAORuntimeOwnedProfile(NSDictionary *server,NSDictionary *snapshot){
 NSDictionary *info=snapshot[@"payload"][@"user"][@"info"];if(!info)return nil;
 NSMutableDictionary *profile=[server mutableCopy],*player=[server[@"player"]mutableCopy];
 player[@"display_name"]=info[@"name"];player[@"rank"]=info[@"rank"];player[@"rank_exp"]=info[@"rank_point"];player[@"diamonds"]=snapshot[@"wallet"];
 NSMutableArray *inventory=[NSMutableArray array];
 for(NSDictionary *row in server[@"inventory"]){NSMutableDictionary *next=[row mutableCopy];NSDictionary *native=nil;
  for(NSDictionary *r in snapshot[@"payload"][@"character"])if([r[@"master_character_id"]isEqual:row[@"character_id"]])native=r;
  if(!native)return nil;next[@"level"]=native[@"level"];[inventory addObject:next];}
 if(inventory.count!=[snapshot[@"payload"][@"character"]count])return nil;
 profile[@"player"]=player;profile[@"inventory"]=inventory;return profile;
}
BOOL SAOSaveLiveProfileCheckpoint(std::uintptr_t image,NSDictionary *binding,NSDictionary *owner,NSString *enrollment){@try{try{
 if(!binding||!owner||!enrollment)return NO;
 auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
 return SAOCommitReadbackProfileCheckpoint(SAONativeProfileSnapshot(image,api,SAONativeAppDefaults(image)),binding,owner,enrollment);
 }catch(...){return NO;}}@catch(NSException *e){return NO;}}
BOOL SAOCommitReadbackProfileCheckpoint(NSDictionary *snapshot,NSDictionary *binding,NSDictionary *owner,NSString *enrollment,unsigned *step){@try{try{
 NSDictionary *prepared=SAOPrepareOwnedCheckpoint(snapshot,binding,owner,step);if(!prepared||!enrollment.length)return NO;
 auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
 if(step)*step=968;
 if(![journal writeSnapshot:prepared owner:owner enrollment:enrollment error:nil])return NO;
 if(step)*step=969;
 if(![[journal readOwner:owner enrollment:enrollment error:nil]isEqual:prepared])return NO;
 if(step)*step=0;return YES;
 }catch(...){return NO;}}@catch(NSException *e){return NO;}}
