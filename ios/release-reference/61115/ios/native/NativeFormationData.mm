#include "NativeFormationData.hpp"
#import <CommonCrypto/CommonDigest.h>
NSDictionary *SAONativeFormationWitness(const saomd::NativeFormationState &state){
  NSMutableArray *rows=[NSMutableArray array];
  for(const auto &row:state.formations)[rows addObject:@{@"id":@(row.id),
    @"characters":@[@(row.characters[0]),@(row.characters[1]),@(row.characters[2])],
    @"assists":@[@(row.assists[0]),@(row.assists[1]),@(row.assists[2])]}];
  NSMutableDictionary *body=[@{@"scope":@"build609-native-formation-witness",@"schema":@1,
    @"native_owner":[NSString stringWithFormat:@"%llu",static_cast<unsigned long long>(state.owner)],
    @"selected_formation":@(state.selected),@"formations":rows} mutableCopy];
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];if(!bytes)return nil;
  unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(bytes.bytes,(CC_LONG)bytes.length,digest);NSMutableString *sha=[NSMutableString string];
  for(unsigned i=0;i<sizeof(digest);++i)[sha appendFormat:@"%02x",digest[i]];
  body[@"formation_digest"]=sha;return [body copy];
}
extern "C" NSDictionary *sao_read_original_formation_witness(std::uintptr_t image) noexcept {
  if(!image||!NSThread.isMainThread)return nil;
  try{
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
    auto rows=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    return SAONativeFormationWitness(saomd::readNativeFormations(api,rows));
  }catch(...){return nil;}
}
