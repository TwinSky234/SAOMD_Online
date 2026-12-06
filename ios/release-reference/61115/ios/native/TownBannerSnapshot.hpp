#pragma once
#include <cstdint>
#include <cstring>
#include <map>
#include <memory>
#include <stdexcept>
#include <tuple>
#include <vector>
namespace saomd {
// Original parser5d0afc allocates these 12-byte records. GameApi41294c
// deletes them on refresh, whereas BannerWidget61377c shallow-copies their
// pointers at6137e4. Keep immutable presentation copies for existing widgets;
// the original GameApi retains ownership of its own records.
struct TownBannerRecord {std::uint32_t id;std::uint8_t position;std::uint8_t padding[3];std::int32_t closedAt;};
static_assert(sizeof(TownBannerRecord)==12);
// A newly created Town Widget may receive an empty native vector while the
// asynchronous catalogue refresh is outstanding. A same-owner verified cache
// is authoritative even when empty: expired/removed promotions stay hidden.
inline std::vector<TownBannerRecord> activeTownBannerCache(const std::vector<TownBannerRecord> &cache,std::int64_t now){
 if(cache.size()>16||now<1||now>INT32_MAX)throw std::invalid_argument("Invalid Town banner cache");
 std::vector<TownBannerRecord> active;
 for(auto row:cache){
  if(!row.id||row.position!=2||row.closedAt<=0)throw std::invalid_argument("Invalid cached Town banner");
  if(now<row.closedAt)active.push_back(row);
 }
 return active;
}
class TownBannerSnapshots {
 using Key=std::tuple<std::uint32_t,std::uint8_t,std::int32_t>;
 std::map<Key,std::unique_ptr<TownBannerRecord>> records_;
public:
 std::vector<void *> copy(const std::vector<void *> &source){
  if(source.size()>16)throw std::invalid_argument("Oversized Town banner vector");
  std::vector<void *> result;result.reserve(source.size());
  for(auto pointer:source){
   if(!pointer)throw std::invalid_argument("Missing Town banner record");
   TownBannerRecord row{};std::memcpy(&row,pointer,sizeof(row));
   if(!row.id||row.position!=2||row.closedAt<=0)throw std::invalid_argument("Invalid Town banner record");
   Key key{row.id,row.position,row.closedAt};auto found=records_.find(key);
   if(found==records_.end()){
    if(records_.size()>=512)throw std::runtime_error("Town banner snapshot limit");
    found=records_.emplace(key,std::make_unique<TownBannerRecord>(row)).first;
   }
   result.push_back(found->second.get());
  }
  return result;
 }
 std::size_t size()const{return records_.size();}
};
}
