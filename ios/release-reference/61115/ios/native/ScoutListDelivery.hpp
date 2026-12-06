#pragma once
#include "NativeCallback.hpp"
#include "NativeValue.hpp"
#include <functional>
namespace saomd {
using LotteryPointers=std::vector<void *>;
using ScoutLocks=std::vector<std::uint32_t>;
struct ScoutHTTPClosure {void *unused=nullptr,*driver=nullptr;
  std::function<void(const LotteryPointers &,bool,const ScoutLocks &)> completion;};
static_assert(sizeof(ScoutHTTPClosure)==48);
static_assert(offsetof(ScoutHTTPClosure,completion)==16);
using ScoutListParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
class ScoutListDelivery final {
  NativeCallback callback_;bool consumed_=false;
public:
  ScoutListDelivery(const void *container,const void *table):callback_(container,table){}
  void fail(){if(consumed_)return;consumed_=true;LotteryPointers empty;ScoutLocks locks;
    callback_.invoke<const LotteryPointers &,bool,const ScoutLocks &>(empty,false,locks);}
  bool deliver(const NativeValueMap &map,ScoutListParser parser){
    if(consumed_||!parser)throw std::invalid_argument("Scout list callback unavailable");
    bool called=false,success=false;ScoutHTTPClosure closure;
    closure.completion=[&](const LotteryPointers &rows,bool ok,const ScoutLocks &locks){
      if(called||consumed_)throw std::runtime_error("Duplicate Scout list completion");called=true;consumed_=true;
      callback_.invoke<const LotteryPointers &,bool,const ScoutLocks &>(rows,ok,locks);success=ok;
    };
    const std::int32_t response=200;parser(&closure,nullptr,&map,&response);
    if(!called)throw std::runtime_error("Original Scout list parser did not complete");return success;
  }
};
}
