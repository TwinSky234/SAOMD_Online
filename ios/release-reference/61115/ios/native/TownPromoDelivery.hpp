#pragma once
#include "NativeCallback.hpp"
#include "NativeValue.hpp"
#include <functional>
namespace saomd {
using BannerPointers=std::vector<void *>;
using BannerReply=std::function<void(BannerPointers &,bool)>;
struct BannerHTTPClosure {void *unused=nullptr,*driver=nullptr;BannerReply completion;};
static_assert(sizeof(BannerHTTPClosure)==48);
static_assert(offsetof(BannerHTTPClosure,completion)==16);
using BannerParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
class TownPromoDelivery final {
 NativeCallback callback_;bool consumed_=false;
public:
 TownPromoDelivery(const void *container,const void *table):callback_(container,table){}
 void fail(){if(consumed_)return;consumed_=true;BannerPointers empty;callback_.invoke<BannerPointers &,bool>(empty,false);}
 void deliver(const NativeValueMap &map,BannerParser parser){
  if(consumed_||!parser)throw std::invalid_argument("Town promotion callback unavailable");
  bool called=false;BannerHTTPClosure closure;
  closure.completion=[&](BannerPointers &rows,bool ok){
   if(called||consumed_)throw std::runtime_error("Duplicate Town promotion completion");called=true;consumed_=true;
   callback_.invoke<BannerPointers &,bool>(rows,ok);
  };
  const std::int32_t response=200;parser(&closure,nullptr,&map,&response);
  if(!called)throw std::runtime_error("Original Town promotion parser did not complete");
 }
};
}
