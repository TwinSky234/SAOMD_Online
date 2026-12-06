#pragma once
#include <string>
#include <cstdint>
namespace saomd {
inline bool privateRoomNumber(const std::string &s){return s.size()==5&&s.find_first_not_of("0123456789")==std::string::npos;}
// Only the original CREATE continuation may route its transient room/public
// number to the authenticated directory reservation. This never admits a peer.
inline bool routeOriginalCoopCreate(bool owner,bool host,bool bound,unsigned state,
 std::uint32_t partyID,std::uint64_t partyOwner,std::uint64_t local,
 const std::string &key,const std::string &reserved,const std::string &name,const std::string &number){
 if(!owner||!host||!bound||state!=3||!local||partyOwner!=local||!privateRoomNumber(reserved)||key!=reserved)return false;
 unsigned id=0;for(auto c:reserved)id=id*10+unsigned(c-'0');
 return partyID==id&&(name.empty()||privateRoomNumber(name))&&(number.empty()||privateRoomNumber(number));
}
}
