#pragma once
#include <cstdint>
#include <string>

namespace saomd {
struct NativeSocialRoute {
 unsigned slot;
 const char *action;
 std::uintptr_t offlineMethod, onlineMethod, successTable, failureTable;
};

// Exact Darwin build 609 driver slots and the paired HTTP continuations.
inline constexpr NativeSocialRoute socialRoutes[]{
 {29,"following",0x1d8854,0x57a3d0,0x12188e0,0x1218960},
 {30,"followers",0x1d8a0c,0x57a6ac,0x12189e0,0x1218a60},
 {31,"follow",0x1d8b84,0x57a988,0x1218ae0,0x1218b60},
 {32,"unfollow",0x1d8b88,0x57ac44,0x1218be0,0x1218c60},
 {33,"remove-follower",0x1d8b8c,0x57af00,0x1218ce0,0x1218d60},
 {34,"recommended",0x1d8b90,0x57b1bc,0x1218de0,0x1218e60},
 {70,"playable-friends",0x1dd76c,0x5810e4,0x121b060,0x121b0e0},
 {74,"supporters",0x1dd77c,0x581bb8,0x121b460,0x121b4e0},
 {75,"follow-notifications",0x1dd944,0x581e98,0x121b560,0x121b5e0},
 {76,"read-notifications",0x1de908,0x582130,0x121b660,0x121b6e0},
 {77,"counts",0x1de90c,0x582260,0x121b760,0x121b7e0},
 {78,"counts",0x1de9c4,0x58253c,0x121b860,0x121b8e0},
 {98,"guild-mission-claim",0x1df4e8,0x585920,0x121cc60,0x121cce0},
 {99,"guild-bingo-rewards",0x1df4ec,0x585bdc,0x121cd60,0x121cde0},
 {100,"guild-mission-contributions",0x1df4f0,0x585ea8,0x121ce60,0x121cee0},
 {109,"coop-history",0x1df984,0x58759c,0x121d660,0x121d6e0},
 {138,"guild-shop",0x1dfeb4,0x58b210,0x121e560,0x121e5e0},
 {140,"guild-invest",0x1dfebc,0x58bf0c,0x121ea60,0x121eae0},
 {141,"guild-create",0x1dfec4,0x58b798,0x121e760,0x121e7e0},
 {142,"guild-edit",0x1dfec8,0x58ba14,0x121e860,0x121e8e0},
 {143,"guild-leave",0x1dfecc,0x58bc90,0x121e960,0x121e9e0},
 {144,"guild-join",0x1dfed0,0x58c4d4,0x121ec60,0x121ece0},
 {145,"guild-cancel-join",0x1dfed4,0x58c750,0x121ed60,0x121ede0},
 {146,"guild-leave",0x1dfed8,0x58c9cc,0x121ee60,0x121eee0},
 {147,"guild-kick",0x1dfedc,0x58cc48,0x121ef60,0x121efe0},
 {148,"guild-decide",0x1dfee0,0x58cec4,0x121f060,0x121f0e0},
 {149,"guild-role",0x1dfee4,0x58d140,0x121f160,0x121f1e0},
 {150,"guild-invite",0x1dfee8,0x58d3bc,0x121f260,0x121f2e0},
 {151,"guild-cancel-invite",0x1dfeec,0x58d638,0x121f360,0x121f3e0},
 {152,"guild-accept-invite",0x1dfef0,0x58d8b4,0x121f460,0x121f4e0},
 {153,"guild-home",0x1dfef4,0x58db30,0x121f560,0x121f5e0},
 {154,"guild-chat",0x1dfef8,0x58de18,0x121f660,0x121f710},
 {155,"guild-chat-send",0x1dfefc,0x58e0d0,0x121f790,0x121f810},
 {157,"guild-management",0x1dff04,0x58e5c8,0x121f990,0x121fa10},
 {158,"guild-search",0x1dff08,0x58e880,0x121fa90,0x121fb10},
 {159,"guild-board",0x1dff0c,0x58eb38,0x121fb90,0x121fc10},
 {160,"notifications",0x1dff10,0x58edb4,0x121fc90,0x121fd10},
 {164,"guild-directory",0x1dff20,0x58f858,0x1220090,0x1220110},
 {165,"guild-requests",0x1dff24,0x58fb10,0x1220190,0x1220210},
 {166,"guild-own-requests",0x1dff28,0x58fdc8,0x1220290,0x1220310},
 {167,"guild-invitations",0x1dff2c,0x590080,0x1220390,0x1220410},
 {168,"guild-invitations",0x1dff30,0x590338,0x1220490,0x1220510},
 {171,"guild-castle-invite",0x1e0a90,0x590b60,0x1220790,0x1220810},
 {179,"guild-castle-status",0x1e0ab0,0x59243c,0x1221090,0x1221110},
 {188,"guild-backgrounds",0x1e0c9c,0x593d48,0x1221990,0x1221a10},
 {189,"guild-background-set",0x1e0ca0,0x59400c,0x1221a90,0x1221b10},
 {190,"guild-background-upgrade",0x1e0ca4,0x5942d0,0x1221b90,0x1221c10},
};

inline constexpr unsigned exchangeWriteSlot=140;
inline constexpr char guildInvestmentRoute[]="guild/shop/invest";
inline constexpr std::uintptr_t offlineDriverTable=0x112af40;
inline constexpr unsigned driverTableSize=199;
inline constexpr std::uintptr_t socialTransportSite=0x23da78;

inline std::uint64_t nativeGuildDetailID(const std::string &route){
 constexpr std::uint64_t maximum=9007199254740991;
 if(route.size()<7||route.size()>22||route.compare(0,6,"guild/")||route[6]=='0')return 0;
 std::uint64_t result=0;
 for(std::size_t i=6;i<route.size();++i){
  const auto digit=route[i]-'0';
  if(digit<0||digit>9||result>(maximum-digit)/10)return 0;
  result=result*10+digit;
 }
 return result;
}
}
