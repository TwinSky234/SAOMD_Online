#pragma once
#include "NativeValue.hpp"
#include <functional>
namespace saomd {
using CoopUpdateReply=std::function<void(void *,bool,std::int32_t,std::int32_t)>;
using CoopUpdateDriver=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const NativeValueMap &,CoopUpdateReply);
struct CoopUpdateHTTPClosure {void *unused=nullptr,*driver=nullptr;CoopUpdateReply completion;};
static_assert(offsetof(CoopUpdateHTTPClosure,completion)==0x10);
static_assert(sizeof(CoopUpdateHTTPClosure)==0x30);
using CoopUpdateParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
inline void deliverOriginalCoopDeparture(CoopUpdateReply callback,CoopUpdateParser parser){
 if(!callback||!parser)throw std::invalid_argument("Original departure acknowledgement unavailable");
 CoopUpdateHTTPClosure closure;closure.completion=std::move(callback);
 // ResponseValue is the game's enum, not an HTTP status. Match the working
 // Android original-parser departure acknowledgement (success value0).
 NativeValueMap map{{"code",NativeValue::signedInteger(0)}};const std::int32_t responseValue=0;
 parser(&closure,nullptr,&map,&responseValue);
}
}
