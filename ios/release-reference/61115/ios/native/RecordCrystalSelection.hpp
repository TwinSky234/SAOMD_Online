#pragma once
#import <Foundation/Foundation.h>
#include "MedalScoutData.hpp"
#include "NativeCallback.hpp"
#include "NativeJSON.hpp"
#include "ScoutRoster.hpp"
#include <functional>

using SAORecordCrystalSelectionReply=std::function<void(void *,bool)>;

namespace saomd {
// RealDriver::getSelectionLotteryItemList uses this result callback at +0x10.
struct RecordCrystalSelectionHTTPClosure {
 void *unused=nullptr,*driver=nullptr;
 SAORecordCrystalSelectionReply completion;
};
static_assert(sizeof(RecordCrystalSelectionHTTPClosure)==48);
static_assert(offsetof(RecordCrystalSelectionHTTPClosure,completion)==16);

inline NSArray<NSDictionary *> *recordCrystalChoices(NSDictionary *quote){
 if(![quote isKindOfClass:NSDictionary.class])return nil;
 const bool weapon=[quote[@"kind"]isEqual:@"weapon"];
 if(!weapon&&![quote[@"kind"]isEqual:@"character"])return nil;
 id choices=quote[@"native_choices"];
 if(![choices isKindOfClass:NSArray.class]||![choices count]||[choices count]>64)return nil;
 NSMutableSet *ids=[NSMutableSet setWithCapacity:[choices count]];
 for(id choice in choices){
  if(![choice isKindOfClass:NSDictionary.class])return nil;
  id identifier=choice[@"master_lottery_item_id"];
  id itemType=choice[@"item_type"];
  id rarity=choice[@"animation_rarity"];
  if(!SAOMedalNumber(identifier,1)||[ids containsObject:identifier]||
     !SAOMedalNumber(choice[@"item_id"],1)||!SAOMedalNumber(rarity,1)||[rarity intValue]>6||
     !SAOMedalNumber(itemType,1)||[itemType intValue]!=(weapon?2:1))return nil;
  [ids addObject:identifier];
 }
 return choices;
}
}

inline std::uint32_t sao_original_record_crystal_selection_banner(const void *callback,std::uintptr_t image) noexcept{
 if(!callback||!image||!NSThread.isMainThread)return 0;
 auto captured=saomd::scoutRead<const void *>(callback,0x18);
 if(!captured||saomd::scoutRead<std::uintptr_t>(captured,0)!=image+0x11be318)return 0;
 auto api=saomd::scoutRead<const void *>(captured,8);
 if(!api||reinterpret_cast<const void *(*)()>(image+0x3fbe0c)()!=api)return 0;
 return saomd::scoutRead<std::uint32_t>(captured,0x10);
}

inline NSDictionary *sao_record_crystal_requested_choice(NSDictionary *quote,const saomd::NativeValueMap &body) noexcept{
 try{
  const auto selected=body.find("master_lottery_item_id");
  if(selected==body.end())return nil;
  const auto tag=selected->second.tag();
  if(tag!=2&&tag!=3)return nil;
  const auto id=saomd::scoutRead<std::uint32_t>(&selected->second,0);
  if(!id||id>INT32_MAX)return nil;
  for(NSDictionary *choice in saomd::recordCrystalChoices(quote))
   if([choice[@"master_lottery_item_id"]isEqual:@(id)])return choice;
 }catch(...){}
 return nil;
}

// False means the caller must fail the original request. True means its
// callback ran, even if the native decoder reported a failed response.
inline bool sao_deliver_original_record_crystal_selection(const void *callback,std::uintptr_t image,NSDictionary *quote) noexcept{
 bool handled=false;
 try{
  const auto banner=sao_original_record_crystal_selection_banner(callback,image);
  if(!banner||![quote[@"banner_id"]isEqual:@(banner)])return false;
  NSArray<NSDictionary *> *choices=saomd::recordCrystalChoices(quote);
  if(!choices)return false;
  auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();
  if(!master)return false;
  auto find=reinterpret_cast<void *(*)(void *,std::uint32_t)>(
   image+([quote[@"kind"]isEqual:@"weapon"]?0xca94:0x554c8));
  NSMutableArray *items=[NSMutableArray arrayWithCapacity:choices.count];
  for(NSDictionary *choice in choices){
   if(!find(master,[choice[@"item_id"]unsignedIntValue]))return false;
   [items addObject:@{@"item_type":choice[@"item_type"],@"item_id":choice[@"item_id"],@"amount":@1,
    @"animation_rarity":choice[@"animation_rarity"],@"slot_skill":@[],@"select_status":@0,
    @"replace_item_amount":@0,@"master_lottery_item_id":choice[@"master_lottery_item_id"],
    @"replace_item_id":@0,@"evolution_character_id":@0}];
  }
  auto response=saomd::nativeJSONMap(@{@"data":@{@"item":items}});
  saomd::NativeCallback original(callback,reinterpret_cast<const void *>(image+0x11be318));
  saomd::RecordCrystalSelectionHTTPClosure closure;
  closure.completion=[&](void *lottery,bool ok){
   if(handled)throw std::runtime_error("Duplicate Record Crystal selection completion");
   handled=true;
   original.invoke<void *,bool>(lottery,ok&&lottery);
  };
  using Parser=void(*)(void *,void *,const saomd::NativeValueMap *,const std::int32_t *);
  const std::int32_t status=200;
  reinterpret_cast<Parser>(image+0x5e8054)(&closure,nullptr,&response.asMap(),&status);
 }catch(...){}
 return handled;
}
