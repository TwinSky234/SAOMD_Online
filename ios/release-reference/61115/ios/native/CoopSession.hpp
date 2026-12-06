#pragma once
#include <cstdint>
#include <string>
#include <unordered_set>
#include <vector>
#include <stdexcept>
namespace saomd {
// Session bookkeeping only. Never manufactures Photon callbacks or starts a
// quest; every transition below must be observed from the original SDK/game.
class CoopSession final {
public:enum class Phase {Idle,AwaitNativeRoom,Lobby,Loading,Battle,Returning,NeedsReconnect};
private:
  std::uint64_t generation_=0;Phase phase_=Phase::Idle;std::string room_,session_;
  std::unordered_set<std::uint32_t> roster_,ready_;bool directory_seen_=false;
  bool current(std::uint64_t n)const{return n==generation_ && phase_!=Phase::Idle;}
  void clear(){room_.clear();session_.clear();roster_.clear();ready_.clear();directory_seen_=false;phase_=Phase::Idle;++generation_;}
public:
  std::uint64_t begin(const std::string &room,const std::string &session){
    if(phase_!=Phase::Idle || room.size()!=5 || room.find_first_not_of("0123456789")!=std::string::npos || session.size()!=36)
      throw std::invalid_argument("Original multiplayer session not idle/valid");
    for(std::size_t i=0;i<session.size();++i){bool hyphen=i==8||i==13||i==18||i==23;
      if(hyphen?session[i]!='-':std::string("0123456789abcdef").find(session[i])==std::string::npos)
        throw std::invalid_argument("Invalid session UUID");}
    ++generation_;room_=room;session_=session;phase_=Phase::AwaitNativeRoom;return generation_;
  }
  bool directoryObserved(std::uint64_t n,const std::string &room){if(!current(n)||room!=room_)return false;directory_seen_=true;return true;}
  bool nativeRoomJoined(std::uint64_t n,const std::string &room){if(!current(n)||room!=room_||phase_!=Phase::AwaitNativeRoom)return false;phase_=Phase::Lobby;return true;}
  bool nativeRoster(std::uint64_t n,const std::vector<std::uint32_t> &ids){
    if(!current(n)||phase_!=Phase::Lobby||ids.empty()||ids.size()>3)return false;
    std::unordered_set<std::uint32_t> next;
    for(auto id:ids)if(id<100000000||id>INT32_MAX||!next.insert(id).second)return false;
    roster_=std::move(next);ready_.clear();return true;
  }
  bool nativeLoading(std::uint64_t n){if(!current(n)||phase_!=Phase::Lobby)return false;phase_=Phase::Loading;ready_.clear();return true;}
  bool nativeReadyObserved(std::uint64_t n,std::uint32_t id){if(!current(n)||phase_!=Phase::Loading||!roster_.count(id))return false;ready_.insert(id);return true;}
  bool nativeQuestStarted(std::uint64_t n){if(!current(n)||phase_!=Phase::Loading)return false;phase_=Phase::Battle;return true;}
  bool nativeQuestEnded(std::uint64_t n){if(!current(n)||(phase_!=Phase::Battle&&phase_!=Phase::Loading))return false;phase_=Phase::Returning;ready_.clear();return true;}
  bool nativeRoomLeft(std::uint64_t n){if(!current(n))return false;clear();return true;}
  bool returnTimedOut(std::uint64_t n){if(!current(n)||phase_!=Phase::Returning)return false;phase_=Phase::NeedsReconnect;return true;}
  bool nativePeerReset(std::uint64_t n){if(!current(n)||phase_!=Phase::NeedsReconnect)return false;clear();return true;}
  Phase phase()const{return phase_;}std::size_t readyCount()const{return ready_.size();}
  std::size_t rosterCount()const{return roster_.size();}std::uint64_t generation()const{return generation_;}
};
}
