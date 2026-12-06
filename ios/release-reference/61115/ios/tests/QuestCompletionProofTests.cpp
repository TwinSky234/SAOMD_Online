#include "../native/QuestCompletionProof.hpp"
#include <cassert>
#include <cstdio>
int main(){
 using saomd::QuestCompletionProof;
 for(bool resultFirst:{false,true}){
  QuestCompletionProof p;assert(p.observe(0x1000,55,100200103,true,12.5,0,10));assert(!p.ready(0x1000,55,11));
  if(resultFirst){assert(p.match(0x1000,55,1002001,1,12.5,1,true,11));assert(!p.ready(0x1000,55,11));assert(p.acknowledge(0x1000,55,true,12));}
  else{assert(p.acknowledge(0x1000,55,true,11));assert(!p.ready(0x1000,55,11));assert(p.match(0x1000,55,1002001,1,12.5,1,true,12));}
  assert(p.ready(0x1000,55,13)&&p.canonicalStage()==100200101);p.submitted=true;assert(!p.ready(0x1000,55,13));
 }
 for(int failure=0;failure<8;++failure){
  QuestCompletionProof p;assert(p.observe(0x1000,55,100100101,true,12,0,10));
  assert(p.acknowledge(0x1000,55,true,11));
  assert(!p.match(failure==0?0x2000:0x1000,failure==1?56:55,failure==2?1002001:1001001,failure==3?3:1,failure==4?14:12,failure==5?0:1,failure!=6,failure==7?131:12));
  assert(!p.ready(0x1000,55,12));
 }
 QuestCompletionProof p;assert(!p.observe(1,1,100100101,false,10,0,1)); // Give Up
 assert(!p.observe(1,1,100200201,true,10,0,1)); // Story is not a battle
 assert(!p.observe(1,1,100100101,true,NAN,0,1));
 assert(p.observe(1,1,100100101,true,10,0,1));assert(!p.acknowledge(1,1,false,2));assert(!p.match(1,1,1001001,1,10,1,true,3));
 p.allEnemiesDefeated=true;assert(p.observe(1,1,100100101,true,10,0,4));assert(!p.allEnemiesDefeated); // prior run cannot supply this run's enemy witness
 std::puts("PASS: genuine quest clear save/result ordering, replay, stage identity, failure and Give Up checks; no native writes.");
}
