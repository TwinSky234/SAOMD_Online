#pragma once
#include "NativeUserInfo.hpp"
#include <functional>
#include <utility>
namespace saomd {
struct NativeQuestObjective {std::uint8_t id;bool cleared;};
struct NativeQuestRecord {
 std::uint32_t key;std::uint8_t level,rank;bool playable;
 std::int32_t plays,clears,dailyPlays,campaign,remaining;
 std::int64_t opened,closed;std::vector<NativeQuestObjective> objectives;
};
struct NativeQuestGroup {std::string key;std::vector<NativeQuestRecord> records;};
struct NativeQuestProgress {std::uint64_t owner;std::vector<NativeQuestGroup> groups;};
// Borrowed Darwin tree base: begin/root/count. Visits validate parents and
// bounded depth/count before yielding nodes. No allocation in the game occurs.
inline std::vector<const void *> nativeQuestTree(const void *tree,std::size_t limit){
 auto base=reinterpret_cast<std::uintptr_t>(tree),sentinel=base+8;
 auto begin=scoutRead<std::uintptr_t>(tree,0),root=scoutRead<std::uintptr_t>(tree,8);
 auto count=scoutRead<std::uint64_t>(tree,16);
 if(count>limit||(!count&&(root||begin!=sentinel)))throw std::invalid_argument("Invalid quest tree");
 std::vector<const void *> nodes;std::unordered_set<std::uintptr_t> seen;
 std::function<void(std::uintptr_t,std::uintptr_t,unsigned)> visit=[&](auto p,auto parent,unsigned depth){
  if(!p)return;if(p%8||p==sentinel||depth>64||seen.size()>=count||!seen.insert(p).second)throw std::invalid_argument("Invalid quest node");
  auto n=reinterpret_cast<const void *>(p);if(scoutRead<std::uintptr_t>(n,16)!=parent)throw std::invalid_argument("Invalid quest parent");
  visit(scoutRead<std::uintptr_t>(n,0),p,depth+1);nodes.push_back(n);visit(scoutRead<std::uintptr_t>(n,8),p,depth+1);
 };
 visit(root,sentinel,0);
 if(nodes.size()!=count||(count&&reinterpret_cast<std::uintptr_t>(nodes[0])!=begin)||root!=scoutRead<std::uintptr_t>(tree,8)||count!=scoutRead<std::uint64_t>(tree,16))throw std::invalid_argument("Quest tree changed");
 return nodes;
}
inline bool nativeQuestCacheKey(const std::string &key){
 std::size_t at=0;
 for(unsigned part=0;part<3;++part){auto start=at;std::uint64_t value=0;
  while(at<key.size()&&key[at]>='0'&&key[at]<='9'){value=value*10+unsigned(key[at++]-'0');if(value>UINT32_MAX)return false;}
  if(at==start||(at-start>1&&key[start]=='0'))return false;
  if(part<2){if(at==key.size()||key[at++]!='_')return false;}
 }
 return at==key.size();
}
// Original RealDriver parser59a82c stores96-byte UserQuestLevel objects.
// GameApi callbacks421660/4242f4 cache them in map<string,vector<ptr>> +250.
// This cache can be partial. It is never a proof that every quest is cleared.
inline NativeQuestProgress readNativeQuestProgress(const void *api){
 if(!api)throw std::invalid_argument("Quest API unavailable");
 NativeQuestProgress out{scoutRead<std::uint64_t>(api,0x80),{}};std::string previous;std::size_t total=0;std::unordered_set<std::uintptr_t> objects;
 for(auto node:nativeQuestTree(static_cast<const unsigned char *>(api)+0x250,4096)){
  NativeQuestGroup group{readNativeDarwinString(static_cast<const unsigned char *>(node)+0x20),{}};
  if(!nativeQuestCacheKey(group.key)||(!previous.empty()&&group.key<=previous))throw std::invalid_argument("Invalid quest cache key");previous=group.key;
  auto begin=scoutRead<std::uintptr_t>(node,0x38),end=scoutRead<std::uintptr_t>(node,0x40),capacity=scoutRead<std::uintptr_t>(node,0x48);
  if((!begin&&(end||capacity))||(begin&&(begin%8||end%8||capacity%8||end<begin||capacity<end))||(end-begin)/8>50000-total)throw std::invalid_argument("Invalid quest vector");
  std::unordered_set<std::uint64_t> ids;
  for(auto at=begin;at<end;at+=8){auto p=scoutRead<std::uintptr_t>(reinterpret_cast<void *>(at),0);
   if(!p||p%8||!objects.insert(p).second)throw std::invalid_argument("Invalid quest object");auto object=reinterpret_cast<const void *>(p);
   auto flag=scoutRead<std::uint8_t>(object,5);NativeQuestRecord r{};
   r.key=scoutRead<std::uint32_t>(object,0);r.level=scoutRead<std::uint8_t>(object,4);r.rank=scoutRead<std::uint8_t>(object,0x19);r.playable=flag!=0;
   if(!r.key||flag>1||!ids.insert((std::uint64_t(r.key)<<8)|r.level).second)throw std::invalid_argument("Invalid quest identity");
   r.plays=scoutRead<std::int32_t>(object,8);r.clears=scoutRead<std::int32_t>(object,0xc);r.dailyPlays=scoutRead<std::int32_t>(object,0x10);
   r.campaign=scoutRead<std::int32_t>(object,0x38);r.remaining=scoutRead<std::int32_t>(object,0x3c);r.opened=scoutRead<std::int64_t>(object,0x40);r.closed=scoutRead<std::int64_t>(object,0x48);
   unsigned last=0;bool first=true;
   for(auto objective:nativeQuestTree(static_cast<const unsigned char *>(object)+0x20,256)){
    auto id=scoutRead<std::uint8_t>(objective,0x19),clear=scoutRead<std::uint8_t>(objective,0x1a);
    if(clear>1||(!first&&id<=last))throw std::invalid_argument("Invalid quest objective");first=false;last=id;r.objectives.push_back({id,clear!=0});
   }
   group.records.push_back(std::move(r));++total;
  }
  out.groups.push_back(std::move(group));
 }
 if(out.owner!=scoutRead<std::uint64_t>(api,0x80))throw std::invalid_argument("Quest owner changed");return out;
}
}
