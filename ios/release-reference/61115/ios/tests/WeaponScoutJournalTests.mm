#import "../backend/SAOWeaponScoutJournal.h"
#include <cassert>
#include <cstdio>
static NSDictionary *changed(NSDictionary *input,NSString *key,id value){NSMutableDictionary *d=[input mutableCopy];d[key]=value;return d;}
int main(){@autoreleasepool{
 auto data=[NSData dataWithContentsOfFile:@"ios/tests/fixtures/weapon-scout-recovery.json"];assert(data);
 NSDictionary *f=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];assert(f);
 NSString *owner=f[@"owner"],*key=f[@"request"][@"request_key"];
 assert([SAOWeaponScoutRequestFingerprint(f[@"request"])isEqual:f[@"receipt"][@"request_fingerprint"]]);
 assert([SAOWeaponScoutExpectedWitness(f[@"request"],f[@"receipt"],owner)isEqual:f[@"after"]]);
 auto fm=NSFileManager.defaultManager;
 NSURL *base=[[NSURL fileURLWithPath:NSTemporaryDirectory()isDirectory:YES]URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
 NSURL *directory=[base URLByAppendingPathComponent:@"recovery" isDirectory:YES];
 SAOWeaponScoutJournal *(^open)(void)=^SAOWeaponScoutJournal *{return [[SAOWeaponScoutJournal alloc]initWithDirectory:directory];};
 SAOWeaponScoutJournal *journal=open();assert(journal);assert(![fm fileExistsAtPath:directory.path]);
 NSError *error=nil;assert(![journal snapshotForOwner:owner error:&error]&&!error);
 assert([journal prepareRequest:f[@"request"]owner:owner error:&error]);
 assert([[open()snapshotForOwner:owner error:nil][@"phase"]isEqual:@"REQUESTED"]);
 assert([[journal decisionForOwner:owner requestKey:key witness:f[@"before"]error:nil]isEqual:@"request"]);
 assert(![journal prepareRequest:f[@"request"]owner:owner error:nil]);
 assert(![journal snapshotForOwner:@"87654321-4321-4321-4321-cba987654321" error:&error]&&error);
 assert(![journal recordReceipt:changed(f[@"receipt"],@"balance",@486)owner:owner requestKey:key error:nil]);
 assert(![journal recordReceipt:changed(f[@"receipt"],@"request_fingerprint",[@"c" stringByPaddingToLength:64 withString:@"c" startingAtIndex:0])owner:owner requestKey:key error:nil]);
 assert([journal recordReceipt:f[@"receipt"]owner:owner requestKey:key error:nil]);journal=open();
 assert([[journal decisionForOwner:owner requestKey:key witness:f[@"before"]error:nil]isEqual:@"apply"]);
 assert(![journal decisionForOwner:owner requestKey:key witness:f[@"after"]error:nil]); // no application intent yet
 assert(![journal markCheckpointedOwner:owner requestKey:key witness:f[@"after"]error:nil]);
 assert([journal beginApplyingOwner:owner requestKey:key witness:f[@"before"]error:nil]);journal=open();
 assert([[journal decisionForOwner:owner requestKey:key witness:f[@"before"]error:nil]isEqual:@"apply"]); // interrupted before callback
 assert([journal recordReceipt:f[@"receipt"]owner:owner requestKey:key error:nil]); // same receipt replay keeps APPLYING
 assert([[journal snapshotForOwner:owner error:nil][@"phase"]isEqual:@"APPLYING"]);
 assert([[journal decisionForOwner:owner requestKey:key witness:f[@"after"]error:nil]isEqual:@"checkpoint"]); // interrupted after callback
 assert(![journal beginApplyingOwner:owner requestKey:key witness:f[@"after"]error:nil]); // never apply twice
 assert(![journal decisionForOwner:owner requestKey:key witness:changed(f[@"before"],@"wallet",@485)error:nil]); // partial apply: fail closed
 assert(![journal decisionForOwner:owner requestKey:key witness:changed(f[@"after"],@"formation_digest",[@"c" stringByPaddingToLength:64 withString:@"c" startingAtIndex:0])error:nil]);
 assert(![journal recordAcknowledgement:f[@"ack"]owner:owner requestKey:key witness:f[@"after"]error:nil]);
 assert([journal markCheckpointedOwner:owner requestKey:key witness:f[@"after"]error:nil]);journal=open();
 assert([[journal decisionForOwner:owner requestKey:key witness:f[@"after"]error:nil]isEqual:@"ack"]);
 assert(![journal decisionForOwner:owner requestKey:key witness:f[@"before"]error:nil]);
 assert(![journal recordAcknowledgement:changed(f[@"ack"],@"draw_id",@"33333333-3333-3333-3333-333333333333")owner:owner requestKey:key witness:f[@"after"]error:nil]);
 assert([journal recordAcknowledgement:f[@"ack"]owner:owner requestKey:key witness:f[@"after"]error:nil]);journal=open();
 assert([[journal decisionForOwner:owner requestKey:key witness:f[@"after"]error:nil]isEqual:@"done"]);
 assert([journal recordAcknowledgement:f[@"ack"]owner:owner requestKey:key witness:f[@"after"]error:nil]);
 assert(![journal beginApplyingOwner:owner requestKey:key witness:f[@"before"]error:nil]);
 assert([journal prepareRequest:changed(f[@"request"],@"request_key",@"33333333-3333-3333-3333-333333333333")owner:owner error:nil]);
 NSURL *file=[directory URLByAppendingPathComponent:@"weapon-scout-transaction-v1.json"];
 assert([fm removeItemAtURL:file error:nil]);assert([@"broken" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil]);
 assert(![journal snapshotForOwner:owner error:nil]);assert(![journal prepareRequest:f[@"request"]owner:owner error:nil]);
 assert([fm removeItemAtURL:base error:nil]);
 assert(!SAOWeaponScoutRequestFingerprint(changed(f[@"request"],@"expected_balance",@0)));
 NSDictionary *free=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/equipment-tutorial-recovery.json"]options:0 error:nil];assert(free);
 assert([SAOWeaponScoutRequestFingerprint(free[@"request"])isEqual:free[@"receipt"][@"request_fingerprint"]]);
 assert([SAOWeaponScoutExpectedWitness(free[@"request"],free[@"receipt"],owner)isEqual:free[@"after"]]);
 assert(!SAOWeaponScoutRequestFingerprint(changed(free[@"request"],@"count",@11)));
 assert(!SAOWeaponScoutRequestFingerprint(changed(free[@"request"],@"mode",@"anything-free")));
 assert(!SAOWeaponScoutExpectedWitness(free[@"request"],changed(free[@"receipt"],@"cost",@15),owner));
 NSURL *freeDirectory=[base URLByAppendingPathComponent:@"free-recovery" isDirectory:YES];
 auto freeJournal=[[SAOWeaponScoutJournal alloc]initWithDirectory:freeDirectory];assert(freeJournal);
 assert([freeJournal prepareRequest:free[@"request"]owner:owner error:nil]);
 assert([freeJournal recordReceipt:free[@"receipt"]owner:owner requestKey:key error:nil]);
 assert([freeJournal beginApplyingOwner:owner requestKey:key witness:free[@"before"]error:nil]);
 freeJournal=[[SAOWeaponScoutJournal alloc]initWithDirectory:freeDirectory];
 assert([[freeJournal decisionForOwner:owner requestKey:key witness:free[@"after"]error:nil]isEqual:@"checkpoint"]);
 assert([freeJournal markCheckpointedOwner:owner requestKey:key witness:free[@"after"]error:nil]);
 assert([freeJournal recordAcknowledgement:free[@"ack"]owner:owner requestKey:key witness:free[@"after"]error:nil]);
 freeJournal=[[SAOWeaponScoutJournal alloc]initWithDirectory:freeDirectory];
 assert([[freeJournal decisionForOwner:owner requestKey:key witness:free[@"after"]error:nil]isEqual:@"done"]);
 assert(![freeJournal beginApplyingOwner:owner requestKey:key witness:free[@"before"]error:nil]);
 assert([fm removeItemAtURL:base error:nil]);
 assert(!SAOWeaponScoutRequestFingerprint(changed(f[@"request"],@"equipment_capacity",@1)));
 assert(!SAOWeaponScoutRequestFingerprint(changed(f[@"request"],@"native_owner",@"18446744073709551616")));
 NSURL *windDirectory=[base URLByAppendingPathComponent:@"wind-recovery" isDirectory:YES];
 auto windJournal=[[SAOWeaponScoutJournal alloc]initWithDirectory:windDirectory];
 NSString *windDigest=@"c6b9a61ca8fdae78bbcd5e6d2365e2dcdf96a1b3db20c5d721808727b4e00eea";
 NSDictionary *wind=changed(f[@"request"],@"catalog_digest",windDigest);
 assert([windJournal prepareRequest:wind owner:owner error:nil]);
 NSDictionary *ended=@{@"scope":@"registered-weapon-rotation-ended",@"owner":owner,@"request_key":key,@"catalog_digest":windDigest};
 assert(![windJournal discardEndedRotation:changed(ended,@"request_key",@"33333333-3333-3333-3333-333333333333")owner:owner error:nil]);
 assert([[windJournal snapshotForOwner:owner error:nil][@"phase"]isEqual:@"REQUESTED"]);
 assert([windJournal discardEndedRotation:ended owner:owner error:nil]);
 assert(![windJournal snapshotForOwner:owner error:nil]);
 assert([windJournal prepareRequest:f[@"request"]owner:owner error:nil]);
 assert(![windJournal discardEndedRotation:ended owner:owner error:nil]);
 assert([fm removeItemAtURL:base error:nil]);
 puts("PASS: weapon receipt journal persists request/apply/checkpoint/ack recovery, verifies server hashes and blocks replay, partial state and owner changes.");
}return 0;}
