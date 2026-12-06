#include "../native/CoopControllerRequest.hpp"
#include "../native/CoopControllerSession.hpp"
#include <cstdlib>
#include <cstdio>
using namespace saomd;
static unsigned checks;static void require(bool ok){if(!ok)std::abort();++checks;}
template<class F>void reject(F f){bool failed=false;try{f();}catch(const std::exception&){failed=true;}require(failed);}
int main(){
 NativeValueMap create{{"quest_key",NativeValue::signedInteger(4202021)},{"level",NativeValue::signedInteger(2)},
  {"user_slot1_lock",NativeValue::signedInteger(0)},{"user_slot2_lock",NativeValue::signedInteger(1)},{"user_slot3_lock",NativeValue::signedInteger(0)},
  {"comment",NativeValue::string("Let's play")},{"assets_version",NativeValue::string("actual-version")},{"master_event_id",NativeValue::signedInteger(0)}};
 auto selection=originalCoopCreateSelection(create);
 require(selection.quest==4202021&&selection.level==2&&selection.difficulty==2&&selection.locks[1]==1&&selection.comment=="Let's play"&&selection.assets=="actual-version");
 require(directoryCoopLevel(selection.quest,selection.level)==1&&originalCoopLevelFromDirectory(selection.quest,1,2)==2);
 require(!originalCoopDifficulty(4202021,1)&&!originalCoopLevelFromDirectory(4202021,2,2)&&!originalCoopLevelFromDirectory(4202021,1,1));
 for(const auto event:{450101,450201}){
  auto guild=create;
  guild["quest_key"]=NativeValue::signedInteger((event-1)*10+1);
  guild["master_event_id"]=NativeValue::signedInteger(event);
  for(const char *field:{"user_slot1_lock","user_slot2_lock","user_slot3_lock"})guild[field]=NativeValue::signedInteger(4);
  const auto room=originalCoopCreateSelection(guild);
  require((room.event==event&&room.level==2&&room.locks==std::array<std::uint32_t,3>{4,4,4}));
  guild["master_event_id"]=NativeValue::signedInteger(event==450101?450201:450101);
  reject([&]{originalCoopCreateSelection(guild);});
 }
 require(!guildRankingCoopEvent(450101)&&!guildRankingCoopEvent(490102)&&!guildRankingCoopEvent(491701));
 for(auto [quest,event]:{std::pair{4901001,490101},std::pair{4916004,491601}}){
  auto guild=create;
  guild["quest_key"]=NativeValue::signedInteger(quest);
  guild["master_event_id"]=NativeValue::signedInteger(event);
  for(const char *field:{"user_slot1_lock","user_slot2_lock","user_slot3_lock"})
   guild[field]=NativeValue::signedInteger(4);
  const auto room=originalCoopCreateSelection(guild);
  require((room.event==event&&room.level==2&&room.difficulty==2&&room.locks==std::array<std::uint32_t,3>{4,4,4}));
  for(int wrongEvent:{0,450101,event+100}){
   guild["master_event_id"]=NativeValue::signedInteger(wrongEvent);
   reject([&]{originalCoopCreateSelection(guild);});
  }
  guild["master_event_id"]=NativeValue::signedInteger(event);
  for(int wrongLock:{0,1,2,3}){
   guild["user_slot2_lock"]=NativeValue::signedInteger(wrongLock);
   reject([&]{originalCoopCreateSelection(guild);});
  }
 }
 auto ordinary=create;ordinary["user_slot2_lock"]=NativeValue::signedInteger(4);
 reject([&]{originalCoopCreateSelection(ordinary);});
 for(const auto &row:CoopFreeLevels){require(originalCoopDifficulty(row.quest,row.masterDifficulty)==row.masterDifficulty);require(directoryCoopLevel(row.quest,row.masterDifficulty)==1);require(originalCoopLevelFromDirectory(row.quest,1,row.masterDifficulty)==row.masterDifficulty);}
 // A borrowed old-ABI map may have hashes from the game's implementation.
 // Reads must use the entries, without altering/rebuilding the original buckets.
 std::vector<std::pair<void *,std::uint64_t>> hashes;
 for(auto &entry:create){auto address=reinterpret_cast<unsigned char *>(&entry)-8;std::uint64_t hash;std::memcpy(&hash,address,8);hashes.emplace_back(address,hash);std::uint64_t changed=hash^0x9e3779b97f4a7c15ULL;std::memcpy(address,&changed,8);}
 auto borrowed=originalCoopCreateSelection(create);require(borrowed.quest==4202021&&borrowed.level==2&&borrowed.event==0&&borrowed.locks==selection.locks);
 for(const auto &hash:hashes)std::memcpy(hash.first,&hash.second,8);
 require(create.at("quest_key").tag()==2);
 for(const char *key:{"quest_key","level","user_slot1_lock","user_slot2_lock","user_slot3_lock","comment","assets_version","master_event_id"}){
  auto bad=create;bad.erase(key);reject([&]{originalCoopCreateSelection(bad);});}
 for(auto entry:std::vector<std::pair<std::string,NativeValue>>{{"quest_key",NativeValue::signedInteger(1)},{"level",NativeValue::signedInteger(1)},
  {"level",NativeValue::boolean(true)},{"user_slot2_lock",NativeValue::signedInteger(2)},{"master_event_id",NativeValue::signedInteger(-1)},
  {"comment",NativeValue::string(std::string("a\0b",3))}}){auto bad=create;bad[entry.first]=entry.second;reject([&]{originalCoopCreateSelection(bad);});}
 NativeValueMap join{{"id",NativeValue::signedInteger(43463)},{"assets_version",NativeValue::string("actual-version")}};
 require(originalCoopJoinRoom(join,false)=="43463");reject([&]{originalCoopJoinRoom(join,true);});
 join.erase("id");join["room_key"]=NativeValue::string("43463");require(originalCoopJoinRoom(join,true)=="43463");
 join["room_key"]=NativeValue::string("1x345");reject([&]{originalCoopJoinRoom(join,true);});
 CoopControllerSession session;std::string first="11111111-1111-4111-8111-111111111111",second="22222222-2222-4222-8222-222222222222";
 auto one=session.begin("43463",first,true);require(session.matches(one)&&session.pending());
 reject([&]{session.begin("43464",second,false);});require(session.originalRoomEnded("43463",77,1).session.empty());
 require(!session.finish(one+1,true)&&session.finish(one,true)&&!session.pending());require(!session.finish(one,true));
 require(session.originalRoomEnded("43463",77,1).session.empty());
 require(session.observeNativeLobby(one,77,1)&&!session.observeNativeLobby(one,88,2));
 require(session.originalRoomEnded("43464",77,1).session.empty());auto cleanup=session.originalRoomEnded("43463",77,1);
 require(cleanup.room=="43463"&&cleanup.session==first&&cleanup.host&&!session.active());
 auto two=session.begin("43463",second,false);require(two!=one&&!session.matches(one)&&!session.finish(one,false));
 require(cleanup.session==first&&session.pending());require(session.finish(two,true));
 require(session.observeNativeLobby(two,88,2));require(session.originalRoomEnded("43463",77,1).session.empty());
 require(session.originalRoomEnded("43463",88,1).session.empty());require(session.originalRoomEnded("43463",88,2).session==second&&!session.active());
 auto third=session.begin("43463",first,true);
 require(session.originalClientDestroyed(88,2).session.empty());
 require(session.finish(third,true));require(session.originalClientDestroyed(88,3).session.empty());
 require(session.observeNativeLobby(third,88,3));require(session.originalClientDestroyed(88,2).session.empty());
 auto destroyed=session.originalClientDestroyed(88,3);require(destroyed.host&&destroyed.session==first&&!session.active());
 auto fourth=session.begin("43463",second,false);require(session.finish(fourth,true)&&session.observeNativeLobby(fourth,88,4));
 require(session.originalClientDestroyed(88,3).session.empty()&&session.active());
 require(session.originalClientDestroyed(88,4).session==second&&!session.active());
 require(session.originalClientDestroyed(88,4).session.empty());
 reject([&]{session.begin("abcde",first,true);});reject([&]{session.begin("43463","bad",true);});
 printf("PASS: %u original create/join field, difficulty, generation and repeat-room cleanup assertions.\n",checks);
}
