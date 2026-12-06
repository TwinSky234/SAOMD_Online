#import "StartupOwnedBinding.h"
#import "../backend/SAOCoopContract.h"
#include "ScoutDrawData.hpp"
#include "PhotonOwnership.hpp"
namespace {
bool integer(id n,long long low,long long high){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]>=(double)low&&[n doubleValue]<=(double)high&&[n doubleValue]==[n longLongValue];}
bool pattern(id text,NSString *regex){return [text isKindOfClass:NSString.class]&&[text rangeOfString:regex options:NSRegularExpressionSearch].location!=NSNotFound;}
NSError *invalid(){return [NSError errorWithDomain:@"org.saomd.startup.owned-binding" code:1 userInfo:nil];}
bool canonical(NSURL *url){return [[url.URLByResolvingSymlinksInPath.path stringByStandardizingPath]isEqual:[url.URLByStandardizingPath.path stringByStandardizingPath]];}
}
@implementation SAOStartupOwnedBinding {NSURL *_file;}
- (instancetype)initWithURL:(NSURL *)file {if((self=[super init])){if(!file.isFileURL)return nil;_file=[file copy];}return self;}
- (NSDictionary *)confirmProfile:(NSDictionary *)profile identity:(NSDictionary *)identity owner:(NSDictionary *)owner
    enrollment:(NSString *)enrollment nativeRoster:(NSArray *)rows formation:(NSDictionary *)formation error:(NSError **)error {
 return [self confirmProfile:profile identity:identity owner:owner enrollment:enrollment nativeRoster:rows
   formation:formation transferMapping:nil error:error];
}
- (NSDictionary *)confirmProfile:(NSDictionary *)profile identity:(NSDictionary *)identity owner:(NSDictionary *)owner
    enrollment:(NSString *)enrollment nativeRoster:(NSArray *)rows formation:(NSDictionary *)formation
    transferMapping:(NSArray *)transferMapping error:(NSError **)error {
 @synchronized(self){@try{try{
  auto reject=[&]()->NSDictionary *{if(error)*error=invalid();return nil;};
  if(!SAOValidMultiplayerIdentity(identity,owner)||!pattern(enrollment,@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$")||
     ![rows isKindOfClass:NSArray.class]||rows.count==0||rows.count>10000||![formation isKindOfClass:NSDictionary.class]||
     !pattern(formation[@"formation_digest"],@"^[a-f0-9]{64}$"))return reject();
  auto uid=SAOMultiplayerWireUserID(identity,owner);
  if(![formation[@"native_owner"]isEqual:identity[@"native_user_id"]]||!integer(formation[@"selected_formation"],1,INT32_MAX))return reject();
  NSFileManager *fm=NSFileManager.defaultManager;
  BOOL bound=[fm fileExistsAtPath:_file.path];
  NSArray *previous=transferMapping?:@[];
  if(bound){
   NSDictionary *attrs=[fm attributesOfItemAtPath:_file.path error:error];
   if(![attrs[NSFileType]isEqual:NSFileTypeRegular]||[attrs fileSize]>2097152||!canonical(_file))return reject();
   NSData *bytes=[NSData dataWithContentsOfURL:_file options:0 error:error];id saved=bytes?[NSJSONSerialization JSONObjectWithData:bytes options:0 error:error]:nil;
   if(![saved isKindOfClass:NSDictionary.class]||![saved[@"schema"]isEqual:@1]||![saved[@"owner"]isEqual:owner]||
      ![saved[@"enrollment"]isEqual:enrollment]||![saved[@"wire_uid"]isEqual:identity[@"native_user_id"]]||![saved[@"mapping"]isKindOfClass:NSArray.class])return reject();
   previous=saved[@"mapping"];
  }
  NSArray *mapping=SAOScoutNativeMapping(previous,profile);
  if(transferMapping&&(![transferMapping isKindOfClass:NSArray.class]||
     transferMapping.count!=mapping.count||![mapping isEqual:SAOScoutNativeMapping(transferMapping,profile)]))return reject();
  std::vector<saomd::ScoutRosterRow> roster;
  for(id row in rows){
   if(![row isKindOfClass:NSDictionary.class]||!integer(row[@"id"],1,4096)||!integer(row[@"master"],1,INT32_MAX)||
      !integer(row[@"level"],1,1000)||![row[@"owner"]isEqual:identity[@"native_user_id"]])return reject();
   roster.push_back({nullptr,[row[@"id"]unsignedIntValue],[row[@"master"]unsignedIntValue],[row[@"level"]unsignedIntValue],uid});
  }
  if(!SAOPhotonOwnedRoster(profile,mapping,owner,uid,uid,roster))return reject();
  NSDictionary *record=@{@"schema":@1,@"owner":owner,@"enrollment":enrollment,@"wire_uid":identity[@"native_user_id"],@"mapping":mapping};
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingSortedKeys error:error];if(!bytes||bytes.length>2097152)return reject();
  NSURL *parent=_file.URLByDeletingLastPathComponent;
  if(![fm createDirectoryAtURL:parent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]||
     !canonical(parent))return reject();
  if(![bytes writeToURL:_file options:NSDataWritingAtomic error:error])return nil;
  [fm setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:_file.path error:nil];[_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
  return @{@"scope":@"native-owned-startup-activation",@"identity":identity,@"owned_profile":profile,@"native_mapping":mapping,
    @"formation":formation,@"native_ownership_bound":@YES,@"numeric_uid_bound":@YES};
 }catch(...){if(error)*error=invalid();return nil;}}@catch(NSException *exception){if(error)*error=invalid();return nil;}}
}
@end
