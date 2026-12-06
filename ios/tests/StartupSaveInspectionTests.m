#import "../backend/SAOStartupSaveInspection.h"
#include <stdio.h>
#include <stdlib.h>
static unsigned checks;
#define require(x) do{if(!(x)){fprintf(stderr,"save inspection assertion %u failed\n",__LINE__);abort();}checks++;}while(0)
static void put(NSURL *root,NSString *path,BOOL directory){
 NSURL *url=[root URLByAppendingPathComponent:path];NSFileManager *fm=NSFileManager.defaultManager;
 require([fm createDirectoryAtURL:directory?url:url.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]);
 if(!directory)require([[@"unchanged sentinel" dataUsingEncoding:NSUTF8StringEncoding]writeToURL:url atomically:YES]);
}
int main(){@autoreleasepool{
 NSFileManager *fm=NSFileManager.defaultManager;
 NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory()stringByAppendingPathComponent:NSUUID.UUID.UUIDString]isDirectory:YES].URLByResolvingSymlinksInPath;
 NSURL *docs=[root URLByAppendingPathComponent:@"Documents"],*support=[root URLByAppendingPathComponent:@"Support"],*cache=[root URLByAppendingPathComponent:@"Caches"];
 NSString *bundle=@"org.saomd.revival.private.startup3.AB12CD34EF";
 NSDictionary *(^inspect)(NSDictionary *)=^NSDictionary *(NSDictionary *p){return SAOInspectStartupSave(docs,support,cache,p,bundle);};
 require(![inspect(@{})[@"game_data_exists"]boolValue]);
 put(support,@"SAOMDResources/ios-v8-en-1",YES);put(support,@"SAOMDResources/original-startup-ui-v1",YES);put(support,@"SAOMDResources/ios-scout-art-1",YES);
 require(![inspect(@{})[@"game_data_exists"]boolValue]);
 put(support,@"SAOMDResources/unrecognized-save",NO);require([inspect(@{})[@"game_data_exists"]boolValue]);
 require([fm removeItemAtURL:[support URLByAppendingPathComponent:@"SAOMDResources/unrecognized-save"]error:nil]);
 for(NSString *path in @[@"Documents/.SmatBeat",@"Support/Adjust",@"Support/download",@"Support/memories/json/app_data",@"Caches/com.apple.dyld",@"Caches/WebKit",@"Caches/com.apple.WebKit.GPU",@"Caches/com.apple.WebKit.Networking",@"Caches/com.plausiblelabs.crashreporter.data"]){put(root,path,YES);}
 for(NSString *path in @[@"Documents/SAOMD-iOS-Diagnostics.json",@"Support/payment_log.db",@"Support/memories/json/cacert.pem",@"Support/839542950962827.oa-cnlzrag.oa-cnlzrag-hf.jevtugsylre.arg.txt",@"Support/839542950962827fae1b7818b754d38ad0e4d42fbc99397.fingerprint",@"Caches/kwlist.dat"]){put(root,path,NO);}
 put(cache,[bundle stringByAppendingString:@"/com.apple.metal"],YES);
 put(cache,[bundle stringByAppendingString:@"/Cache.db"],NO);
 put(cache,@"restriction.dat",NO);
 NSDictionary *sdk=@{@"SKPurchaseIntentUpdatesLastChecked":@123,@"adj_adservices_tracked":@YES,@"adj_install_tracked":@YES,@"com.facebook.sdk.kits.bitmask":@3,@"com.facebook.sdk:FBSDKSettingsBitmask":@3};
 NSDictionary *result=inspect(sdk);require(CFGetTypeID((__bridge CFTypeRef)result[@"game_data_exists"])==CFBooleanGetTypeID());require(CFGetTypeID((__bridge CFTypeRef)result[@"formation_exists"])==CFBooleanGetTypeID());require(![result[@"game_data_exists"]boolValue]);require([result[@"save_inspection"][@"readable"]boolValue]);
 require([result[@"save_inspection"][@"recognized_initialization_entries"]unsignedIntegerValue]>=15);
 NSURL *sentinel=[support URLByAppendingPathComponent:@"payment_log.db"];NSData *before=[NSData dataWithContentsOfURL:sentinel];
 require([before isEqual:[NSData dataWithContentsOfURL:sentinel]]);
 for(NSString *key in @[@"OfflinePartyId",@"PlayerId",@"unknown_saved_account"]){
  NSMutableDictionary *p=[sdk mutableCopy];p[key]=@2;result=inspect(p);require([result[@"game_data_exists"]boolValue]);
  if([key isEqual:@"OfflinePartyId"])require([result[@"formation_exists"]boolValue]);
 }
 // The current blocked pilot wrote this encrypted native save after launch.
 put(support,@"memories/json/app_data/user_default",NO);result=inspect(sdk);
 require([result[@"game_data_exists"]boolValue]&&[result[@"save_inspection"][@"native_app_data_present"]boolValue]);
 require([result[@"native_defaults_only"]boolValue]);
 put(support,@"memories/json/app_data/owned_profile",NO);
 require(![inspect(sdk)[@"native_defaults_only"]boolValue]);
 require([fm removeItemAtURL:[support URLByAppendingPathComponent:@"memories/json/app_data/owned_profile"]error:nil]);
 NSData *saved=[NSData dataWithContentsOfURL:[support URLByAppendingPathComponent:@"memories/json/app_data/user_default"]];
 require([saved isEqual:[@"unchanged sentinel" dataUsingEncoding:NSUTF8StringEncoding]]);
 require([fm removeItemAtURL:[support URLByAppendingPathComponent:@"memories/json/app_data/user_default"]error:nil]);
 require(![inspect(sdk)[@"game_data_exists"]boolValue]);
 put(cache,@"UserDefault.xml",NO);result=inspect(sdk);
 require([result[@"game_data_exists"]boolValue]&&[result[@"save_inspection"][@"legacy_xml_present"]boolValue]);
 require([fm removeItemAtURL:[cache URLByAppendingPathComponent:@"UserDefault.xml"]error:nil]);
 for(NSArray *entry in @[@[docs,@"player.json"],@[support,@"account.db"],@[cache,@"formation.bin"]]){
  NSURL *dir=entry[0];NSString *name=entry[1];put(dir,name,NO);require([inspect(sdk)[@"game_data_exists"]boolValue]);
  require([fm removeItemAtURL:[dir URLByAppendingPathComponent:name]error:nil]);
 }
 // An approved name cannot conceal a different kind or symbolic link.
 NSURL *adjust=[support URLByAppendingPathComponent:@"Adjust"];
 require([fm removeItemAtURL:adjust error:nil]);put(support,@"Adjust",NO);require([inspect(sdk)[@"game_data_exists"]boolValue]);
 require([fm removeItemAtURL:adjust error:nil]);
 require([fm createSymbolicLinkAtURL:adjust withDestinationURL:docs error:nil]);require([inspect(sdk)[@"game_data_exists"]boolValue]);
 require([before isEqual:[NSData dataWithContentsOfURL:sentinel]]);
 require([fm removeItemAtURL:root error:nil]);
 printf("PASS: %u startup save classification, SDK initialization, encrypted/native saves, unknown files, symlinks and read-only preservation assertions.\n",checks);
}return 0;}
