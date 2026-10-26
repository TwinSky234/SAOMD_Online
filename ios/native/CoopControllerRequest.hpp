#pragma once
#include "NativeValue.hpp"
#include "CoopFreeCatalog.hpp"
#include <array>
namespace saomd {
inline std::uint32_t coopRequestInteger(const NativeValue &value,std::uint32_t low,std::uint32_t high){
 if(value.tag()!=2&&value.tag()!=3)throw std::invalid_argument("Original co-op integer required");
 std::uint32_t n;std::memcpy(&n,&value,4);
 if(n<low||n>high)throw std::invalid_argument("Original co-op integer out of range");return n;
}
inline std::string coopRequestString(const NativeValue &value,std::size_t limit){
 if(value.tag()!=9)throw std::invalid_argument("Original co-op string required");
 auto text=*static_cast<const std::string *>(value.data());
 if(text.size()>limit||text.find('\0')!=std::string::npos)throw std::invalid_argument("Original co-op string out of range");return text;
}
struct CoopCreateSelection {std::uint32_t quest,event;std::uint8_t level,difficulty;std::array<std::uint32_t,3> locks;std::string comment,assets;};
inline CoopCreateSelection originalCoopCreateSelection(const NativeValueMap &body){
 if(body.size()!=8)throw std::invalid_argument("Unexpected original create fields");
 CoopCreateSelection result{};result.quest=coopRequestInteger(body.at("quest_key"),1,INT32_MAX);
 result.level=static_cast<std::uint8_t>(coopRequestInteger(body.at("level"),1,255));
 result.difficulty=conditionFreeCoopDifficulty(result.quest,result.level);
 if(!result.difficulty)throw std::invalid_argument("Original entry requirements not integrated");
 for(unsigned i=0;i<3;++i)result.locks[i]=coopRequestInteger(body.at("user_slot"+std::to_string(i+1)+"_lock"),0,1);
 result.event=coopRequestInteger(body.at("master_event_id"),0,INT32_MAX);
 result.comment=coopRequestString(body.at("comment"),512);result.assets=coopRequestString(body.at("assets_version"),256);return result;
}
inline std::string originalCoopJoinRoom(const NativeValueMap &body,bool byKey){
 if(body.size()!=2)throw std::invalid_argument("Unexpected original join fields");
 coopRequestString(body.at("assets_version"),256);
 auto room=byKey?coopRequestString(body.at("room_key"),5):std::to_string(coopRequestInteger(body.at("id"),10000,99999));
 if(room.size()!=5||room.find_first_not_of("0123456789")!=std::string::npos)throw std::invalid_argument("Original room number unavailable");return room;
}
}
