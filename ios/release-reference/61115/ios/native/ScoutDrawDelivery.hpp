#pragma once
#include "NativeCallback.hpp"
#include "NativeValue.hpp"
#include <functional>
namespace saomd {
// Deliberately opaque: the original parser constructs/destroys its own result.
// Android's different LotteryResult layout must never be allocated here.
struct OriginalLotteryResult;
struct ScoutDrawHTTPClosure {void *unused=nullptr,*driver=nullptr;
  std::function<void(OriginalLotteryResult &,bool,std::int32_t,const std::string &)> completion;};
static_assert(sizeof(ScoutDrawHTTPClosure)==48);
static_assert(offsetof(ScoutDrawHTTPClosure,completion)==16);
using ScoutDrawParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
class ScoutDrawDelivery final {
  NativeCallback callback_;bool consumed_=false;
public:
  ScoutDrawDelivery(const void *container,const void *table):callback_(container,table){}
  bool consumed()const{return consumed_;}
  void fail(ScoutDrawParser parser){if(!consumed_){NativeValueMap empty;dispatch(empty,parser,503);}}
  bool deliver(const NativeValueMap &map,ScoutDrawParser parser){return dispatch(map,parser,200);}
  // Recovery only: parse a borrowed ORIGINAL result and notify its UI without
  // calling the ownership/grant consumer a second time.
  using Presenter=std::function<void(OriginalLotteryResult &,bool,std::int32_t,const std::string &)>;
  bool present(const NativeValueMap &map,ScoutDrawParser parser,Presenter presenter){
    if(!presenter)throw std::invalid_argument("Scout UI presenter unavailable");
    return dispatch(map,parser,200,std::move(presenter));
  }
private:
  bool dispatch(const NativeValueMap &map,ScoutDrawParser parser,std::int32_t response,Presenter presenter={}){
    if(consumed_||!parser)throw std::invalid_argument("Scout draw callback unavailable");
    bool called=false,success=false;ScoutDrawHTTPClosure closure;
    closure.completion=[&](OriginalLotteryResult &result,bool ok,std::int32_t code,const std::string &message){
      if(called||consumed_)throw std::runtime_error("Duplicate Scout draw completion");called=true;consumed_=true;
      // Result is borrowed only for this synchronous callback. The original
      // parser frees vectors and maps after returning; never retain its address.
      if(presenter)presenter(result,ok,code,message);
      else callback_.invoke<OriginalLotteryResult &,bool,std::int32_t,const std::string &>(result,ok,code,message);
      success=ok;
    };
    parser(&closure,nullptr,&map,&response);
    if(!called)throw std::runtime_error("Original Scout draw parser did not complete");return success;
  }
};
}
