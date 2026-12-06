#include "NativeEquipmentData.hpp"
#import <CommonCrypto/CommonDigest.h>
NSDictionary *SAONativeEquipmentWitness(const saomd::NativeEquipmentState &state){
  NSMutableArray *owned=[NSMutableArray array],*assignments=[NSMutableArray array],*records=[NSMutableArray array];
  for(auto id:state.owned)[owned addObject:@(id)];
  for(const auto &row:state.assignments)[assignments addObject:@{@"character":@(row.character),
    @"equipment":@[@(row.equipment[0]),@(row.equipment[1]),@(row.equipment[2])]}];
  for(const auto &row:state.records)[records addObject:@{@"id":@(row.id),@"master_equipment_id":@(row.master),@"level":@(row.level),@"favorite":@(row.favorite)}];
  NSMutableDictionary *body=[@{@"scope":@"build609-native-equipment-assignment-witness",@"schema":@2,
    @"complete_equipment_export":@NO,@"native_owner":[NSString stringWithFormat:@"%llu",static_cast<unsigned long long>(state.owner)],
    @"owned_equipment_ids":owned,@"assignments":assignments,@"records":records} mutableCopy];
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];if(!bytes)return nil;
  unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(bytes.bytes,(CC_LONG)bytes.length,digest);NSMutableString *sha=[NSMutableString string];
  for(unsigned i=0;i<sizeof(digest);++i)[sha appendFormat:@"%02x",digest[i]];body[@"equipment_digest"]=sha;return [body copy];
}
extern "C" NSDictionary *sao_read_original_equipment_witness(std::uintptr_t image) noexcept{
  if(!image||!NSThread.isMainThread)return nil;
  try{
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
    auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    return SAONativeEquipmentWitness(saomd::readNativeEquipment(api,roster));
  }catch(...){return nil;}
}
