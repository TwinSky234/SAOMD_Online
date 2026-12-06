#import "SAOProfileResumeCheckpoint.h"
#import "SAOCoopContract.h"
#include "../native/ScoutDrawData.hpp"
#import <CommonCrypto/CommonDigest.h>
#import <TargetConditionals.h>
#include <stdexcept>
namespace {
NSError *invalid(){return [NSError errorWithDomain:@"org.saomd.profile-resume" code:1 userInfo:nil];}
NSString *digest(NSDictionary *r){NSData *b=[NSJSONSerialization dataWithJSONObject:r options:NSJSONWritingSortedKeys error:nil];if(!b)return nil;unsigned char h[32];CC_SHA256(b.bytes,(CC_LONG)b.length,h);NSMutableString *s=[NSMutableString string];for(auto x:h)[s appendFormat:@"%02x",x];return s;}
bool canonical(NSURL *p){return p.isFileURL&&[p.URLByResolvingSymlinksInPath.path isEqual:p.URLByStandardizingPath.path];}
id merge(id before,id local,id server){if([server isEqual:before])return local;if([local isEqual:before]||[local isEqual:server])return server;return nil;}
void require(bool ok){if(!ok)throw std::invalid_argument("Owned resume conflict");}
bool walletAmount(id n){
 return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
  [n longLongValue]>=0&&[n longLongValue]<=INT32_MAX&&[n doubleValue]==[n longLongValue];
}
bool demoUserRefresh(NSDictionary *info,NSDictionary *player){
 const auto rank=[player[@"rank"] intValue];
 return rank>0&&rank<255&&[info[@"rank"]isEqual:@255]&&[info[@"rank_point"]isEqual:@1]&&
  [info[@"level_rank_point"]isEqual:@1]&&[info[@"necessary_rank_point"]isEqual:@1]&&
  [info[@"max_equipment_count"]isEqual:@1];
}
}
@implementation SAOProfileResumeCheckpoint {NSURL *_file;}
- (instancetype)initWithURL:(NSURL *)file{if((self=[super init])){if(!canonical(file))return nil;_file=file;}return self;}
- (NSDictionary *)recordOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment allowInvalid:(BOOL)allowInvalid error:(NSError **)error{
 @synchronized(self){
  NSFileManager *fm=NSFileManager.defaultManager;if(![fm fileExistsAtPath:_file.path])return nil;
  NSDictionary *a=[fm attributesOfItemAtPath:_file.path error:error];
  if(!canonical(_file)||![a[NSFileType]isEqual:NSFileTypeRegular]||[a fileSize]>8*1024*1024){if(error)*error=invalid();return nil;}
  NSData *b=[NSData dataWithContentsOfURL:_file options:0 error:error];id r=b?[NSJSONSerialization JSONObjectWithData:b options:0 error:error]:nil;
  if(![r isKindOfClass:NSDictionary.class]||![r[@"schema"]isEqual:@1]||![r[@"owner"]isEqual:owner]||![r[@"enrollment"]isEqual:enrollment]||![r[@"snapshot"]isKindOfClass:NSDictionary.class]){if(error)*error=invalid();return nil;}
  NSMutableDictionary *body=[r mutableCopy];[body removeObjectForKey:@"digest"];
  if(!r[@"valid"]||![r[@"digest"]isEqual:digest(body)]||CFGetTypeID((__bridge CFTypeRef)r[@"valid"])!=CFBooleanGetTypeID()||(!allowInvalid&&![r[@"valid"]boolValue])){if(error)*error=invalid();return nil;}
  return r[@"snapshot"];
 }
}
- (NSDictionary *)readOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error{return [self recordOwner:owner enrollment:enrollment allowInvalid:NO error:error];}
- (NSDictionary *)recoveryCandidateForOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error{return [self recordOwner:owner enrollment:enrollment allowInvalid:YES error:error];}
- (BOOL)commit:(NSDictionary *)snapshot owner:(NSDictionary *)owner enrollment:(NSString *)enrollment valid:(BOOL)valid error:(NSError **)error{
 @synchronized(self){
  if(!canonical(_file)||![owner[@"player_id"]isKindOfClass:NSString.class]||!enrollment.length||![snapshot isKindOfClass:NSDictionary.class]){if(error)*error=invalid();return NO;}
  NSFileManager *fm=NSFileManager.defaultManager;
  if([fm fileExistsAtPath:_file.path]){
   NSError *readError=nil;NSDictionary *saved=[self recordOwner:owner enrollment:enrollment allowInvalid:YES error:&readError];
   if(!saved||readError){if(error)*error=readError?:invalid();return NO;}
  }
  NSMutableDictionary *r=[@{@"schema":@1,@"owner":owner,@"enrollment":enrollment,@"valid":@(valid),@"snapshot":snapshot}mutableCopy];r[@"digest"]=digest(r);
  NSData *b=[NSJSONSerialization dataWithJSONObject:r options:NSJSONWritingSortedKeys error:error];if(!b||b.length>8*1024*1024)return NO;
  NSURL *parent=_file.URLByDeletingLastPathComponent;
  if(![fm createDirectoryAtURL:parent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]||!canonical(parent))return NO;
  NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IOS
  options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
  if(![b writeToURL:_file options:options error:error])return NO;
  [fm setAttributes:@{NSFilePosixPermissions:@0600}ofItemAtPath:_file.path error:nil];[_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];return YES;
 }
}
- (BOOL)writeSnapshot:(NSDictionary *)snapshot owner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error{return [self commit:snapshot owner:owner enrollment:enrollment valid:YES error:error];}
- (BOOL)invalidateOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error{
 NSDictionary *snapshot=[self readOwner:owner enrollment:enrollment error:error];if(!snapshot)return NO;return [self commit:snapshot owner:owner enrollment:enrollment valid:NO error:error];
}
@end
NSDictionary *SAOMergeProfileResume(NSDictionary *snapshot,NSDictionary *server,NSDictionary *identity,NSDictionary *owner){@try{try{
 require(SAOValidMultiplayerIdentity(identity,owner));
 NSDictionary *base=snapshot[@"backend_profile"],*payload=snapshot[@"payload"];
 NSArray *mapping=SAOScoutNativeMapping(snapshot[@"mapping"],server);
 require([base[@"player"][@"id"]isEqual:owner[@"player_id"]]&&[server[@"player"][@"id"]isEqual:owner[@"player_id"]]&&[base[@"player"][@"player_code"]isEqual:owner[@"player_code"]]&&[server[@"player"][@"player_code"]isEqual:owner[@"player_code"]]);
 SAOScoutNativeMapping(snapshot[@"mapping"],base);
 require([snapshot[@"identity"][@"native_user_id"]isEqual:identity[@"native_user_id"]]);
 require([payload[@"user"][@"info"][@"id"]unsignedLongLongValue]==SAOMultiplayerWireUserID(identity,owner));
 require([base[@"formation_revision"]isEqual:server[@"formation_revision"]]);
 NSMutableDictionary *next=[NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:payload options:0 error:nil]options:NSJSONReadingMutableContainers error:nil];
 NSMutableDictionary *info=next[@"user"][@"info"];
 NSDictionary *recovery=[server[@"profile_recovery"]isKindOfClass:NSDictionary.class]?server[@"profile_recovery"]:nil;
 const bool repair=demoUserRefresh(info,server[@"player"]);
 for(NSArray *pair in @[@[@"name",@"display_name"],@[@"rank",@"rank"],@[@"rank_point",@"rank_exp"]]){
  id value=repair?server[@"player"][pair[1]]:merge(base[@"player"][pair[1]],info[pair[0]],server[@"player"][pair[1]]);
  require(value!=nil);info[pair[0]]=value;
 }
 if(walletAmount(recovery[@"guild_id"]))info[@"guild_id"]=recovery[@"guild_id"];
 if(walletAmount(recovery[@"gold"])&&walletAmount(recovery[@"guild_investment_gold_before"])&&
    [info[@"gold"]isEqual:recovery[@"guild_investment_gold_before"]])
  info[@"gold"]=recovery[@"gold"];
 if(repair){
  // Only the overwritten profile fields are rebuilt. Wallet, owned roster,
  // equipment, title inventory, and selected formation use their normal merge.
  info[@"max_equipment_count"]=@200;
  for(NSString *key in @[@"gold",@"level_rank_point",@"necessary_rank_point"])
   if(walletAmount(recovery[key]))info[key]=recovery[key];
 }
 id comment=server[@"player"][@"profile_comment"];
 if(comment){
  require([comment isKindOfClass:NSString.class]&&[comment lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=256);
  info[@"comment"]=comment;
 }
 NSNumber *title=server[@"player"][@"display_title_id"];
 if([title isKindOfClass:NSNumber.class]&&[title longLongValue]>=0&&[title longLongValue]<=INT32_MAX){
  NSMutableDictionary *selected=nil;
  if(title.unsignedIntValue)for(NSMutableDictionary *row in next[@"title"]){
   if([row[@"master_title_id"]isEqual:title]){selected=row;break;}
  }
  if(selected||!title.unsignedIntValue){
   for(NSMutableDictionary *row in next[@"title"]){
    if(row==selected)row[@"slot_id"]=@1;
    else if([row[@"slot_id"]unsignedIntValue]==1)row[@"slot_id"]=@0;
   }
   info[@"main_title_id"]=title;
  }
 }
 id priorWallet=base[@"player"][@"diamonds"],localWallet=snapshot[@"wallet"],serverWallet=server[@"player"][@"diamonds"];
 id wallet=merge(priorWallet,localWallet,serverWallet);
 // An older native checkpoint could capture zero during wallet refresh. An
 // independently authenticated credit above the previously saved balance
 // supersedes that zero. Preserve conflicts for nonzero local divergences.
 if(!wallet&&walletAmount(priorWallet)&&walletAmount(localWallet)&&walletAmount(serverWallet)&&
    [localWallet longLongValue]==0&&[priorWallet longLongValue]>0&&[serverWallet longLongValue]>[priorWallet longLongValue])
  wallet=serverWallet;
 require(walletAmount(wallet));
 NSMutableDictionary *nativeByMaster=[NSMutableDictionary dictionary],*baseByMaster=[NSMutableDictionary dictionary];
 for(NSDictionary *row in next[@"character"])nativeByMaster[row[@"master_character_id"]]=row;
 for(NSDictionary *row in base[@"inventory"])baseByMaster[row[@"character_id"]]=row;
 // Removal or an unmaterialized new owned character must pass draw recovery first.
 require([mapping count]==[next[@"character"]count]&&[mapping count]==[snapshot[@"mapping"]count]);
 NSMutableArray *runtimeRows=[NSMutableArray array];
 for(NSDictionary *row in server[@"inventory"]){
  NSMutableDictionary *local=nativeByMaster[row[@"character_id"]];NSDictionary *old=baseByMaster[row[@"character_id"]];require(local&&old);
  id level=merge(old[@"level"],local[@"level"],row[@"level"]);require(level!=nil);local[@"level"]=level;
  NSMutableDictionary *runtime=[row mutableCopy];runtime[@"level"]=level;[runtimeRows addObject:runtime];
 }
 NSMutableDictionary *runtimeProfile=[server mutableCopy],*player=[server[@"player"]mutableCopy];
 player[@"display_name"]=info[@"name"];player[@"rank"]=info[@"rank"];player[@"rank_exp"]=info[@"rank_point"];player[@"diamonds"]=wallet;
 runtimeProfile[@"player"]=player;runtimeProfile[@"inventory"]=runtimeRows;
 return @{@"payload":next,@"wallet":wallet,@"mapping":mapping,@"identity":identity,@"backend_profile":server,@"runtime_profile":runtimeProfile,@"preferences":snapshot[@"preferences"]?:@{},@"formation":snapshot[@"formation"]?:@{}};
 }catch(...){return nil;}}@catch(NSException *e){return nil;}}

NSDictionary *SAOMergeProfileResumeBeforeStepUp(NSDictionary *snapshot,NSDictionary *server,
 NSDictionary *identity,NSDictionary *owner,NSDictionary *transaction){@try{try{
  require(SAOScoutPendingStepUp(transaction)&&[transaction[@"owner"]isEqual:owner[@"player_id"]]&&
    [snapshot[@"formation"][@"formation_digest"]isEqual:transaction[@"formation_digest"]]);
  NSDictionary *previous=transaction[@"before"],*receipt=transaction[@"receipt"];
  NSArray *mapping=transaction[@"native_before"];
  require([[NSSet setWithArray:snapshot[@"mapping"]]isEqual:[NSSet setWithArray:mapping]]);
  SAOScoutDrawData(receipt,transaction[@"selection"],previous,server,mapping,SAOScoutNativeMapping(mapping,server));

  // The authenticated wallet already includes the charge. Only the roster
  // must wait for the original reward callback. A wallet refresh may already
  // have reached the local checkpoint before the callback was interrupted.
  id localWallet=snapshot[@"wallet"];
  require([localWallet isEqual:previous[@"player"][@"diamonds"]]||
    [localWallet isEqual:receipt[@"balance"]]||
    [localWallet isEqual:server[@"player"][@"diamonds"]]);
  NSMutableDictionary *projected=[server mutableCopy];
  projected[@"inventory"]=previous[@"inventory"];
  NSMutableDictionary *local=[snapshot mutableCopy];
  local[@"wallet"]=server[@"player"][@"diamonds"];
  return SAOMergeProfileResume(local,projected,identity,owner);
 }catch(...){return nil;}}@catch(NSException *e){return nil;}}
