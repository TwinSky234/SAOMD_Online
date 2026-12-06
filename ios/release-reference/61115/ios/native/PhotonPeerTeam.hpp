#pragma once
#include "PhotonRoomProperties.hpp"
#include "NativeFormation.hpp"
#include <string>
namespace saomd {
// Same v1 scalar player-property protocol as Android coop_peer_profile_v65.js.
// The UID comes from the authenticated actor mapping, never from this table.
struct PhotonPeerCharacter {std::uint32_t id=0,master=0,level=0;};
struct PhotonPeerTeam {
 std::uint64_t owner=0;std::array<PhotonPeerCharacter,3> characters{};std::string name;std::uint32_t title=0;
 bool valid(bool allowUnselected=false)const{
  if(owner<100000000||owner>INT32_MAX||
     (!characters[0].id&&(!allowUnselected||characters[1].id||characters[2].id)))return false;
  for(unsigned i=0;i<3;++i){auto c=characters[i];
   if(!c.id){if(c.master||c.level)return false;continue;}
   if(c.id>4096||!c.master||!c.level||c.level>1000)return false;
   for(unsigned j=0;j<i;++j)if(characters[j].id==c.id)return false;
  }return true;
 }
};
inline PhotonPeerTeam photonTeamForFormation(std::uint64_t owner,const NativeFormationRow &formation,
    const std::vector<ScoutRosterRow> &roster,bool allowUnselected=false){
 PhotonPeerTeam result;result.owner=owner;
 for(unsigned i=0;i<3;++i){auto id=formation.characters[i];if(!id)continue;bool found=false;
  for(const auto &row:roster)if(row.id==id){if(found||row.owner!=owner)throw std::invalid_argument("Selected character ownership mismatch");found=true;result.characters[i]={row.id,row.master,row.level};}
  if(!found)throw std::invalid_argument("Selected character absent");
 }
 if(!result.valid(allowUnselected))throw std::invalid_argument("Selected team cannot use v1 protocol");return result;
}
inline PhotonPeerTeam selectedPhotonTeam(const NativeFormationState &state,const std::vector<ScoutRosterRow> &roster){
 const NativeFormationRow *selected=nullptr;
 for(const auto &row:state.formations)if(row.id==state.selected){if(selected)throw std::invalid_argument("Duplicate selected formation");selected=&row;}
 if(!selected)throw std::invalid_argument("Selected formation absent");
 return photonTeamForFormation(state.owner,*selected,roster);
}
inline constexpr const char *PhotonPeerFields[]={"saomd_coop_profile_v1","saomd_coop_c1","saomd_coop_m1","saomd_coop_l1","saomd_coop_c2","saomd_coop_m2","saomd_coop_l2","saomd_coop_c3","saomd_coop_m3","saomd_coop_l3"};
inline bool readPhotonPeerTeam(PhotonRoomFunctions f,const void *table,std::uint64_t mappedOwner,PhotonPeerTeam &out,bool allowUnselected=false){
 if(!f.valid()||!table)return false;std::array<std::uint64_t,10> values{};
 for(unsigned i=0;i<values.size();++i){auto name=PhotonPeerFields[i];auto field=f.find(table,&name);auto value=field?f.scalar(field):nullptr;
  if(!value)return false;std::memcpy(&values[i],value,8);
 }
 if(values[0]!=1)return false;PhotonPeerTeam result;result.owner=mappedOwner;
 for(unsigned i=0;i<3;++i){for(unsigned j=0;j<3;++j)if(values[1+i*3+j]>UINT32_MAX)return false;
  result.characters[i]={std::uint32_t(values[1+i*3]),std::uint32_t(values[2+i*3]),std::uint32_t(values[3+i*3])};}
 if(!result.valid(allowUnselected))return false;out=result;return true;
}
// Only a private table is edited. A partial/failed SDK write is never published.
class PhotonPeerProperties final {
 alignas(8) unsigned char table_[72]{};void (*destroy_)(void *);bool valid_=false;
public:
 PhotonPeerProperties(void *(*empty)(void *),void (*destroy)(void *),PhotonRoomFunctions f,const PhotonPeerTeam &team,bool allowUnselected=false):destroy_(destroy){
  if(!empty||!destroy_||!f.valid()||!team.valid(allowUnselected))throw std::invalid_argument("Peer team unavailable");
  empty(table_);
  try{
   std::array<std::uint64_t,10> values{1};for(unsigned i=0;i<3;++i){values[1+i*3]=team.characters[i].id;values[2+i*3]=team.characters[i].master;values[3+i*3]=team.characters[i].level;}
   for(unsigned i=0;i<values.size();++i){
    struct Key {PhotonRoomKey k;PhotonRoomFunctions f;~Key(){f.destroyKey(k.bytes);}} key{f.key(PhotonPeerFields[i]),f};
    struct Value {alignas(8) unsigned char bytes[48]{};PhotonRoomFunctions f;bool made=false;~Value(){if(made)f.destroyValue(bytes);}} value{{},f};
    const int size=1;f.construct(value.bytes,&values[i],0x6c,0,0,&size,true);value.made=true;f.put(table_,key.k.bytes,value.bytes);
   }
   PhotonPeerTeam observed;valid_=readPhotonPeerTeam(f,table_,team.owner,observed,allowUnselected);
   if(valid_)for(unsigned i=0;i<3;++i){auto a=team.characters[i],b=observed.characters[i];if(a.id!=b.id||a.master!=b.master||a.level!=b.level)valid_=false;}
  }catch(...){destroy_(table_);throw;}
 }
 ~PhotonPeerProperties(){destroy_(table_);}
 PhotonPeerProperties(const PhotonPeerProperties&)=delete;PhotonPeerProperties&operator=(const PhotonPeerProperties&)=delete;
 bool valid()const{return valid_;}const void *data()const{return valid_?table_:nullptr;}
};
}
