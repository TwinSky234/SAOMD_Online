#include "../native/PhotonPeerTeam.hpp"
#include <map>
#include <string>
#include <cstdio>
#include <cstdlib>
static unsigned checks,objects,tables;static bool discard;
static void require(bool n){if(!n)std::abort();++checks;}
struct Object {std::uint64_t value=0;unsigned type=0x6c,dimensions=0;char key[32]{};};
struct Table {std::map<std::string,Object> *rows;};
static saomd::PhotonRoomKey key(const char *name){saomd::PhotonRoomKey k{};static_assert(sizeof(Object)<=sizeof(k));auto o=new(k.bytes)Object{};std::strcpy(o->key,name);++objects;return k;}
static void destroy(void *p){static_cast<Object *>(p)->~Object();require(objects>0);--objects;}
static void *construct(void *p,const void *n,std::uint8_t t,std::uint8_t c,unsigned d,const int *size,bool copy){require(t==0x6c&&!c&&!d&&size&&*size==1&&copy);auto o=new(p)Object{};std::memcpy(&o->value,n,8);++objects;return p;}
static void put(void *t,const void *k,const void *v){if(!discard)(*static_cast<Table *>(t)->rows)[static_cast<const Object *>(k)->key]=*static_cast<const Object *>(v);}
static const void *find(const void *t,const char *const *k){auto rows=static_cast<const Table *>(t)->rows;auto i=rows->find(*k);return i==rows->end()?nullptr:&i->second;}
static const std::uint64_t *scalar(const void *v){auto o=static_cast<const Object *>(v);return o->type==0x6c&&!o->dimensions?&o->value:nullptr;}
static void *copy(void *p,const void *s){auto t=new(p)Table{new std::map<std::string,Object>(*static_cast<const Table *>(s)->rows)};++tables;return t;}
static void destroyTable(void *p){auto t=static_cast<Table *>(p);delete t->rows;t->~Table();require(tables>0);--tables;}
int main(){using namespace saomd;PhotonRoomFunctions f{key,destroy,construct,destroy,put,find,scalar};PhotonTableFunctions tf{copy,destroyTable};
 NativeFormationState state{123456789,2,{{1,{1,0,0},{}},{2,{3,0,2},{}}}};
 std::vector<ScoutRosterRow> roster{{nullptr,1,101,10,state.owner},{nullptr,2,202,80,state.owner},{nullptr,3,303,100,state.owner}};
 auto team=selectedPhotonTeam(state,roster);require(team.valid()&&team.characters[0].master==303&&team.characters[2].level==80&&!team.characters[1].id);
 std::map<std::string,Object> rows;rows["uid"].value=state.owner;Table original{&rows};
 {PhotonPeerProperties published(tf,f,&original,team);require(published.valid());require(rows.size()==1&&rows.at("uid").value==state.owner);
  auto output=static_cast<const Table *>(published.data())->rows;require(output->size()==11&&output->at("uid").value==state.owner);
  require(output->at("saomd_coop_profile_v1").value==1&&output->at("saomd_coop_c2").value==0);
  PhotonPeerTeam peer;require(readPhotonPeerTeam(f,published.data(),987654321,peer)&&peer.owner==987654321&&peer.characters[0].master==303);
  auto reject=[&](){PhotonPeerTeam sentinel;sentinel.owner=42;require(!readPhotonPeerTeam(f,published.data(),987654321,sentinel)&&sentinel.owner==42);};
  auto saved=*output;
  for(auto name:PhotonPeerFields){output->erase(name);reject();*output=saved;}
  output->at("saomd_coop_profile_v1").value=2;reject();*output=saved;
  output->at("saomd_coop_c3").value=3;reject();*output=saved;
  output->at("saomd_coop_l2").value=1;reject();*output=saved;
  output->at("saomd_coop_c1").value=4097;reject();*output=saved;
  output->at("saomd_coop_l1").value=1001;reject();*output=saved;
  output->at("saomd_coop_m1").value=UINT64_MAX;reject();*output=saved;
  output->at("saomd_coop_l1").type=0x69;reject();*output=saved;
  output->at("saomd_coop_l1").dimensions=1;reject();*output=saved;
  require(!readPhotonPeerTeam(f,published.data(),1,peer));
 }
 require(!objects&&!tables);discard=true;{PhotonPeerProperties failed(tf,f,&original,team);require(!failed.valid()&&!failed.data());}discard=false;
 auto rejected=[&](){bool failed=false;try{selectedPhotonTeam(state,roster);}catch(const std::invalid_argument &){failed=true;}require(failed);};
 state.selected=9;rejected();state.selected=2;roster[2].owner=9;rejected();roster[2].owner=state.owner;
 state.formations[1].characters[2]=3;rejected();
 require(!objects&&!tables&&rows.size()==1&&state.selected==2&&state.formations[0].characters[0]==1);
 std::printf("PASS: %u cross-platform peer team, selected formation, malformed property and lifetime assertions.\n",checks);
}
