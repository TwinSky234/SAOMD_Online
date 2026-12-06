#import "SAOExistingSaveArchive.h"
#import "SAOExistingOwnedSaveValidation.h"
#import <CommonCrypto/CommonDigest.h>
#import <TargetConditionals.h>
static const NSUInteger limit=32*1024*1024;
static BOOL match(id s,NSString *p){return [s isKindOfClass:NSString.class]&&[s rangeOfString:p options:NSRegularExpressionSearch].location!=NSNotFound;}
static BOOL enrollmentID(id s){return match(s,@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$");}
static NSString *sha(NSData *data){unsigned char out[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,out);NSMutableString *s=[NSMutableString string];for(unsigned i=0;i<sizeof(out);++i)[s appendFormat:@"%02x",out[i]];return s;}
static NSError *failure(void){return [NSError errorWithDomain:@"org.saomd.existing-save" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Existing save archive unavailable or changed; enrollment remains disabled"}];}
static NSData *encode(id value){if(!value||![NSPropertyListSerialization propertyList:value isValidForFormat:NSPropertyListBinaryFormat_v1_0])return nil;return [NSPropertyListSerialization dataWithPropertyList:value format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];}
static id decode(NSData *data){return data?[NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:nil error:nil]:nil;}
static BOOL identifier(id n,BOOL zero){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]>=(zero?0:1)&&[n doubleValue]<=INT32_MAX&&[n doubleValue]==[n longLongValue];}
static BOOL validFormation(NSDictionary *f){
  if(![f isKindOfClass:NSDictionary.class]||f.count!=6||![f[@"schema"]isEqual:@1]||
     ![f[@"scope"]isEqual:@"build609-native-formation-witness"]||
     !match(f[@"native_owner"],@"^(0|[1-9][0-9]{0,19})$")||!match(f[@"formation_digest"],@"^[a-f0-9]{64}$")||
     ![f[@"formations"]isKindOfClass:NSArray.class]||!identifier(f[@"selected_formation"],NO))return NO;
  NSString *owner=f[@"native_owner"];if(owner.length==20&&[owner compare:@"18446744073709551615"]==NSOrderedDescending)return NO;
  NSArray *rows=f[@"formations"];if(!rows.count||rows.count>128)return NO;
  NSMutableSet *ids=[NSMutableSet set];BOOL selected=NO;
  for(id row in rows){
    if(![row isKindOfClass:NSDictionary.class]||[row count]!=3||!identifier(row[@"id"],NO)||[ids containsObject:row[@"id"]])return NO;
    [ids addObject:row[@"id"]];
    for(NSString *key in @[@"characters",@"assists"]){id slots=row[key];if(![slots isKindOfClass:NSArray.class]||[slots count]!=3)return NO;
      NSMutableSet *members=[NSMutableSet set];for(id n in slots){if(!identifier(n,YES)||([n longLongValue]&&[members containsObject:n]))return NO;if([n longLongValue])[members addObject:n];}}
    if([row[@"id"]isEqual:f[@"selected_formation"]]){if(![row[@"characters"][0]longLongValue])return NO;selected=YES;}
  }
  if(!selected)return NO;
  NSMutableDictionary *body=[f mutableCopy];[body removeObjectForKey:@"formation_digest"];
  NSData *data=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];
  return data&&[sha(data)isEqual:f[@"formation_digest"]];
}
static BOOL validEquipment(NSDictionary *e,NSDictionary *formation){
  if(![e isKindOfClass:NSDictionary.class]||e.count!=8||![e[@"schema"]isEqual:@2]||
     ![e[@"scope"]isEqual:@"build609-native-equipment-assignment-witness"]||![e[@"complete_equipment_export"]isEqual:@NO]||
     ![e[@"native_owner"]isEqual:formation[@"native_owner"]]||!match(e[@"equipment_digest"],@"^[a-f0-9]{64}$")||
     ![e[@"owned_equipment_ids"]isKindOfClass:NSArray.class]||! [e[@"assignments"]isKindOfClass:NSArray.class]||![e[@"records"]isKindOfClass:NSArray.class])return NO;
  NSArray *owned=e[@"owned_equipment_ids"],*rows=e[@"assignments"];if(owned.count>10000||!rows.count||rows.count>10000)return NO;
  NSMutableSet *ids=[NSMutableSet set],*characters=[NSMutableSet set];
  for(id n in owned){if(!identifier(n,NO)||[ids containsObject:n])return NO;[ids addObject:n];}
  NSArray *records=e[@"records"];if(records.count!=owned.count)return NO;NSMutableSet *recordIDs=[NSMutableSet set];
  for(id row in records){if(![row isKindOfClass:NSDictionary.class]||[row count]!=4||!identifier(row[@"id"],NO)||!identifier(row[@"master_equipment_id"],NO)||
      !identifier(row[@"level"],NO)||[row[@"level"]longLongValue]>1000||![ids containsObject:row[@"id"]]||[recordIDs containsObject:row[@"id"]]||
      ![row[@"favorite"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)row[@"favorite"])!=CFBooleanGetTypeID())return NO;
    [recordIDs addObject:row[@"id"]];}
  for(id row in rows){if(![row isKindOfClass:NSDictionary.class]||[row count]!=2||!identifier(row[@"character"],NO)||
      [characters containsObject:row[@"character"]]||![row[@"equipment"]isKindOfClass:NSArray.class]||[row[@"equipment"]count]!=3)return NO;
    [characters addObject:row[@"character"]];for(id n in row[@"equipment"])if(!identifier(n,YES)||([n longLongValue]&&![ids containsObject:n]))return NO;
  }
  for(id row in formation[@"formations"])for(NSString *key in @[@"characters",@"assists"])for(id n in row[key])
    if([n longLongValue]&&![characters containsObject:n])return NO;
  NSMutableDictionary *body=[e mutableCopy];[body removeObjectForKey:@"equipment_digest"];
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];return bytes&&[sha(bytes)isEqual:e[@"equipment_digest"]];
}
static BOOL validUserInfo(NSDictionary *u,NSDictionary *formation){
  if(![u isKindOfClass:NSDictionary.class]||u.count!=22||![u[@"schema"]isEqual:@1]||
     ![u[@"scope"]isEqual:@"build609-native-user-info-witness"]||![u[@"complete_account_export"]isEqual:@NO]||
     ![u[@"native_owner"]isEqual:formation[@"native_owner"]]||![u[@"current_party_id"]isEqual:formation[@"selected_formation"]]||
     !match(u[@"guild_id"],@"^(0|[1-9][0-9]{0,19})$")||!match(u[@"user_info_digest"],@"^[a-f0-9]{64}$"))return NO;
  NSString *guild=u[@"guild_id"];if(guild.length==20&&[guild compare:@"18446744073709551615"]==NSOrderedDescending)return NO;
  for(NSString *key in @[@"name",@"comment"]){id text=u[key];if(![text isKindOfClass:NSString.class]||[text lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096)return NO;}
  if(![u[@"name"]length])return NO;
  for(NSString *key in @[@"rank_point",@"rank",@"max_following_count",@"party_capacity",@"current_party_id",@"gold",@"max_equipment_count",
      @"level_rank_point",@"necessary_rank_point",@"bond_point",@"main_title_id",@"sub_title_id",@"max_follower_count",@"dungeon_challenge_point"])
    if(!identifier(u[key],![key isEqual:@"rank"]&&![key isEqual:@"current_party_id"]))return NO;
  NSMutableDictionary *body=[u mutableCopy];[body removeObjectForKey:@"user_info_digest"];
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];return bytes&&[sha(bytes)isEqual:u[@"user_info_digest"]];
}
static BOOL validTutorial(NSDictionary *t,NSDictionary *formation){
 if(![t isKindOfClass:NSDictionary.class]||t.count!=6||![t[@"schema"]isEqual:@1]||
  ![t[@"scope"]isEqual:@"build609-native-tutorial-cache-witness"]||![t[@"complete_progress_export"]isEqual:@NO]||
  ![t[@"native_owner"]isEqual:formation[@"native_owner"]]||![t[@"records"]isKindOfClass:NSArray.class]||[t[@"records"]count]>4096)return NO;
 unsigned long long previous=0;BOOL first=YES;
 for(id r in t[@"records"]){if(![r isKindOfClass:NSDictionary.class]||[r count]!=4)return NO;
  for(NSString *key in @[@"tutorial_type",@"tutorial_version",@"step"]){id n=r[key];
   if(![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||[n doubleValue]<0||[n doubleValue]>UINT32_MAX||[n doubleValue]!=[n unsignedLongLongValue])return NO;}
  id clear=r[@"clear_state"];if(![clear isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)clear)!=CFBooleanGetTypeID())return NO;
  unsigned long long type=[r[@"tutorial_type"]unsignedLongLongValue];if(!first&&type<=previous)return NO;first=NO;previous=type;
 }
 NSMutableDictionary *body=[t mutableCopy];[body removeObjectForKey:@"tutorial_digest"];
 NSData *bytes=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];return bytes&&[sha(bytes)isEqual:t[@"tutorial_digest"]];
}
static BOOL questNumber(id n,long long low,unsigned long long high){
 return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue];
}
static BOOL questTime(id value){
 if(!match(value,@"^(0|[1-9][0-9]*|-[1-9][0-9]*)$"))return NO;
 NSString *text=value;BOOL negative=[text hasPrefix:@"-"];NSString *digits=negative?[text substringFromIndex:1]:text;
 NSString *bound=negative?@"9223372036854775808":@"9223372036854775807";
 return digits.length<19||(digits.length==19&&[digits compare:bound]!=NSOrderedDescending);
}
static BOOL validQuests(NSDictionary *q,NSDictionary *formation){
 if(![q isKindOfClass:NSDictionary.class]||q.count!=6||![q[@"schema"]isEqual:@1]||![q[@"scope"]isEqual:@"build609-native-quest-cache-witness"]||
  ![q[@"complete_progress_export"]isEqual:@NO]||![q[@"native_owner"]isEqual:formation[@"native_owner"]]||![q[@"groups"]isKindOfClass:NSArray.class]||[q[@"groups"]count]>4096)return NO;
 NSString *previous=nil;NSUInteger total=0;
 for(id g in q[@"groups"]){if(![g isKindOfClass:NSDictionary.class]||[g count]!=2||!match(g[@"cache_key"],@"^(0|[1-9][0-9]{0,9})_(0|[1-9][0-9]{0,9})_(0|[1-9][0-9]{0,9})$")||![g[@"records"]isKindOfClass:NSArray.class])return NO;
  NSString *key=g[@"cache_key"];for(NSString *part in [key componentsSeparatedByString:@"_"])if(part.longLongValue>UINT32_MAX)return NO;
  if(previous&&[previous compare:key]!=NSOrderedAscending)return NO;previous=key;
  NSMutableSet *ids=[NSMutableSet set];
  for(id r in g[@"records"]){if(++total>50000||![r isKindOfClass:NSDictionary.class]||[r count]!=12||!questNumber(r[@"quest_key"],1,UINT32_MAX)||
    !questNumber(r[@"level"],0,255)||!questNumber(r[@"clear_rank"],0,255)||![r[@"playable"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)r[@"playable"])!=CFBooleanGetTypeID()||
    !questTime(r[@"opened_at"])||!questTime(r[@"closed_at"])||![r[@"objectives"]isKindOfClass:NSArray.class]||[r[@"objectives"]count]>256)return NO;
   for(NSString *field in @[@"play_count",@"clear_count",@"play_count_in_day",@"campaign_id",@"remaining_time"])if(!questNumber(r[field],INT32_MIN,INT32_MAX))return NO;
   NSString *identity=[NSString stringWithFormat:@"%@_%@",r[@"quest_key"],r[@"level"]];if([ids containsObject:identity])return NO;[ids addObject:identity];
   NSInteger last=-1;for(id o in r[@"objectives"]){if(![o isKindOfClass:NSDictionary.class]||[o count]!=2||!questNumber(o[@"id"],0,255)||[o[@"id"]integerValue]<=last||
     ![o[@"cleared"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)o[@"cleared"])!=CFBooleanGetTypeID())return NO;last=[o[@"id"]integerValue];}
  }
 }
 NSMutableDictionary *body=[q mutableCopy];[body removeObjectForKey:@"quest_digest"];
 NSData *bytes=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];return bytes&&[sha(bytes)isEqual:q[@"quest_digest"]];
}
@implementation SAOExistingSaveArchive { NSURL *_directory; }
- (instancetype)initWithDirectory:(NSURL *)directory{if((self=[super init])){if(!directory.isFileURL)return nil;_directory=[directory copy];}return self;}
- (NSURL *)file:(NSString *)enrollment{return [_directory URLByAppendingPathComponent:[enrollment stringByAppendingString:@".plist"]];}
- (BOOL)directorySafe:(NSError **)error{
  NSFileManager *fm=NSFileManager.defaultManager;
  if(![fm createDirectoryAtURL:_directory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error])return NO;
  // An archive directory must not redirect preservation writes through a link.
  if(![[_directory URLByResolvingSymlinksInPath].path isEqual:_directory.URLByStandardizingPath.path])return NO;
  return YES;
}
- (NSDictionary *)readEnrollment:(NSString *)enrollment error:(NSError **)error{
  if(!enrollmentID(enrollment)||!_directory||![_directory.URLByResolvingSymlinksInPath.path isEqual:_directory.URLByStandardizingPath.path]){if(error)*error=failure();return nil;}
  NSURL *file=[self file:enrollment];NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:error];
  if(![attrs[NSFileType]isEqual:NSFileTypeRegular]||[attrs fileSize]>limit){if(error)*error=failure();return nil;}
  NSData *bytes=[NSData dataWithContentsOfURL:file options:0 error:error];id envelope=bytes?decode(bytes):nil;
  if(![envelope isKindOfClass:NSDictionary.class]||[envelope count]!=3||![envelope[@"schema"]isEqual:@1]||
     ![envelope[@"payload"]isKindOfClass:NSData.class]||![sha(envelope[@"payload"])isEqual:envelope[@"sha256"]]){if(error)*error=failure();return nil;}
  id body=decode(envelope[@"payload"]);
  if(![body isKindOfClass:NSDictionary.class]||[body count]!=14||![body[@"schema"]isEqual:@5]||
     ![body[@"enrollment"]isEqual:enrollment]||![body[@"scope"]isEqual:@"local-build609-save-preservation"]||
     ![body[@"complete_account_export"]isEqual:@NO]||![body[@"domain"]isKindOfClass:NSString.class]||
     ![body[@"preferences"]isKindOfClass:NSDictionary.class]||![body[@"legacy_xml"]isKindOfClass:NSData.class]||!validFormation(body[@"formation"])||!validTutorial(body[@"tutorial"],body[@"formation"])||!validQuests(body[@"quests"],body[@"formation"])||!validEquipment(body[@"equipment"],body[@"formation"])||!validUserInfo(body[@"user_info"],body[@"formation"])||!SAOExistingOwnedSaveValid(body[@"characters"],body[@"inventory"],body[@"formation"],body[@"equipment"])){
    if(error)*error=failure();return nil;
  }
  return body;
}
- (NSDictionary *)preserveEnrollment:(NSString *)enrollment domain:(NSString *)domain
                        preferences:(NSDictionary *(^)(void))preferences legacyXML:(NSData *(^)(void))legacyXML
                          formation:(NSDictionary *(^)(void))formation equipment:(NSDictionary *(^)(void))equipment userInfo:(NSDictionary *(^)(void))userInfo
                         characters:(NSDictionary *(^)(void))characters inventory:(NSDictionary *(^)(void))inventory tutorial:(NSDictionary *(^)(void))tutorial quests:(NSDictionary *(^)(void))quests error:(NSError **)error{
  @synchronized(self){
    if(!NSThread.isMainThread||!enrollmentID(enrollment)||!match(domain,@"^[A-Za-z0-9][A-Za-z0-9.-]{0,199}$")||!preferences||!legacyXML||!formation||!equipment||!userInfo||!characters||!inventory||!tutorial||!quests){if(error)*error=failure();return nil;}
    // Serialize immediately: shallow mutable dictionaries cannot serve as a
    // stable before/after witness. No global/registration defaults are read.
    NSDictionary *prefs=decode(encode(preferences()));NSDictionary *party=decode(encode(formation()));NSData *xml=[legacyXML() copy]?:[NSData data];
    NSDictionary *gear=decode(encode(equipment()));
    NSDictionary *profile=decode(encode(userInfo()));
    NSDictionary *roster=decode(encode(characters())),*balances=decode(encode(inventory())),*progress=decode(encode(tutorial())),*questProgress=decode(encode(quests()));
    if(![prefs isKindOfClass:NSDictionary.class]||!validFormation(party)||!validEquipment(gear,party)||!validUserInfo(profile,party)||!SAOExistingOwnedSaveValid(roster,balances,party,gear)||!validTutorial(progress,party)||!validQuests(questProgress,party)||xml.length>limit){if(error)*error=failure();return nil;}
    NSDictionary *body=@{@"schema":@5,@"scope":@"local-build609-save-preservation",@"complete_account_export":@NO,
      @"enrollment":enrollment,@"domain":domain,@"preferences":prefs,@"legacy_xml":xml,@"formation":party,@"equipment":gear,@"user_info":profile,@"characters":roster,@"inventory":balances,@"tutorial":progress,@"quests":questProgress};
    NSData *payload=encode(body);if(!payload||payload.length>limit/2){if(error)*error=failure();return nil;}
    if(![self directorySafe:error]){if(error)*error=failure();return nil;}
    NSURL *file=[self file:enrollment];NSFileManager *fm=NSFileManager.defaultManager;
    if([fm fileExistsAtPath:file.path]){
      NSDictionary *old=[self readEnrollment:enrollment error:error];
      if(![old isEqual:body]){if(error)*error=failure();return nil;}
    }else{
      NSData *bytes=encode(@{@"schema":@1,@"sha256":sha(payload),@"payload":payload});
      NSURL *temporary=[_directory URLByAppendingPathComponent:[@"pending-" stringByAppendingString:NSUUID.UUID.UUIDString]];
      BOOL written=[bytes writeToURL:temporary options:NSDataWritingWithoutOverwriting error:error];
      if(written)written=[fm setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:temporary.path error:error];
#if TARGET_OS_IPHONE
      if(written)written=[fm setAttributes:@{NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication} ofItemAtPath:temporary.path error:error];
#endif
      if(written)written=[fm moveItemAtURL:temporary toURL:file error:error]; // No replacement, including another instance's concurrent archive.
      if(!written){[fm removeItemAtURL:temporary error:nil];return nil;}
    }
    NSDictionary *saved=[self readEnrollment:enrollment error:error];
    if(![saved isEqual:body]||![prefs isEqual:preferences()]||![party isEqual:formation()]||![gear isEqual:equipment()]||![profile isEqual:userInfo()]||![roster isEqual:characters()]||![balances isEqual:inventory()]||![progress isEqual:tutorial()]||![questProgress isEqual:quests()]||![xml isEqual:(legacyXML()?:[NSData data])]){if(error)*error=failure();return nil;}
    return saved;
  }
}
@end
