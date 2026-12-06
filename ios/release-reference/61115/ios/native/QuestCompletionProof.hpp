#pragma once
#include <cmath>
#include <cstdint>
#include "StoryQuestCatalog.hpp"
namespace saomd {
// One native save/result sequence, independent of HTTP and UI rendering. The
// ordinary DummyDriver's bonus/reward placeholders are never completion proof.
struct QuestCompletionProof {
 std::uint64_t generation=0,owner=0;std::uintptr_t api=0;
 std::uint32_t quest=0,serializedStage=0;unsigned difficulty=0;
 double elapsed=0,observedAt=0;int deaths=0;
 bool saved=false,matched=false,submitted=false,allEnemiesDefeated=false;
 bool observe(std::uintptr_t a,std::uint64_t u,std::uint32_t stage,bool clear,double seconds,int dead,double now){
  ++generation;owner=u;api=a;quest=stage/100;serializedStage=stage;difficulty=0;elapsed=seconds;deaths=dead;observedAt=now;saved=matched=submitted=false;
  allEnemiesDefeated=false;
  auto master=storyQuestMaster(quest);
  bool ok=a&&u&&clear&&master&&!master->story&&stage%100>0&&std::isfinite(seconds)&&seconds>0&&seconds<=86400&&dead>=0&&dead<=1000&&std::isfinite(now)&&now>0;
  if(!ok){quest=0;return false;}return true;
 }
 bool current(std::uintptr_t a,std::uint64_t u,double now)const{return quest&&a==api&&u==owner&&std::isfinite(now)&&now>=observedAt&&now-observedAt<=120;}
 bool acknowledge(std::uintptr_t a,std::uint64_t u,bool success,double now){
  if(!current(a,u,now))return false;if(!success){quest=0;return false;}saved=true;return true;
 }
 bool match(std::uintptr_t a,std::uint64_t u,std::uint32_t q,unsigned level,double seconds,unsigned rank,bool success,double now){
  if(!current(a,u,now)||!success||q!=quest||level<1||level>2||rank<1||rank>4||!std::isfinite(seconds)||seconds<=0||seconds>86400||std::fabs(seconds-elapsed)>0.1)return false;
  difficulty=level;matched=true;return true;
 }
 bool ready(std::uintptr_t a,std::uint64_t u,double now)const{return !submitted&&saved&&matched&&difficulty&&current(a,u,now);}
 std::uint32_t canonicalStage()const{return quest*100+difficulty;}
};
}
