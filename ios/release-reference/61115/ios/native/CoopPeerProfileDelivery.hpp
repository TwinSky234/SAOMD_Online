#pragma once
#include "CoopPeerProfilePayload.hpp"
#include <functional>
namespace saomd {
using CoopPeerReply=std::function<void(std::vector<void *> *,bool,const std::string &)>;
using CoopPeerFetch=void(*)(void *,const std::string &,const std::string &,std::uint64_t,CoopPeerReply,bool,bool,bool,bool,bool);
struct CoopPeerHTTPClosure {
 void *unused=nullptr,*driver=nullptr;CoopPeerReply completion;
 bool renderBackups=false,progress=false;
};
static_assert(offsetof(CoopPeerHTTPClosure,completion)==0x10);
static_assert(offsetof(CoopPeerHTTPClosure,renderBackups)==0x30);
static_assert(offsetof(CoopPeerHTTPClosure,progress)==0x31);
using CoopPeerParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
// Synchronous original parser; its vector itself is borrowed only during the
// callback. The original GameApi continuation takes ownership of UserProfiles.
inline void deliverCoopPeerProfiles(CoopPeerReply callback,const NativeValueMap &map,
    CoopPeerParser parser,bool progress,bool backups,void(*beginProgress)()){
 if(!callback||!parser||!beginProgress||map.at("profile").asVector().empty())throw std::invalid_argument("Peer profile delivery unavailable");
 CoopPeerHTTPClosure closure;closure.completion=std::move(callback);closure.progress=progress;closure.renderBackups=backups;
 if(progress)beginProgress(); // Matches original RealDriver57d0ec, parser ends it.
 const std::int32_t responseValue=0;parser(&closure,nullptr,&map,&responseValue);
}
}
