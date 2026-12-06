#include "../native/CoopPeerProfileDelivery.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks,starts,ends;static bool wantedProgress,wantedBackups;
static void require(bool n){if(!n)std::abort();++checks;}
static void begin(){++starts;}
static void parse(void *object,void *unused,const saomd::NativeValueMap *map,const std::int32_t *responseValue){
 auto closure=static_cast<saomd::CoopPeerHTTPClosure *>(object);require(!unused&&closure->progress==wantedProgress&&closure->renderBackups==wantedBackups);
 require(map->at("profile").asVector().size()==1);if(closure->progress)++ends;
 require(responseValue&&*responseValue==0);
 std::vector<void *> profiles{reinterpret_cast<void *>(0x1234)};const std::string message;
 closure->completion(&profiles,true,message);require(profiles.size()==1);
}
int main(){using namespace saomd;PhotonPeerTeam team{987654321,{{{3,35001,1},{0,0,0},{2,35001,80}}}};
 auto map=coopPeerProfilePayload({team},123456789,2);unsigned calls=0;
 for(bool progress:{false,true})for(bool backups:{false,true}){wantedProgress=progress;wantedBackups=backups;
  deliverCoopPeerProfiles([&](std::vector<void *> *profiles,bool ok,const std::string &message){require(profiles&&ok&&message.empty()&&profiles->at(0)==reinterpret_cast<void *>(0x1234));++calls;},map.asMap(),parse,progress,backups,begin);
 }
 require(calls==4&&starts==2&&ends==2);
 bool failed=false;try{deliverCoopPeerProfiles({},map.asMap(),parse,false,false,begin);}catch(const std::invalid_argument &){failed=true;}require(failed&&calls==4);
 std::printf("PASS: %u original peer callback ABI, borrowed-vector lifetime and request-flag assertions.\n",checks);
}
