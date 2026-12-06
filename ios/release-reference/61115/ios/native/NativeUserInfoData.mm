#include "NativeUserInfoData.hpp"
#import <CommonCrypto/CommonDigest.h>
NSDictionary *SAONativeUserInfoWitness(const saomd::NativeUserInfoState &s){
  NSString *name=[[NSString alloc]initWithBytes:s.name.data() length:s.name.size() encoding:NSUTF8StringEncoding];
  NSString *comment=[[NSString alloc]initWithBytes:s.comment.data() length:s.comment.size() encoding:NSUTF8StringEncoding];if(!name||!comment)return nil;
  NSMutableDictionary *body=[@{@"schema":@1,@"scope":@"build609-native-user-info-witness",@"complete_account_export":@NO,
    @"native_owner":[NSString stringWithFormat:@"%llu",static_cast<unsigned long long>(s.owner)],
    @"guild_id":[NSString stringWithFormat:@"%llu",static_cast<unsigned long long>(s.guild)],
    @"name":name,@"comment":comment,@"rank_point":@(s.rankPoint),@"rank":@(s.rank),@"max_following_count":@(s.maxFollowing),
    @"party_capacity":@(s.partyCapacity),@"current_party_id":@(s.currentParty),@"gold":@(s.gold),@"max_equipment_count":@(s.maxEquipment),
    @"level_rank_point":@(s.levelRankPoint),@"necessary_rank_point":@(s.necessaryRankPoint),@"bond_point":@(s.bondPoint),
    @"main_title_id":@(s.mainTitle),@"sub_title_id":@(s.subTitle),@"max_follower_count":@(s.maxFollower),@"dungeon_challenge_point":@(s.dungeonPoint)} mutableCopy];
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];if(!bytes)return nil;
  unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(bytes.bytes,(CC_LONG)bytes.length,digest);NSMutableString *sha=[NSMutableString string];
  for(unsigned i=0;i<sizeof(digest);++i)[sha appendFormat:@"%02x",digest[i]];body[@"user_info_digest"]=sha;return [body copy];
}
extern "C" NSDictionary *sao_read_original_user_info_witness(std::uintptr_t image) noexcept{
  if(!image||!NSThread.isMainThread)return nil;
  try{auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();return SAONativeUserInfoWitness(saomd::readNativeUserInfo(api,reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74)));}catch(...){return nil;}
}
