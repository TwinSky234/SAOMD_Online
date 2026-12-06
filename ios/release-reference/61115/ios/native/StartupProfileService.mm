#include "NativeCapacityDefaults.hpp"
#include "StartupProfileService.hpp"
#include "StartupProfileDelivery.hpp"
#include "StartupProfileActivation.hpp"
#include "StartupProfileRoster.hpp"
#include "StartupProfileDisposal.hpp"
#include "NativeUserInfoData.hpp"
#include "NativeFormationData.hpp"
#include "NativeJSON.hpp"
#include "PhotonOwnership.hpp"
#include "ScoutDrawData.hpp"
#include "FreshOwnedProfileService.hpp"
#include "StartupProfileImport.hpp"
#include "OwnedProfileRefresh.hpp"
#include "OwnedProfileResumeService.hpp"
#include "NativeProfileSnapshot.hpp"
#include "NativeAppDefaults.hpp"
#include "GameplayRuntime.h"
#import "StartupOwnedBinding.h"
#import "../backend/SAOFreshOwnedImportJournal.h"
#import "../backend/SAOProfileResumeCheckpoint.h"
#import "../backend/SAOCoopContract.h"
#include <memory>
#include <atomic>
namespace {
BOOL number(id n,long long low,long long high){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
  [n doubleValue]>=(double)low&&[n doubleValue]<=(double)high&&[n doubleValue]==[n longLongValue];}
class ProfileAction final:public std::enable_shared_from_this<ProfileAction> {
  saomd::StartupProfileDelivery callback_;SAOBackendClient *__strong client_;SAOStartupLedger *__strong ledger_;
  NSDictionary *__strong owner_;NSDictionary *__strong formation_;NSDictionary *__strong info_;NSString *__strong enrollment_;
  BOOL(^__strong current_)(void);std::uintptr_t image_;void *driver_;const void *api_,*user_;
  std::uint64_t uid_;std::uint32_t selected_;std::string prefix_,key_;unsigned stage_=100;
  saomd::StartupProfileDelegate delegate_;saomd::OwnedProfileRefresh retained_;
public:
  ProfileAction(SAOBackendClient *client,SAOStartupLedger *ledger,const void *container,std::uintptr_t image,void *driver,
      const std::string &prefix,const std::string &key,std::uint64_t uid,saomd::StartupProfileDelegate delegate,BOOL(^current)(void)):
    callback_(container,reinterpret_cast<void *>(image+0x11b8668)),client_(client),ledger_(ledger),current_([current copy]),
    image_(image),driver_(driver),uid_(uid),prefix_(prefix),key_(key),delegate_(delegate){
    owner_=[[client existingPublicOwner:nil]copy];
    if(!owner_||!current_()||!uid||prefix.size()>4096||key.size()>1024||prefix.find('\0')!=std::string::npos||key.find('\0')!=std::string::npos)
      throw std::invalid_argument("Startup profile context unavailable");
    NSDictionary *state=[ledger snapshotForOwner:owner_[@"player_id"]];enrollment_=[state[@"enrollment"]copy];
    if(!enrollment_||![state[@"original_registration"][@"player_id"]isEqual:owner_[@"player_id"]])
      throw std::invalid_argument("Fresh startup owner unavailable");
    auto original=saomd::scoutRead<const void *>(container,24);api_=saomd::scoutRead<const void *>(original,8);
    if(!api_||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api_||saomd::scoutRead<void *>(api_,0x10)!=driver||saomd::scoutRead<std::uint64_t>(api_,0x80)!=uid)
      throw std::invalid_argument("Startup driver binding changed");
    auto table=saomd::scoutRead<const std::uintptr_t *>(driver,0);
    if(!table||table[-1]!=image+0x112b578)throw std::invalid_argument("Original local profile delegate unavailable");
    user_=saomd::scoutRead<const void *>(api_,0x60);selected_=user_?saomd::scoutRead<std::uint32_t>(user_,0x90):0;
    if(user_){info_=[sao_read_original_user_info_witness(image)copy];if(!info_)throw std::invalid_argument("Existing native profile not readable");}
    formation_=[sao_read_original_formation_witness(image)copy];
  }
  unsigned failureCode()const{return stage_;}
  bool current(){
    NSDictionary *s=[ledger_ snapshotForOwner:owner_[@"player_id"]];
    if(!NSThread.isMainThread||!current_()||![[client_ existingPublicOwner:nil]isEqual:owner_]||
      ![s[@"enrollment"]isEqual:enrollment_]||![@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:s[@"phase"]]||
      reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()!=api_||saomd::scoutRead<void *>(api_,0x10)!=driver_||
      saomd::scoutRead<std::uint64_t>(api_,0x80)!=uid_||saomd::scoutRead<const void *>(api_,0x60)!=user_)return false;
    if(user_&&saomd::scoutRead<std::uint32_t>(user_,0x90)!=selected_)return false;
    if(info_&&![sao_read_original_user_info_witness(image_)isEqual:info_])return false;
    return !formation_||[sao_read_original_formation_witness(image_)isEqual:formation_];
  }
  void fail(){try{callback_.fail(current());}catch(...){}}
  NSDictionary *confirmBinding(NSDictionary *profile,NSDictionary *identity){
    if(!NSThread.isMainThread||!identity||!current_()||![[client_ existingPublicOwner:nil]isEqual:owner_]||
       reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()!=api_||saomd::scoutRead<void *>(api_,0x10)!=driver_||
       saomd::scoutRead<std::uint64_t>(api_,0x80)!=SAOMultiplayerWireUserID(identity,owner_))return nil;
    NSDictionary *state=[ledger_ snapshotForOwner:owner_[@"player_id"]];
    if(![state[@"enrollment"]isEqual:enrollment_]||![@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:state[@"phase"]])return nil;
    // This runs inside the ORIGINAL consumer's success event, after adoption.
    // Its incoming UserInfo may already be freed: read only actual GameApi.
    auto rows=saomd::readScoutRoster(api_,reinterpret_cast<saomd::ScoutMasterGetter>(image_+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image_+0xcc74));
    NSMutableArray *observed=[NSMutableArray array];
    for(const auto &row:rows)[observed addObject:@{@"id":@(row.id),@"master":@(row.master),@"level":@(row.level),@"owner":[NSString stringWithFormat:@"%llu",(unsigned long long)row.owner]}];
    NSDictionary *formation=sao_read_original_formation_witness(image_);
    if(!formation||(formation_&&![formation isEqual:formation_]))return nil;
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject.URLByResolvingSymlinksInPath;
    auto journal=[[SAOStartupOwnedBinding alloc]initWithURL:[support URLByAppendingPathComponent:@"SAOMDOnline/startup-owned-binding-v1.json"]];
    return [journal confirmProfile:profile identity:identity owner:owner_ enrollment:enrollment_ nativeRoster:observed formation:formation error:nil];
  }
  bool load(NSDictionary *profile,NSDictionary *identity,BOOL(^activateCoop)(NSDictionary *),SAOReply completion){
    stage_=101;
    if(identity&&(!SAOValidMultiplayerIdentity(identity,owner_)||SAOMultiplayerWireUserID(identity,owner_)!=uid_))return false;
    if(![profile isKindOfClass:NSDictionary.class]||![profile[@"player"]isKindOfClass:NSDictionary.class])return false;
    NSDictionary *player=profile[@"player"];
    NSString *name=player[@"display_name"];
    stage_=102;if(!current())return false;stage_=103;
    if(![profile[@"scope"]isEqual:@"registered-owned-profile"]||!number(profile[@"version"],1,1)||!number(profile[@"build"],555,555)||
      ![profile[@"complete"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)profile[@"complete"])!=CFBooleanGetTypeID()||![profile[@"complete"]boolValue]||
      ![player[@"id"]isEqual:owner_[@"player_id"]]||![player[@"player_code"]isEqual:owner_[@"player_code"]]||
      ![name isKindOfClass:NSString.class]||!name.length||[name lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>128||
      !number(player[@"rank"],1,255)||!number(player[@"rank_exp"],0,INT32_MAX))return false;
    stage_=104;if(![name dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO]||
      ![name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length||
      [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound)return false;
    if(user_&&identity){
      // Re-entering Quest/Town must not call the offline delegate, whose complete
      // unlocked roster differs from this registered account. Validate the live
      // owned roster, retain ALL existing models, then emit the original success
      // notification. No profile consumer receives borrowed live model pointers.
      NSDictionary *__strong binding=nil;
      bool delivered=false;
      stage_=110;try{delivered=retained_.deliver([&]{return current();},[&]{
        stage_=111;
        auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
        auto saved=[journal readOwner:owner_ enrollment:enrollment_ error:nil];if(!saved)return false;
        stage_=112;auto snapshot=[SAONativeProfileSnapshot(image_,api_,SAONativeAppDefaults(image_))mutableCopy];
        snapshot[@"backend_profile"]=saved[@"backend_profile"];snapshot[@"mapping"]=saved[@"mapping"];snapshot[@"identity"]=identity;
        stage_=113;auto merged=SAOMergeProfileResume(snapshot,profile,identity,owner_);if(!merged)return false;
        auto runtimeProfile=merged[@"runtime_profile"];
        stage_=114;binding=confirmBinding(runtimeProfile,identity);if(!binding)return false;
        // Apply only nonconflicting authenticated profile fields. The original
        // decoder preserves every other UserInfo field/selected formation.
        stage_=115;NSDictionary *nextInfo=SAONativeCapacityDefaults(merged[@"payload"][@"user"][@"info"]);if(!nextInfo)return false;
        auto overlay=saomd::nativeJSONMap(@{@"name":nextInfo[@"name"],@"comment":nextInfo[@"comment"],@"rank":nextInfo[@"rank"],@"rank_point":nextInfo[@"rank_point"],@"party_capacity":nextInfo[@"party_capacity"]});
        reinterpret_cast<void(*)(const void *,const saomd::NativeValueMap *)>(image_+0x4bdf58)(user_,&overlay.asMap());
        NSDictionary *updated=sao_read_original_user_info_witness(image_);if(!updated)return false;
        NSMutableDictionary *previous=[info_ mutableCopy],*now=[updated mutableCopy];
        for(NSString *field in @[@"name",@"comment",@"rank",@"rank_point",@"party_capacity",@"user_info_digest"]){[previous removeObjectForKey:field];[now removeObjectForKey:field];}
        if(![updated[@"party_capacity"]isEqual:nextInfo[@"party_capacity"]]||![previous isEqual:now]||![updated[@"name"]isEqual:nextInfo[@"name"]]||![updated[@"comment"]isEqual:nextInfo[@"comment"]]||![updated[@"rank"]isEqual:nextInfo[@"rank"]]||![updated[@"rank_point"]isEqual:nextInfo[@"rank_point"]])return false;
        info_=[updated copy];
        auto next=[binding mutableCopy];next[@"backend_profile"]=profile;next[@"profile_load_path"]=@"retained-native-profile";binding=next;
        stage_=116;if(!SAOEnsureNativeRegistrationMarker(image_,uid_))return false;
        auto finalSnapshot=[SAONativeProfileSnapshot(image_,api_,SAONativeAppDefaults(image_))mutableCopy];finalSnapshot[@"wallet"]=merged[@"wallet"];
        return SAOCommitReadbackProfileCheckpoint(finalSnapshot,binding,owner_,enrollment_,&stage_);
      },[&]{stage_=117;return activateCoop&&activateCoop(binding);},[&]{
        stage_=118;
        NSDictionary *saved=[[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")]readOwner:owner_ enrollment:enrollment_ error:nil];
        if(!saved)throw std::invalid_argument("Committed owned wallet unavailable");
        if(saomd::scoutRead<std::int32_t>(api_,0x620)!=[saved[@"wallet"]intValue])reinterpret_cast<void(*)(const void *,std::int32_t)>(image_+0x407734)(api_,[saved[@"wallet"]intValue]);
        const char *event=*reinterpret_cast<const char *const *>(image_+0x137de78);
        if(!event||std::string(event)!="GameApiEvent::fetchCurrentUserAllEventName")throw std::invalid_argument("Wrong native profile event");
        std::string eventName(event);
        *reinterpret_cast<unsigned char *>(const_cast<unsigned char *>(static_cast<const unsigned char *>(api_))+0x610)=0;
        reinterpret_cast<void(*)(const void *,const std::string &,void *,bool,bool)>(image_+0x3fe04c)(api_,eventName,nullptr,true,false);
      });}catch(...){
        if(retained_.used()){completion(nil,[NSError errorWithDomain:@"org.saomd.startup.profile" code:3 userInfo:nil]);return true;}
        throw;
      }
      if(delivered){completion(binding,nil);return true;}
      return false;
    }
    NSMutableDictionary *profileFields=[@{@"name":name,@"rank":player[@"rank"],@"rank_point":player[@"rank_exp"]} mutableCopy];
    id comment=player[@"profile_comment"];
    if(comment){
      if(![comment isKindOfClass:NSString.class]||[comment lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>256)return false;
      profileFields[@"comment"]=comment;
    }
    auto overlay=std::make_shared<saomd::NativeValue>(saomd::nativeJSONMap(profileFields));
    auto self=shared_from_this();auto completed=std::make_shared<std::atomic<bool>>(false);
    saomd::StartupUserAllReply reply=[self,overlay,completed,profile,player,name,identity,activateCoop,completion](const saomd::StartupUserAllView &data,bool ok,const std::string &message){
      if(completed->exchange(true))return;
      if(!NSThread.isMainThread){
        // Never carry the borrowed native payload onto another thread. Only
        // retire/report this request on main; no raw pointer escapes here.
        dispatch_async(dispatch_get_main_queue(),^{self->fail();completion(nil,[NSError errorWithDomain:@"org.saomd.startup.profile" code:2 userInfo:nil]);});return;
      }
      bool accepted=false;
      NSDictionary *__strong binding=nil;
      // Scoped to this synchronous borrowed payload. The startup runtime's
      // exact426544 event listener invokes this before native Town construction.
      saomd::StartupProfileActivation activation(self->image_,self->api_,[&]{return identity&&self->current_();},[&]{
        NSDictionary *candidate=self->confirmBinding(profile,identity);
        if(!candidate||!activateCoop||!activateCoop(candidate))return false;
        binding=[candidate copy];return true;
      });
      try{accepted=self->callback_.complete(data,ok,message,self->current(),[&](void *incoming){
        if(!self->current()||saomd::scoutRead<std::uint64_t>(incoming,0)!=self->uid_)return false;
        // Read the full incoming native UserInfo with its real protected getters.
        // Its selected formation and all other fields are decoder fallbacks.
        if(self->user_&&saomd::scoutRead<std::uint32_t>(incoming,0x90)!=self->selected_)return false;
        alignas(8) unsigned char view[0x110]{};std::memcpy(view+0x60,&incoming,8);std::memcpy(view+0x80,&self->uid_,8);
        std::memcpy(view+0xe0,data.characters,24);
        auto master=reinterpret_cast<saomd::ScoutMasterGetter>(self->image_+0x900c);
        auto level=reinterpret_cast<saomd::ScoutLevelGetter>(self->image_+0xcc74);
        auto supplied=saomd::readScoutRoster(view,master,level);
        std::vector<saomd::ScoutRosterRow> previous;
        if(self->user_)previous=saomd::readScoutRoster(self->api_,master,level);
        else for(auto offset:{0xe0,0xe8,0xf0})if(saomd::scoutRead<std::uintptr_t>(self->api_,offset))return false;
        // Do not first adopt DummyDriver's unlocked/offline character list and
        // only THEN discover that it was not the authenticated owned roster.
        // A refresh may not renumber, remove or reset any existing character.
        if(self->user_&&!saomd::startupProfileRosterPreserved(previous,supplied))return false;
        if(identity){
          NSMutableArray *stable=[NSMutableArray array];
          if(self->user_)for(const auto &row:previous){
            NSDictionary *owned=nil;
            for(NSDictionary *entry in profile[@"inventory"])if([entry[@"character_id"]unsignedIntValue]==row.master)owned=entry;
            if(!owned)return false;
            [stable addObject:@{@"character_id":@(row.master),@"backend_owned_id":owned[@"backend_owned_id"],@"native_user_id":@(row.id)}];
          }
          NSArray *mapping=SAOScoutNativeMapping(stable,profile);
          if(!SAOPhotonOwnedRoster(profile,mapping,self->owner_,self->uid_,SAOMultiplayerWireUserID(identity,self->owner_),supplied))return false;
        }
        if(self->formation_){
          std::memcpy(view+0xf8,data.parties,24);
          if(![SAONativeFormationWitness(saomd::readNativeFormations(view,supplied))isEqual:self->formation_])return false;
        }
        auto getter=reinterpret_cast<saomd::ScoutLevelGetter>(self->image_+0xcc74);
        auto before=SAONativeUserInfoWitness(saomd::readNativeUserInfo(view,getter));if(!before)return false;
        reinterpret_cast<void (*)(void *,const saomd::NativeValueMap *)>(self->image_+0x4bdf58)(incoming,&overlay->asMap());
        auto after=SAONativeUserInfoWitness(saomd::readNativeUserInfo(view,getter));if(!after)return false;
        if(![after[@"name"]isEqual:name]||![after[@"rank"]isEqual:player[@"rank"]]||![after[@"rank_point"]isEqual:player[@"rank_exp"]])return false;
        NSMutableDictionary *old=[before mutableCopy],*now=[after mutableCopy];
        for(NSString *field in @[@"name",@"rank",@"rank_point",@"user_info_digest"]){[old removeObjectForKey:field];[now removeObjectForKey:field];}
        return [old isEqual:now];
      });}catch(...){accepted=false;}
      if(!self->callback_.transferred())try{
        auto actual=reinterpret_cast<void *(*)()>(self->image_+0x3fbe0c)();
        if(saomd::startupProfilePayloadSeparateFromAPI(data,actual))saomd::originalStartupProfileDisposal(self->image_)(data);
      }catch(...){/* Ambiguous ownership is never resolved by deleting live data. */}
      NSDictionary *result=accepted?@{@"scope":@"native-startup-user-info-overlay",@"player_id":player[@"id"],
        @"user_info_loaded":@YES,@"native_ownership_bound":@NO,@"numeric_uid_bound":@NO}:nil;
      if(activation.activated()&&binding)result=binding;
      completion(result,accepted?nil:[NSError errorWithDomain:@"org.saomd.startup.profile" code:1 userInfo:nil]);
    };
    // Only the original delegate creates the complete payload. The wrapper
    // owns its inputs even if invocation is delayed; borrowed payload pointers
    // remain confined to the synchronous continuation itself.
    try{delegate_(driver_,prefix_,key_,uid_,std::move(reply));}
    catch(...){if(!completed->exchange(true)){fail();completion(nil,[NSError errorWithDomain:@"org.saomd.startup.profile" code:3 userInfo:nil]);}}
    return true;
  }
};
}
extern "C" bool sao_request_original_startup_profile(SAOBackendClient *client,SAOStartupLedger *ledger,
    const void *container,std::uintptr_t image,void *driver,const std::string *prefix,
    const std::string *userKey,std::uint64_t uid,saomd::StartupProfileDelegate delegate,BOOL(^current)(void),BOOL(^adoptedCurrent)(std::uint64_t),BOOL(^activateCoop)(NSDictionary *),SAOReply completion) noexcept {
  if(!client||!ledger||!container||!image||!driver||!prefix||!userKey||!delegate||!current||!adoptedCurrent||!activateCoop||!completion||!NSThread.isMainThread)return false;
  try{
    auto target=saomd::scoutRead<void *>(container,24);
    if(!target||saomd::scoutRead<std::uintptr_t>(target,0)!=image+0x11b8668)return false;
    auto api=saomd::scoutRead<void *>(target,8);
    if(saomd::emptyStartupProfile(api)&&[client existingPublicOwner:nil]){
      auto imported=[[SAOFreshOwnedImportJournal alloc]initWithURL:SAOProfileStateURL(@"fresh-owned-import-v1.json") error:nil];
      if([@[@"IMPORTING",@"DELIVERED"]containsObject:imported.phase]||[NSFileManager.defaultManager fileExistsAtPath:SAOProfileStateURL(@"owned-profile-resume-v1.json").path])
        return sao_request_owned_profile_resume(client,ledger,container,image,driver,uid,current,adoptedCurrent,activateCoop,completion);
    }
    if(uid<=1&&saomd::emptyStartupProfile(api))
      return sao_request_fresh_owned_profile(client,ledger,container,image,driver,uid,current,adoptedCurrent,activateCoop,completion);
    auto action=std::shared_ptr<ProfileAction>(new ProfileAction(client,ledger,container,image,driver,*prefix,*userKey,uid,delegate,current),[](ProfileAction *p){
      if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});
    });
    [client readPath:@"/saomd-api/v1/owned-profile" completion:^(NSDictionary *profile,NSError *error){
      if(error){action->fail();completion(nil,error);return;}
      if(uid<100000000||uid>INT32_MAX){
        bool started=false;try{started=action->load(profile,nil,activateCoop,completion);}catch(...){started=false;}
      if(!started){action->fail();completion(nil,[NSError errorWithDomain:@"org.saomd.startup.profile" code:action->failureCode() userInfo:nil]);}return;
      }
      [client ensureMultiplayerIdentityWithCompletion:^(NSDictionary *identity,NSError *failure){
        void(^load)(void)=^{
        bool started=false;if(!failure)try{started=action->load(profile,identity,activateCoop,completion);}catch(...){started=false;}
        if(!started){action->fail();completion(nil,failure?:[NSError errorWithDomain:@"org.saomd.startup.profile" code:action->failureCode() userInfo:nil]);}
        };
        auto witness=failure?nil:sao_gameplay_material_refresh_witness();
        if(!witness){load();return;}
        [client pendingGameplayWithCompletion:^(NSDictionary *state,NSError *error){
          if(!error&&action->current()&&[state[@"pending"]isEqual:@NO])sao_refresh_saved_gameplay_materials(state[@"saved_materials"],witness);
          load();
        }];
      }];
    }];return true;
  }catch(...){return false;}
}
