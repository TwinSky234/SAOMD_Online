#import "../backend/SAOExistingSaveArchive.h"
#include "../native/NativeFormationData.hpp"
#include "../native/NativeEquipmentData.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
int main(){@autoreleasepool{
 NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
 auto archive=[[SAOExistingSaveArchive alloc]initWithDirectory:root];
 NSString *eid=@"24c548aa-4ab9-4656-9adf-106c8dd3221f",*other=@"24c548aa-4ab9-4656-9adf-106c8dd32220";
 saomd::NativeFormationState state{UINT64_MAX,2,{{1,{7,0,0},{0,0,0}},{2,{8,7,0},{9,0,0}}}};
 NSDictionary *party=SAONativeFormationWitness(state);
 saomd::NativeEquipmentState equipment{UINT64_MAX,{17,19},{{7,{17,0,0}},{8,{0,19,0}},{9,{0,0,0}}},{{17,1100011,50,false},{19,1100021,20,true}}};
 NSDictionary *gear=SAONativeEquipmentWitness(equipment);
 __block NSDictionary *prefs=@{@"OfflinePartyId":@2,@"ExampleCharacterEquipment":@[@17,@3],@"Tutorial":@YES,@"OpaqueBytes":[NSData dataWithBytes:"\0abc" length:4]};
 __block NSData *xml=[@"<userDefault><OfflinePartyId>2</OfflinePartyId></userDefault>" dataUsingEncoding:NSUTF8StringEncoding];
 NSDictionary *(^save)(NSString *)=^NSDictionary *(NSString *idValue){return [archive preserveEnrollment:idValue domain:@"org.saomd.revival.hookprobe" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} error:nil];};
 NSDictionary *saved=save(eid);require(saved&&[saved[@"preferences"]isEqual:prefs]);
 require([saved[@"equipment"]isEqual:gear]);
 require([saved[@"formation"]isEqual:party]&&[saved[@"legacy_xml"]isEqual:xml]&&[saved[@"complete_account_export"]isEqual:@NO]);
 require([[archive readEnrollment:eid error:nil]isEqual:saved]);require([save(eid)isEqual:saved]);
 NSURL *file=[root URLByAppendingPathComponent:[eid stringByAppendingString:@".plist"]];NSData *original=[NSData dataWithContentsOfURL:file];
 require(original.length>0);
 prefs=@{@"OfflinePartyId":@1};require(!save(eid));require([[NSData dataWithContentsOfURL:file]isEqual:original]);
 prefs=saved[@"preferences"];xml=nil;require(!save(eid));xml=saved[@"legacy_xml"];
 require(!save(@"../escape"));
 require(![archive preserveEnrollment:other domain:@"bad/domain" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} error:nil]);
 NSMutableDictionary *bad=[party mutableCopy];bad[@"selected_formation"]=@1;
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return bad;} equipment:^{return gear;} error:nil]);
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return (NSDictionary *)nil;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} error:nil]);
 equipment.owner=77;NSDictionary *foreign=SAONativeEquipmentWitness(equipment);equipment.owner=UINT64_MAX;
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return foreign;} error:nil]);
 equipment.assignments.pop_back();NSDictionary *missing=SAONativeEquipmentWitness(equipment);equipment.assignments.push_back({9,{0,0,0}});
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return missing;} error:nil]);
 // A concurrent native preference change never produces a usable witness.
 __block unsigned reads=0;
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return ++reads==1?prefs:@{@"OfflinePartyId":@1};} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} error:nil]);
 require([archive readEnrollment:other error:nil]!=nil); // First stable before-state stays available for recovery, not replaced.
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return @{@"OfflinePartyId":@1};} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} error:nil]);
 NSMutableData *broken=[original mutableCopy];((unsigned char *)broken.mutableBytes)[broken.length/2]^=1;[broken writeToURL:file atomically:YES];
 require(![archive readEnrollment:eid error:nil]);require(!save(eid));require([[NSData dataWithContentsOfURL:file]isEqual:broken]);
 [original writeToURL:file atomically:YES];require([[archive readEnrollment:eid error:nil]isEqual:saved]);
 require([prefs[@"OfflinePartyId"]isEqual:@2]&&state.selected==2&&state.formations[1].characters[0]==8);
 NSURL *link=[root.URLByDeletingLastPathComponent URLByAppendingPathComponent:[@"link-" stringByAppendingString:NSUUID.UUID.UUIDString]];
 require([NSFileManager.defaultManager createSymbolicLinkAtPath:link.path withDestinationPath:root.path error:nil]);
 auto linked=[[SAOExistingSaveArchive alloc]initWithDirectory:link];require(![linked readEnrollment:eid error:nil]);
 require(![linked preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} error:nil]);
 [NSFileManager.defaultManager removeItemAtURL:link error:nil];[NSFileManager.defaultManager removeItemAtURL:root error:nil];
 printf("PASS: %u existing-save local backup, restart, drift, corruption and selected-formation preservation assertions.\n",checks);
}return 0;}
