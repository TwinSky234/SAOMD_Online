#import "SAOStartupLedger.h"
#import "SAOStartupCallbacks.h"
#import "SAOFreshEnrollment.h"
#import <TargetConditionals.h>
static BOOL match(id s,NSString *pattern){return [s isKindOfClass:NSString.class] && [s rangeOfString:pattern options:NSRegularExpressionSearch].location!=NSNotFound;}
static BOOL uuid(id s){return match(s,@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$");}
static BOOL digest(id s){return match(s,@"^[a-f0-9]{64}$");}
static BOOL nameText(id value){
  if(![value isKindOfClass:NSString.class]||![value dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO]||
    ![[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] length]||
    [value lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>128)return NO;
  for(NSUInteger i=0;i<[value length];++i){unichar c=[value characterAtIndex:i];if(c<32||(c>=127&&c<=159))return NO;}
  return YES;
}
static NSError *invalid(void){return [NSError errorWithDomain:@"org.saomd.startup" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Startup metadata unavailable; existing game data preserved"}];}
static BOOL tutorialID(id n){return [n isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID() &&
  [n doubleValue]>=1 && [n doubleValue]<=UINT32_MAX && [n doubleValue]==[n longLongValue];}
static BOOL nonnegative(id n){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
  [n doubleValue]>=0&&[n doubleValue]<=INT32_MAX&&[n doubleValue]==[n longLongValue];}
static BOOL progressRecord(id p){return [p isKindOfClass:NSDictionary.class]&&[p count]==4&&tutorialID(p[@"tutorial_type"])&&
  nonnegative(p[@"tutorial_version"])&&nonnegative(p[@"step"])&&nonnegative(p[@"clear_state"])&&[p[@"clear_state"] intValue]<=1;}
@implementation SAOStartupLedger { NSURL *_file;NSDictionary *_state; }
- (instancetype)initWithURL:(NSURL *)file error:(NSError **)error {
  if((self=[super init])){
    _file=[file copy];if(!file.isFileURL){if(error)*error=invalid();return nil;}
    if(![NSFileManager.defaultManager fileExistsAtPath:file.path])return self;
    NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:error];
    if(!attrs || [attrs fileSize]>16384){if(error)*error=invalid();return nil;}
    NSData *data=[NSData dataWithContentsOfURL:file options:0 error:error];if(!data)return nil;
    id s=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if(![s isKindOfClass:NSDictionary.class] || ![s[@"schema"] isEqual:@1] || !uuid(s[@"enrollment"]) ||
       ![@[@"OBSERVED",@"CREDENTIAL_WRITTEN",@"ACCOUNT_BOUND",@"COMPLETE"] containsObject:s[@"phase"]]){if(error)*error=invalid();return nil;}
    if(s[@"installation_vault"]&&s[@"installation_vault"]!=(__bridge id)kCFBooleanTrue){if(error)*error=invalid();return nil;}
    if(s[@"original_flow_revision"]&&(!nonnegative(s[@"original_flow_revision"])||![s[@"original_flow_revision"]isEqual:@1])){if(error)*error=invalid();return nil;}
    if(![s[@"phase"] isEqual:@"OBSERVED"] && !digest(s[@"fingerprint"])){if(error)*error=invalid();return nil;}
    if(s[@"registration_requested"]&&
       (![s[@"registration_requested"] isKindOfClass:NSNumber.class]||
        CFGetTypeID((__bridge CFTypeRef)s[@"registration_requested"])!=CFBooleanGetTypeID()||
        ![s[@"registration_requested"] boolValue]||[s[@"phase"] isEqual:@"OBSERVED"])){if(error)*error=invalid();return nil;}
    if(([@[@"ACCOUNT_BOUND",@"COMPLETE"] containsObject:s[@"phase"]]) && !uuid(s[@"owner"])){if(error)*error=invalid();return nil;}
    id ids=s[@"tutorial_ids"];
    if(![ids isKindOfClass:NSArray.class] || [ids count]>512 || [NSSet setWithArray:ids].count!=[ids count] ||
       (s[@"resource_manifest"] && !digest(s[@"resource_manifest"]))){if(error)*error=invalid();return nil;}
    for(id n in ids)if(!tutorialID(n)){if(error)*error=invalid();return nil;}
    // Schema1 ledgers from earlier batches had only completed tutorial IDs.
    // Preserve them and add an empty progress list in memory without rewriting.
    id progress=s[@"tutorial_progress"]?:@[];NSMutableSet *types=[NSMutableSet set];
    if(![progress isKindOfClass:NSArray.class]||[progress count]>128){if(error)*error=invalid();return nil;}
    for(id p in progress){if(!progressRecord(p)||[types containsObject:p[@"tutorial_type"]]||
      ([p[@"clear_state"] intValue]&&![ids containsObject:p[@"tutorial_type"]])){if(error)*error=invalid();return nil;}[types addObject:p[@"tutorial_type"]];}
    id registration=s[@"original_registration"];
    if(registration&&(![registration isKindOfClass:NSDictionary.class]||[registration count]!=2||
       ![registration[@"player_id"] isEqual:s[@"owner"]]||!match(registration[@"player_code"],@"^SAO-[A-F0-9]{20}$"))){if(error)*error=invalid();return nil;}
    id name=s[@"name_intent"];
    if(name&&(![name isKindOfClass:NSDictionary.class]||[name count]!=2||!nameText(name[@"display_name"])||!nameText(name[@"expected_name"])||!registration)){
      if(error)*error=invalid();return nil;}
    if(s[@"verified_name"]&&(!name||![s[@"verified_name"] isEqual:name[@"display_name"]])){if(error)*error=invalid();return nil;}
    NSMutableDictionary *normalized=[s mutableCopy];normalized[@"tutorial_progress"]=progress;_state=normalized;
  }return self;
}
- (BOOL)commit:(NSDictionary *)next error:(NSError **)error {
  NSData *data=[NSJSONSerialization dataWithJSONObject:next options:NSJSONWritingSortedKeys error:error];
  if(!data || data.length>16384)return NO;
  NSURL *parent=[_file URLByDeletingLastPathComponent];
  if(![NSFileManager.defaultManager createDirectoryAtURL:parent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error])return NO;
  NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IOS
  options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
  if(![data writeToURL:_file options:options error:error])return NO;
  [NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:_file.path error:nil];
  [_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];_state=[next copy];return YES;
}
- (BOOL)observeBeforeStartup:(BOOL)before credentialExists:(BOOL)credential gameDataExists:(BOOL)data formationExists:(BOOL)formation error:(NSError **)error {
  @synchronized(self){
    if(!before || credential || data || formation)return NO;
    if(_state)return YES;
    // Older enrollments keep their existing startup behavior. Only a namespace
    // proven empty before registration opts into the restored original flow.
    return [self startObservationWithInstallationVault:NO error:error];
  }
}
- (BOOL)startObservationWithInstallationVault:(BOOL)isolated error:(NSError **)error {
  NSMutableDictionary *next=[@{@"schema":@1,@"original_flow_revision":@1,@"enrollment":NSUUID.UUID.UUIDString.lowercaseString,
    @"phase":@"OBSERVED",@"tutorial_ids":@[],@"tutorial_progress":@[]} mutableCopy];
  if(isolated)next[@"installation_vault"]=@YES;
  return [self commit:next error:error];
}
- (BOOL)observeReinstallation:(NSError **)error {
  @synchronized(self){
    return !_state&&[self startObservationWithInstallationVault:YES error:error];
  }
}
- (BOOL)credentialWritten:(NSString *)fingerprint error:(NSError **)error {
  @synchronized(self){
    if(!_state || !digest(fingerprint))return NO;
    if(![_state[@"phase"] isEqual:@"OBSERVED"])return [_state[@"fingerprint"] isEqual:fingerprint];
    NSMutableDictionary *next=[_state mutableCopy];next[@"phase"]=@"CREDENTIAL_WRITTEN";next[@"fingerprint"]=fingerprint;return [self commit:next error:error];
  }
}
- (NSDictionary *)freshRegistrationState {
  @synchronized(self){return [_state copy];}
}
- (BOOL)recordRegistrationRequest:(NSString *)fingerprint enrollment:(NSString *)enrollment error:(NSError **)error {
  @synchronized(self){
    if(!_state||!digest(fingerprint)||![_state[@"enrollment"] isEqual:enrollment])return NO;
    if(![_state[@"phase"] isEqual:@"OBSERVED"])
      return [_state[@"fingerprint"] isEqual:fingerprint]&&[_state[@"registration_requested"] isEqual:@YES];
    NSMutableDictionary *next=[_state mutableCopy];next[@"phase"]=@"CREDENTIAL_WRITTEN";
    next[@"fingerprint"]=[fingerprint copy];next[@"registration_requested"]=@YES;
    return [self commit:next error:error];
  }
}
- (BOOL)bindOwner:(NSString *)owner fingerprint:(NSString *)fingerprint created:(BOOL)created error:(NSError **)error {
  @synchronized(self){
    if(!_state || !uuid(owner) || ![_state[@"fingerprint"] isEqual:fingerprint])return NO;
    if([_state[@"phase"] isEqual:@"ACCOUNT_BOUND"])return [_state[@"owner"] isEqual:owner];
    // Generic/legacy credentials cannot promote an existing account. A fresh
    // request saved BEFORE HTTP can recover its own lost creation response.
    if((!created&&![_state[@"registration_requested"] isEqual:@YES])||
       ![_state[@"phase"] isEqual:@"CREDENTIAL_WRITTEN"])return NO;
    NSMutableDictionary *next=[_state mutableCopy];next[@"phase"]=@"ACCOUNT_BOUND";next[@"owner"]=owner;return [self commit:next error:error];
  }
}
- (NSDictionary *)snapshotForOwner:(NSString *)owner {
  @synchronized(self){if(!uuid(owner) || ![_state[@"owner"] isEqual:owner] ||
      ![@[@"ACCOUNT_BOUND",@"COMPLETE"] containsObject:_state[@"phase"]])return nil;return [_state copy];}
}
- (BOOL)recordOriginalTutorial:(NSNumber *)tutorial owner:(NSString *)owner verifiedMasterIDs:(NSSet *)masterIDs error:(NSError **)error {
  @synchronized(self){
    if(![self snapshotForOwner:owner] || !tutorialID(tutorial) || ![masterIDs containsObject:tutorial])return NO;
    if([_state[@"tutorial_ids"] containsObject:tutorial])return YES;
    if([_state[@"phase"] isEqual:@"COMPLETE"] || [_state[@"tutorial_ids"] count]>=512)return NO;
    NSMutableArray *ids=[_state[@"tutorial_ids"] mutableCopy];[ids addObject:tutorial];[ids sortUsingSelector:@selector(compare:)];
    NSMutableDictionary *next=[_state mutableCopy];next[@"tutorial_ids"]=ids;
    NSMutableArray *progress=[(_state[@"tutorial_progress"]?:@[]) mutableCopy];
    for(NSUInteger i=0;i<progress.count;++i)if([progress[i][@"tutorial_type"] isEqual:tutorial]){
      NSMutableDictionary *p=[progress[i] mutableCopy];p[@"clear_state"]=@1;progress[i]=p;}
    next[@"tutorial_progress"]=progress;return [self commit:next error:error];
  }
}
- (BOOL)recordOriginalProgress:(NSDictionary *)progress owner:(NSString *)owner verifiedVersions:(NSDictionary *)versions error:(NSError **)error {
  @synchronized(self){
    if(![self snapshotForOwner:owner]||!progressRecord(progress)||![versions isKindOfClass:NSDictionary.class]||
       ![versions[progress[@"tutorial_type"]] isEqual:progress[@"tutorial_version"]])return NO;
    NSMutableArray *rows=[(_state[@"tutorial_progress"]?:@[]) mutableCopy];NSUInteger index=NSNotFound;
    for(NSUInteger i=0;i<rows.count;++i)if([rows[i][@"tutorial_type"] isEqual:progress[@"tutorial_type"]]){index=i;break;}
    if(index!=NSNotFound&&[rows[index] isEqual:progress])return YES;
    // A delayed start/step must never erase an already-completed guide. A new
    // version needs a separately verified migration, not silent re-enrollment.
    if([_state[@"phase"] isEqual:@"COMPLETE"]||[_state[@"tutorial_ids"] containsObject:progress[@"tutorial_type"]]||
       (index!=NSNotFound&&![rows[index][@"tutorial_version"] isEqual:progress[@"tutorial_version"]]))return NO;
    // A retried start or an older asynchronous step cannot rewind a guide.
    // Keep the last acknowledged step even if a newer request is still pending.
    if(index!=NSNotFound&&[progress[@"step"] longLongValue]<[rows[index][@"step"] longLongValue])return NO;
    if(index==NSNotFound){if(rows.count>=128)return NO;[rows addObject:[progress copy]];}else rows[index]=[progress copy];
    [rows sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"tutorial_type"] compare:b[@"tutorial_type"]];}];
    NSMutableDictionary *next=[_state mutableCopy];next[@"tutorial_progress"]=rows;
    if([progress[@"clear_state"] intValue]){NSMutableArray *ids=[_state[@"tutorial_ids"] mutableCopy];if(ids.count>=512)return NO;
      [ids addObject:progress[@"tutorial_type"]];[ids sortUsingSelector:@selector(compare:)];next[@"tutorial_ids"]=ids;}
    // Durable write precedes the native success acknowledgement.
    return [self commit:next error:error];
  }
}
- (BOOL)recordVerifiedResources:(NSString *)manifestDigest owner:(NSString *)owner error:(NSError **)error {
  @synchronized(self){if(![self snapshotForOwner:owner] || !digest(manifestDigest))return NO;
    NSMutableDictionary *next=[_state mutableCopy];next[@"resource_manifest"]=manifestDigest;return [self commit:next error:error];}
}
- (BOOL)recordOriginalRegistration:(NSDictionary *)receipt owner:(NSString *)owner error:(NSError **)error {
  @synchronized(self){
    // An ACCOUNT_BOUND ledger can only be produced from this enrollment's
    // saved fingerprint and an actual created=true registration response.
    // A later transport retry may correctly return created=false.
    if(![self snapshotForOwner:owner]||![receipt isKindOfClass:NSDictionary.class]||
      ![receipt[@"player_id"] isEqual:owner]||!match(receipt[@"player_code"],@"^SAO-[A-F0-9]{20}$")||
      ![receipt[@"created"] isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)receipt[@"created"])!=CFBooleanGetTypeID())return NO;
    NSDictionary *identity=@{@"player_id":owner,@"player_code":receipt[@"player_code"]};
    if(_state[@"original_registration"])return [_state[@"original_registration"] isEqual:identity];
    if(![_state[@"phase"] isEqual:@"ACCOUNT_BOUND"])return NO;
    NSMutableDictionary *next=[_state mutableCopy];next[@"original_registration"]=identity;return [self commit:next error:error];
  }
}
- (BOOL)completeOriginalTutorialForOwner:(NSString *)owner error:(NSError **)error {
  @synchronized(self){if(![self snapshotForOwner:owner])return NO;
    if([_state[@"phase"] isEqual:@"COMPLETE"])return YES;
    NSMutableDictionary *next=[_state mutableCopy];next[@"phase"]=@"COMPLETE";return [self commit:next error:error];}
}
- (BOOL)adoptDeviceTransferOwner:(NSDictionary *)owner fingerprint:(NSString *)fingerprint
  tutorial:(NSDictionary *)tutorial error:(NSError **)error {
  @synchronized(self){
    if(!_state||!uuid(owner[@"player_id"])||!match(owner[@"player_code"],@"^SAO-[A-F0-9]{20}$")||
       !digest(fingerprint)||![tutorial isKindOfClass:NSDictionary.class]){
      if(error)*error=invalid();return NO;
    }
    if(![_state[@"phase"]isEqual:@"OBSERVED"]){
      BOOL same=[_state[@"original_registration"]isEqual:owner]&&[_state[@"fingerprint"]isEqual:fingerprint]&&
        [_state[@"device_transfer"]isEqual:@YES];
      if(!same&&error)*error=invalid();
      return same;
    }
    NSArray *ids=tutorial[@"ids"],*progress=tutorial[@"progress"];
    id complete=tutorial[@"complete"];
    if(![ids isKindOfClass:NSArray.class]||ids.count>512||[NSSet setWithArray:ids].count!=ids.count||
       ![progress isKindOfClass:NSArray.class]||progress.count>128||
       !complete||CFGetTypeID((__bridge CFTypeRef)complete)!=CFBooleanGetTypeID()){
      if(error)*error=invalid();return NO;
    }
    for(id identifier in ids)if(!tutorialID(identifier)){if(error)*error=invalid();return NO;}
    NSMutableSet *types=[NSMutableSet set];
    for(id row in progress){
      if(!progressRecord(row)||[types containsObject:row[@"tutorial_type"]]||
         ([row[@"clear_state"]boolValue]&&![ids containsObject:row[@"tutorial_type"]])){
        if(error)*error=invalid();return NO;
      }
      [types addObject:row[@"tutorial_type"]];
    }
    NSMutableDictionary *next=[_state mutableCopy];
    next[@"owner"]=owner[@"player_id"];
    next[@"fingerprint"]=fingerprint;
    next[@"phase"]=[complete boolValue]?@"COMPLETE":@"ACCOUNT_BOUND";
    next[@"original_registration"]=owner;
    next[@"original_flow_revision"]=@1;
    next[@"tutorial_ids"]=ids;
    next[@"tutorial_progress"]=progress;
    next[@"device_transfer"]=@YES;
    return [self commit:next error:error];
  }
}
- (BOOL)recordNameIntent:(NSString *)name expectedName:(NSString *)expected owner:(NSString *)owner error:(NSError **)error {
  @synchronized(self){
    if(![self snapshotForOwner:owner]||![_state[@"phase"] isEqual:@"ACCOUNT_BOUND"]||!_state[@"original_registration"]||!nameText(name)||!nameText(expected))return NO;
    NSDictionary *intent=@{@"display_name":name,@"expected_name":expected};
    if(_state[@"name_intent"])return [_state[@"name_intent"] isEqual:intent];
    NSMutableDictionary *next=[_state mutableCopy];next[@"name_intent"]=intent;return [self commit:next error:error];
  }
}
- (BOOL)recordVerifiedName:(NSString *)name owner:(NSString *)owner error:(NSError **)error {
  @synchronized(self){
    if(![self snapshotForOwner:owner]||![_state[@"name_intent"][@"display_name"] isEqual:name])return NO;
    if(_state[@"verified_name"])return [_state[@"verified_name"] isEqual:name];
    if(![_state[@"phase"] isEqual:@"ACCOUNT_BOUND"])return NO;
    NSMutableDictionary *next=[_state mutableCopy];next[@"verified_name"]=name;return [self commit:next error:error];
  }
}
@end
