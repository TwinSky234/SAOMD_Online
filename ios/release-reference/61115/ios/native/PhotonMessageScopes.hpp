#pragma once
#include <cstdint>
#include <functional>
#include <unordered_map>
#include <utility>
namespace saomd {
// Own translated incoming buffers until the ORIGINAL borrowed MessageView has
// finished destruction. Its stack address may be reused on the next message.
class PhotonMessageScopes final {
public:struct Token {void *view=nullptr;std::uint64_t generation=0;};
private:
  struct Entry {void *handle;const void *packet;std::uint64_t actor,generation;bool constructed=false,destroying=false;};
  std::unordered_map<void *,Entry> views_;std::function<void(void *)> release_;std::uint64_t next_=0;
public:
  explicit PhotonMessageScopes(std::function<void(void *)> release):release_(std::move(release)){}
  // On rejection ownership remains with the caller. No live view is displaced.
  Token begin(void *view,void *handle,const void *packet,std::uint64_t actor){
    if(!release_||!view||!handle||!packet||views_.count(view)||views_.size()>=128||next_==UINT64_MAX)return {};
    auto n=++next_;views_.emplace(view,Entry{handle,packet,actor,n});return {view,n};
  }
  bool constructed(Token token,const void *packet,std::uint64_t actor,bool owns){
    auto at=views_.find(token.view);if(at==views_.end())return false;auto &e=at->second;
    if(e.generation!=token.generation||e.constructed||e.destroying||e.packet!=packet||e.actor!=actor||owns)return false;
    e.constructed=true;return true;
  }
  Token destructorEntered(void *view){
    auto at=views_.find(view);if(at==views_.end()||at->second.destroying)return {};
    at->second.destroying=true;return {view,at->second.generation};
  }
  bool destructorReturned(Token token){
    auto at=views_.find(token.view);if(at==views_.end()||at->second.generation!=token.generation||!at->second.destroying)return false;
    auto handle=at->second.handle;views_.erase(at);release_(handle);return true;
  }
  bool empty()const{return views_.empty();}
};
}
