#import "SAOStartupSaveInspection.h"
static BOOL matches(NSString *s,NSString *pattern){return [s rangeOfString:pattern options:NSRegularExpressionSearch].location!=NSNotFound;}
NSDictionary *SAOInspectStartupSave(NSURL *documents,NSURL *support,NSURL *cache,NSDictionary *preferences,NSString *bundle){
 NSFileManager *fm=NSFileManager.defaultManager;
 __block BOOL readable=YES,legacy=NO,native=NO,onlyNativeDefaults=NO;
 __block NSUInteger recognized=0;
 NSMutableDictionary *unknown=[@{@"documents":@0,@"support":@0,@"cache":@0,@"bridge_state":@0,@"preferences":@0}mutableCopy];
 void(^bad)(NSString *)=^(NSString *area){unknown[area]=@([unknown[area]unsignedIntegerValue]+1);};
 // Each approved leaf has a fixed role; no wildcard exemption for game saves.
 NSSet *sdkPrefs=[NSSet setWithArray:@[@"SKPurchaseIntentUpdatesLastChecked",@"adj_adservices_tracked",@"adj_install_tracked",@"com.facebook.sdk.kits.bitmask",@"com.facebook.sdk:FBSDKSettingsBitmask",@"AppleLanguages",@"AppleLocale",@"AppleInterfaceStyle"]];
 for(id key in preferences){if([key isKindOfClass:NSString.class]&&[sdkPrefs containsObject:key])recognized++;else bad(@"preferences");}
 // Missing directories are normal on first launch; errors and symbolic links are not.
 NSArray *(^list)(NSURL *)=^NSArray *(NSURL *url){
  if(!url.isFileURL){readable=NO;return nil;}
  NSError *error=nil;NSDictionary *attributes=[fm attributesOfItemAtPath:url.path error:&error];
  if(!attributes){if(![error.domain isEqual:NSCocoaErrorDomain]||(error.code!=NSFileNoSuchFileError&&error.code!=NSFileReadNoSuchFileError))readable=NO;return nil;}
  if(![attributes[NSFileType]isEqual:NSFileTypeDirectory]||![url.URLByResolvingSymlinksInPath.path isEqual:url.URLByStandardizingPath.path]){readable=NO;return nil;}
  NSArray *names=[fm contentsOfDirectoryAtPath:url.path error:&error];if(!names)readable=NO;return names;
 };
 BOOL(^leaf)(NSURL *,BOOL)=^BOOL(NSURL *url,BOOL directory){
  NSDictionary *a=[fm attributesOfItemAtPath:url.path error:nil];
  return [a[NSFileType]isEqual:(directory?NSFileTypeDirectory:NSFileTypeRegular)]&&[url.URLByResolvingSymlinksInPath.path isEqual:url.URLByStandardizingPath.path];
 };
 for(NSString *name in list(documents)){
  NSURL *url=[documents URLByAppendingPathComponent:name];
  BOOL known=([name isEqual:@"SAOMD-iOS-Diagnostics.json"]&&leaf(url,NO))||([name isEqual:@".SmatBeat"]&&leaf(url,YES));
  if(known)recognized++;else bad(@"documents");
 }
 for(NSString *name in list(support)){
  NSURL *url=[support URLByAppendingPathComponent:name];
  if([name isEqual:@"SAOMDOnline"]){
   for(NSString *child in list(url)){
    if([@[@"startup-ledger-v1.json",@"device-transfer-pending-v1.json"] containsObject:child]&&
       leaf([url URLByAppendingPathComponent:child],NO))recognized++;else bad(@"bridge_state");
   }
  }else if([name isEqual:@"SAOMDResources"]){
   // Download-only cache namespaces, never native account/formation storage.
   // Unknown children, files and links still deny fresh enrollment. Actual
   // resource contents remain hash-verified by their individual loaders.
   if(!leaf(url,YES)){bad(@"support");continue;}
   for(NSString *child in list(url)){
    if([@[@"ios-v8-en-1",@"ios-scout-art-1",@"original-startup-ui-v1"]containsObject:child]&&leaf([url URLByAppendingPathComponent:child],YES))recognized++;
    else bad(@"support");
   }
  }else if([name isEqual:@"memories"]){
   // Resources may initialize directories/certificate; encrypted app_data is a SAVE.
   for(NSString *child in list(url)){
    NSURL *json=[url URLByAppendingPathComponent:child];
    if(![child isEqual:@"json"]){bad(@"support");continue;}
    for(NSString *entry in list(json)){
     NSURL *item=[json URLByAppendingPathComponent:entry];
     if([entry isEqual:@"cacert.pem"]&&leaf(item,NO)){recognized++;continue;}
     if([entry isEqual:@"app_data"]){
      NSArray *files=list(item);
      if(files.count){
       native=YES;bad(@"support");
       // Report this shape separately. It is still game data without an
       // existing ledger that proves the installation started empty.
       onlyNativeDefaults=[files isEqualToArray:@[@"user_default"]]&&leaf([item URLByAppendingPathComponent:@"user_default"],NO);
      }else recognized++;
     }else bad(@"support");
    }
   }
  }else if([name isEqual:@"download"]){
   if(list(url).count)bad(@"support");else recognized++;
  }else{
   BOOL dir=[name isEqual:@"Adjust"];
   BOOL file=[@[@"payment_log.db",@"payment_log.db-wal",@"payment_log.db-shm"]containsObject:name]||matches(name,@"^[0-9]{15}[a-f0-9]{32}\\.fingerprint$")||matches(name,@"^[0-9]{15}\\.oa-cnlzrag\\.oa-cnlzrag-hf\\.jevtugsylre\\.arg\\.txt$");
   if((dir&&leaf(url,YES))||(file&&leaf(url,NO)))recognized++;else bad(@"support");
  }
 }
 NSSet *systemCaches=[NSSet setWithArray:@[@"com.apple.dyld",@"WebKit",@"com.apple.WebKit.GPU",@"com.apple.WebKit.Networking",@"com.plausiblelabs.crashreporter.data"]];
 NSSet *urlCache=[NSSet setWithArray:@[@"com.apple.metal",@"com.apple.opengl",@"com.apple.metalfe",@"fsCachedData"]];
 NSSet *systemCacheFiles=[NSSet setWithArray:@[@"kwlist.dat",@"restriction.dat"]];
 NSSet *urlCacheFiles=[NSSet setWithArray:@[@"Cache.db",@"Cache.db-wal",@"Cache.db-shm"]];
 for(NSString *name in list(cache)){
  NSURL *url=[cache URLByAppendingPathComponent:name];
  if([name isEqual:@"UserDefault.xml"]){legacy=YES;bad(@"cache");}
  else if([name isEqual:bundle]){
   for(NSString *entry in list(url)){
    NSURL *item=[url URLByAppendingPathComponent:entry];
    if(([urlCache containsObject:entry]&&leaf(item,YES))||([urlCacheFiles containsObject:entry]&&leaf(item,NO)))recognized++;else bad(@"cache");
   }
  }else if(([systemCaches containsObject:name]&&leaf(url,YES))||([systemCacheFiles containsObject:name]&&leaf(url,NO)))recognized++;
  else bad(@"cache");
 }
 NSUInteger total=0;for(NSNumber *count in unknown.allValues)total+=count.unsignedIntegerValue;
 return @{@"game_data_exists":@((BOOL)(!readable||total!=0)),@"formation_exists":@((BOOL)(preferences[@"OfflinePartyId"]!=nil)),
  @"native_defaults_only":@((BOOL)(readable&&onlyNativeDefaults&&total==1)),
  @"save_inspection":@{@"schema":@1,@"readable":@(readable),@"unknown_entry_counts":unknown,@"recognized_initialization_entries":@(recognized),@"legacy_xml_present":@(legacy),@"native_app_data_present":@(native)}};
}
