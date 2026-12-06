#include "CoopSearchService.hpp"
#include "NativeJSON.hpp"
#include "NativeFormationData.hpp"
#include "CoopFreeCatalog.hpp"
#import "../backend/SAOCoopContract.h"
#include <memory>
namespace {
class SearchAction {
 saomd::CoopSearchDelivery callback_;SAOBackendClient *__strong client_;NSDictionary *__strong owner_,*formation_;
 BOOL(^__strong current_)(void);std::uintptr_t image_;const void *api_;std::uint64_t uid_;saomd::CoopSearchSelection selection_;
public:
 SearchAction(SAOBackendClient *client,const void *container,std::uintptr_t image,const saomd::CoopSearchSelection &selection,BOOL(^current)(void)):
  callback_(container,reinterpret_cast<void *>(image+0x11b9cc8)),client_(client),current_([current copy]),image_(image),selection_(selection){
  owner_=[[client existingPublicOwner:nil]copy];auto callable=saomd::scoutRead<const void *>(container,24);api_=saomd::scoutRead<const void *>(callable,8);
  if(!owner_||!api_||!current_()||reinterpret_cast<void*(*)()>(image+0x3fbe0c)()!=api_)throw std::invalid_argument("Search owner unavailable");
  uid_=saomd::scoutRead<std::uint64_t>(api_,0x80);formation_=[sao_read_original_formation_witness(image)copy];
  if(uid_<100000000||uid_>INT32_MAX||!formation_)throw std::invalid_argument("Search native profile not hydrated");
 }
 bool current(){return NSThread.isMainThread&&current_()&&[[client_ existingPublicOwner:nil]isEqual:owner_]&&
  reinterpret_cast<void*(*)()>(image_+0x3fbe0c)()==api_&&saomd::scoutRead<std::uint64_t>(api_,0x80)==uid_&&[sao_read_original_formation_witness(image_)isEqual:formation_];}
 void fail(){try{callback_.fail(current());}catch(...){}}
 bool transferred()const{return callback_.transferred();}
 bool deliver(NSDictionary *reply,NSDictionary *request){
  if(!current()||!SAOValidCoopReply(reply,request))return false;NSMutableArray *records=[NSMutableArray array];
  for(NSDictionary *row in reply[@"parties"]){
   auto q=[row[@"quest_id"]unsignedIntValue];auto level=saomd::originalCoopLevelFromDirectory(q,[row[@"native_difficulty"]unsignedIntValue],[row[@"difficulty"]unsignedIntValue]);
   const auto event=saomd::conditionFreeCoopEvent(q);
   if(!level||(selection_.event&&selection_.event!=event))continue;
   const bool guildOnly=event==450101||event==450201||saomd::guildRankingCoopEvent(event);
   // Directory member counts are not native admitted slot IDs. Only the known
   // host occupies a slot; actual guests are resolved by Photon after joining.
   NSNumber *host=@([row[@"host_user_id"]longLongValue]);
   [records addObject:@{@"id":row[@"party_id"],@"user_id":host,@"room_name":@"",@"room_key":row[@"room_number"],@"status":@1,
    @"quest_key":@(q),@"quest_level":@(level),@"assets_version":@"",@"user_slot1":host,@"user_slot2":@0,@"user_slot3":@0,
    @"user_slot1_lock":@(guildOnly?4:0),@"user_slot2_lock":@(guildOnly?4:0),@"user_slot3_lock":@(guildOnly?4:0),
    @"master_event_id":@(guildOnly?event:0),@"comment":@""}];
  }
  auto data=saomd::nativeJSONMap(@{@"data":records});return callback_.deliver(data.asMap(),reinterpret_cast<saomd::CoopSearchParser>(image_+0x5b71b0));
 }
};
}
extern "C" bool sao_request_original_coop_search(SAOBackendClient *client,const void *container,std::uintptr_t image,
 const saomd::CoopSearchSelection *selection,BOOL(^current)(void),SAOReply completion) noexcept {
 if(!client||!container||!image||!selection||!current||!completion||!NSThread.isMainThread)return false;
 NSMutableDictionary *payload=[@{@"protocol":@1,@"client_build":@555,@"action":@"search",
  @"session_id":NSUUID.UUID.UUIDString.lowercaseString,@"quest_id":@(selection->quest)} mutableCopy];
 const bool guildRanking=saomd::guildRankingCoopEvent(selection->event)||
   saomd::guildRankingCoopEvent(saomd::conditionFreeCoopEvent(selection->quest));
 if(selection->guildOnly||guildRanking)payload[@"guild_only"]=@YES;
 else if(selection->friendsOnly)payload[@"friends_only"]=@YES;
 NSDictionary *request=[payload copy];
 if(!SAOValidCoopRequest(request))return false;
 try{
  auto action=std::shared_ptr<SearchAction>(new SearchAction(client,container,image,*selection,current),[](SearchAction *p){if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});});
  [client requestCoopDirectory:request completion:^(NSDictionary *reply,NSError *error){
   BOOL applied=NO;if(!error)try{applied=action->deliver(reply,request);}catch(...){applied=action->transferred();}
   if(!applied)action->fail();completion(applied?reply:nil,error?:(!applied?[NSError errorWithDomain:@"org.saomd.coop.search" code:1 userInfo:nil]:nil));
  }];return true;
 }catch(...){return false;}
}


