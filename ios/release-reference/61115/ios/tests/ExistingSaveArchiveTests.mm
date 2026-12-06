#import "../backend/SAOExistingSaveArchive.h"
#include "../native/NativeFormationData.hpp"
#include "../native/NativeEquipmentData.hpp"
#include "../native/NativeUserInfoData.hpp"
#include "../native/NativeOwnedSaveData.hpp"
#import "../backend/SAOExistingOwnedSaveValidation.h"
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
 saomd::NativeUserInfoState user{UINT64_MAX,0,"iPhone Hero","Saved comment",12345,9,100,5,2,54321,300,1111,2222,33,101,202,300,10};
 NSDictionary *profile=SAONativeUserInfoWitness(user);
 saomd::NativeCharacterSaveState charState{UINT64_MAX,{}};
 for(unsigned i=0;i<3;++i){saomd::NativeCharacterSaveRecord row;row.id=7+i;row.master=35001+i;row.level=80;charState.records.push_back(row);}
 NSDictionary *characters=SAONativeCharacterSaveWitness(charState);
 saomd::NativeQuestRecord quest{};quest.key=7;quest.level=1;quest.playable=true;quest.plays=3;quest.clears=2;quest.objectives={{1,true},{2,false},{3,true}};quest.opened=INT64_MIN;quest.closed=INT64_MAX;
 saomd::NativeQuestProgress questState{UINT64_MAX,{{"1_1_1",{quest}}}};
 __block NSDictionary *quests=SAONativeQuestWitness(questState);
 __block NSDictionary *tutorial=SAONativeTutorialWitness(UINT64_MAX,{{3,1,4,true},{7,2,8,false}});
 NSDictionary *inventory=SAONativeInventoryWitness(UINT64_MAX,17,{{2003,0},{1001,50}});
 __block NSDictionary *prefs=@{@"OfflinePartyId":@2,@"ExampleCharacterEquipment":@[@17,@3],@"Tutorial":@YES,@"OpaqueBytes":[NSData dataWithBytes:"\0abc" length:4]};
 __block NSData *xml=[@"<userDefault><OfflinePartyId>2</OfflinePartyId></userDefault>" dataUsingEncoding:NSUTF8StringEncoding];
 NSDictionary *(^save)(NSString *)=^NSDictionary *(NSString *idValue){return [archive preserveEnrollment:idValue domain:@"org.saomd.revival.hookprobe" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil];};
 NSDictionary *saved=save(eid);require(saved&&[saved[@"preferences"]isEqual:prefs]);
 require([saved[@"equipment"]isEqual:gear]);
 require([saved[@"tutorial"]isEqual:tutorial]&&[saved[@"tutorial"][@"records"][1][@"clear_state"]isEqual:@NO]);
 require([saved[@"user_info"]isEqual:profile]&&[profile[@"native_owner"]isEqual:@"18446744073709551615"]&&[profile[@"current_party_id"]isEqual:@2]);
 require([saved[@"characters"]isEqual:characters]&&[saved[@"inventory"]isEqual:inventory]);
 require([saved[@"inventory"][@"items"][1][@"amount"]isEqual:@0]);
 require([saved[@"formation"]isEqual:party]&&[saved[@"legacy_xml"]isEqual:xml]&&[saved[@"complete_account_export"]isEqual:@NO]);
 require([[archive readEnrollment:eid error:nil]isEqual:saved]);require([save(eid)isEqual:saved]);
 NSURL *file=[root URLByAppendingPathComponent:[eid stringByAppendingString:@".plist"]];NSData *original=[NSData dataWithContentsOfURL:file];
 require(original.length>0);
 prefs=@{@"OfflinePartyId":@1};require(!save(eid));require([[NSData dataWithContentsOfURL:file]isEqual:original]);
 prefs=saved[@"preferences"];xml=nil;require(!save(eid));xml=saved[@"legacy_xml"];
 require(!save(@"../escape"));
 require(![archive preserveEnrollment:other domain:@"bad/domain" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 NSMutableDictionary *bad=[party mutableCopy];bad[@"selected_formation"]=@1;
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return bad;} equipment:^{return gear;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return (NSDictionary *)nil;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 equipment.owner=77;NSDictionary *foreign=SAONativeEquipmentWitness(equipment);equipment.owner=UINT64_MAX;
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return foreign;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 equipment.assignments.pop_back();NSDictionary *missing=SAONativeEquipmentWitness(equipment);equipment.assignments.push_back({9,{0,0,0}});
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return missing;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 user.currentParty=1;NSDictionary *wrongParty=SAONativeUserInfoWitness(user);user.currentParty=2;
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return wrongParty;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 user.gold++;NSDictionary *changedGold=SAONativeUserInfoWitness(user);user.gold--;
 require(![archive preserveEnrollment:eid domain:@"org.saomd.revival.hookprobe" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return changedGold;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 require([[NSData dataWithContentsOfURL:file]isEqual:original]);
 user.name=std::string(1,'\xff');require(!SAONativeUserInfoWitness(user));user.name="iPhone Hero";
 require(SAOExistingOwnedSaveValid(characters,inventory,party,gear));
 require(!SAOExistingOwnedSaveValid(characters,SAONativeInventoryWitness(77,17,{{1001,50},{2003,0}}),party,gear));
 charState.owner=77;require(!SAOExistingOwnedSaveValid(SAONativeCharacterSaveWitness(charState),inventory,party,gear));charState.owner=UINT64_MAX;
 auto last=charState.records.back();charState.records.pop_back();require(!SAOExistingOwnedSaveValid(SAONativeCharacterSaveWitness(charState),inventory,party,gear));charState.records.push_back(last);
 charState.records[1].master=35001;require(!SAOExistingOwnedSaveValid(SAONativeCharacterSaveWitness(charState),inventory,party,gear));charState.records[1].master=35002;
 charState.records[0].exp=123;NSDictionary *changedCharacter=SAONativeCharacterSaveWitness(charState);charState.records[0].exp=0;
 require(![archive preserveEnrollment:eid domain:@"org.saomd.revival.hookprobe" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return profile;} characters:^{return changedCharacter;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 require([[NSData dataWithContentsOfURL:file]isEqual:original]);
 NSDictionary *originalQuests=quests;
 questState.groups[0].records[0].clears++;quests=SAONativeQuestWitness(questState);require(!save(eid));
 require([[NSData dataWithContentsOfURL:file]isEqual:original]);questState.groups[0].records[0].clears--;quests=originalQuests;
 require([saved[@"quests"][@"groups"][0][@"records"][0][@"opened_at"]isEqual:@"-9223372036854775808"]);
 quests=SAONativeQuestWitness({77,{}});require(!save(other));quests=originalQuests;
 require([saved[@"quests"]isEqual:quests]&&[saved[@"quests"][@"complete_progress_export"]isEqual:@NO]);
 NSDictionary *originalTutorial=tutorial;
 NSMutableDictionary *invalidTutorial=[tutorial mutableCopy];invalidTutorial[@"records"]=@[@{@"tutorial_type":@3,@"tutorial_version":@1,@"step":@4,@"clear_state":@1}];
 tutorial=invalidTutorial;require(!save(other));tutorial=originalTutorial;

 tutorial=SAONativeTutorialWitness(UINT64_MAX,{{3,1,4,true},{7,2,8,true}});require(!save(eid));
 require([[NSData dataWithContentsOfURL:file]isEqual:original]);tutorial=originalTutorial;
 tutorial=SAONativeTutorialWitness(77,{});require(!save(other));tutorial=originalTutorial;
 // A concurrent native preference change never produces a usable witness.
 __block unsigned reads=0;
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return ++reads==1?prefs:@{@"OfflinePartyId":@1};} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 require([archive readEnrollment:other error:nil]!=nil); // First stable before-state stays available for recovery, not replaced.
 require(![archive preserveEnrollment:other domain:@"org.test" preferences:^{return @{@"OfflinePartyId":@1};} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 NSMutableData *broken=[original mutableCopy];((unsigned char *)broken.mutableBytes)[broken.length/2]^=1;[broken writeToURL:file atomically:YES];
 require(![archive readEnrollment:eid error:nil]);require(!save(eid));require([[NSData dataWithContentsOfURL:file]isEqual:broken]);
 [original writeToURL:file atomically:YES];require([[archive readEnrollment:eid error:nil]isEqual:saved]);
 require([prefs[@"OfflinePartyId"]isEqual:@2]&&state.selected==2&&state.formations[1].characters[0]==8);
 NSURL *link=[root.URLByDeletingLastPathComponent URLByAppendingPathComponent:[@"link-" stringByAppendingString:NSUUID.UUID.UUIDString]];
 require([NSFileManager.defaultManager createSymbolicLinkAtPath:link.path withDestinationPath:root.path error:nil]);
 auto linked=[[SAOExistingSaveArchive alloc]initWithDirectory:link];require(![linked readEnrollment:eid error:nil]);
 require(![linked preserveEnrollment:other domain:@"org.test" preferences:^{return prefs;} legacyXML:^{return xml;} formation:^{return party;} equipment:^{return gear;} userInfo:^{return profile;} characters:^{return characters;} inventory:^{return inventory;} tutorial:^{return tutorial;} quests:^{return quests;} error:nil]);
 [NSFileManager.defaultManager removeItemAtURL:link error:nil];[NSFileManager.defaultManager removeItemAtURL:root error:nil];
 printf("PASS: %u existing-save local backup, restart, drift, corruption and selected-formation preservation assertions.\n",checks);
}return 0;}
