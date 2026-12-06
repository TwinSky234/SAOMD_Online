#pragma once
#include "NativeCallback.hpp"
#include "NativeValue.hpp"
#include <functional>
namespace saomd {
using CoopSearchReply=std::function<void(std::vector<void *> *,bool)>;
using CoopSearchDriver=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const NativeValueMap &,CoopSearchReply);
struct CoopSearchHTTPClosure {void *unused=nullptr,*driver=nullptr;CoopSearchReply completion;};
static_assert(offsetof(CoopSearchHTTPClosure,completion)==0x10);
static_assert(sizeof(CoopSearchHTTPClosure)==48);
using CoopSearchParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
class CoopSearchDelivery {
 NativeCallback callback_;bool used_=false,transferred_=false;
public:
 CoopSearchDelivery(const void *container,const void *table):callback_(container,table){}
 bool transferred()const{return transferred_;}
 bool fail(bool current){if(used_)return false;used_=true;if(!current)return false;callback_.invoke<std::vector<void *> *,bool>(nullptr,false);return true;}
 bool deliver(const NativeValueMap &map,CoopSearchParser parser){
  if(used_||!parser)throw std::invalid_argument("Search callback unavailable");
  if(map.at("data").asVector().size()>32)throw std::invalid_argument("Search result too large");
  used_=true;bool called=false;CoopSearchHTTPClosure closure;
  closure.completion=[&](std::vector<void *> *parties,bool ok){
   if(called)throw std::runtime_error("Repeated search callback");called=true;
   if(!ok||!parties){callback_.invoke<std::vector<void *> *,bool>(nullptr,false);return;}
   // GameApi42dee8 copies the pointer vector into API+280 and owns each Party.
   // The parser owns only this borrowed vector's backing buffer.
   transferred_=true;callback_.invoke<std::vector<void *> *,bool>(parties,true);
  };
  const std::int32_t code=0;
  try{parser(&closure,nullptr,&map,&code);}catch(...){if(!called){called=true;callback_.invoke<std::vector<void *> *,bool>(nullptr,false);}throw;}
  if(!called)callback_.invoke<std::vector<void *> *,bool>(nullptr,false);
  return transferred_;
 }
};
struct CoopSearchSelection {std::uint32_t quest=0,event=0;bool guildOnly=false,friendsOnly=false;};
inline CoopSearchSelection originalCoopSearchSelection(const std::string &uri){
 const std::string base="quest-board/party/search";CoopSearchSelection out;
 if(uri==base)return out;
 if(uri=="quest-board/party/guild"){out.guildOnly=true;return out;}
 if(uri=="quest-board/party/friend"){out.friendsOnly=true;return out;}
 if(uri.size()>256||uri.compare(0,base.size()+1,base+"?"))throw std::invalid_argument("Unsupported original search route");
 std::size_t at=base.size()+1;bool quest=false,event=false;
 while(at<uri.size()){
  auto end=uri.find('&',at);if(end==std::string::npos)end=uri.size();auto eq=uri.find('=',at);
  if(eq==std::string::npos||eq>=end)throw std::invalid_argument("Malformed search query");
  auto name=uri.substr(at,eq-at),text=uri.substr(eq+1,end-eq-1);
  if(text.empty()||text.size()>10||text.find_first_not_of("0123456789")!=std::string::npos)throw std::invalid_argument("Invalid search selection");
  std::uint64_t n=std::stoull(text);if(!n||n>INT32_MAX)throw std::invalid_argument("Search selection out of range");
  if(name=="quest_key"&&!quest){quest=true;out.quest=static_cast<std::uint32_t>(n);}
  else if(name=="master_event_id"&&!event){event=true;out.event=static_cast<std::uint32_t>(n);}
  else throw std::invalid_argument("Unexpected/duplicate search filter");
  if(end==uri.size())return out;at=end+1;if(at==uri.size())throw std::invalid_argument("Empty search filter");
 }
 throw std::invalid_argument("Empty original search query");
}
}


