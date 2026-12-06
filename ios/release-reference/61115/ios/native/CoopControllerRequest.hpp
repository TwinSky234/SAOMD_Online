#pragma once
#include "NativeValue.hpp"
#include "CoopFreeCatalog.hpp"
#include <array>
namespace saomd {
// Borrow the game's entries without rehashing them through a newer libc++.
// Never copy, move or destroy the original request map or its Values.
inline const NativeValue &coopRequestField(const NativeValueMap &body,const std::string &key){
 for(const auto &entry:body)if(entry.first==key)return entry.second;
 throw std::invalid_argument("Missing original co-op field: "+key);
}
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
 auto integer=[&](const std::string &key,std::uint32_t low,std::uint32_t high){
  try{return coopRequestInteger(coopRequestField(body,key),low,high);}
  catch(const std::invalid_argument &e){throw std::invalid_argument(key+": "+e.what());}
 };
 CoopCreateSelection result{};result.quest=integer("quest_key",1,INT32_MAX);
 result.level=static_cast<std::uint8_t>(integer("level",1,255));
 result.difficulty=originalCoopDifficulty(result.quest,result.level);
 if(!result.difficulty)throw std::invalid_argument("Original entry requirements not integrated");
 result.event=integer("master_event_id",0,INT32_MAX);
 const auto questEvent=conditionFreeCoopEvent(result.quest);
 const bool guildCastle=questEvent==450101||questEvent==450201;
 const bool guildRanking=result.difficulty==2&&guildRankingCoopEvent(questEvent);
 if(guildCastle&&result.event!=questEvent)throw std::invalid_argument("Guild castle event does not match the quest");
 if(guildRanking&&result.event!=questEvent)throw std::invalid_argument("Guild ranking event does not match the quest");
 for(unsigned i=0;i<3;++i){
  const auto field="user_slot"+std::to_string(i+1)+"_lock";
  const auto lock=integer(field,0,guildCastle||guildRanking?4:1);
  // The original mode-4 Guild battle launcher pins each slot to Guild Only.
  if(guildRanking&&lock!=4)throw std::invalid_argument(field+": Guild ranking requires Guild Only");
  if(lock>1&&lock!=4)throw std::invalid_argument(field+": Unsupported guild room slot");
  result.locks[i]=lock;
 }
 result.comment=coopRequestString(coopRequestField(body,"comment"),512);result.assets=coopRequestString(coopRequestField(body,"assets_version"),256);return result;
}
inline std::string originalCoopJoinRoom(const NativeValueMap &body,bool byKey){
 if(body.size()!=2)throw std::invalid_argument("Unexpected original join fields");
 coopRequestString(coopRequestField(body,"assets_version"),256);
 auto room=byKey?coopRequestString(coopRequestField(body,"room_key"),5):std::to_string(coopRequestInteger(coopRequestField(body,"id"),10000,99999));
 if(room.size()!=5||room.find_first_not_of("0123456789")!=std::string::npos)throw std::invalid_argument("Original room number unavailable");return room;
}
}
