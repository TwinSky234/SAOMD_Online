#include "../native/StartupProfileActivation.hpp"
#include <cstdio>
#include <cstdlib>
#include <thread>
using namespace saomd;
static unsigned checks;
static void require(bool ok){if(!ok)std::abort();++checks;}
int main(){
 int api=0,other=0;unsigned installed=0;const std::uintptr_t image=0x100000000;
 auto event=[&](const void *p=nullptr){return StartupProfileActivation::originalProfileEvent(image,p?p:&api,image+0x426544,true);};
 require(!event());
 {
  StartupProfileActivation scope(image,&api,[]{return true;},[&]{++installed;return true;});
  require(!event(&other));require(!StartupProfileActivation::originalProfileEvent(image,&api,image+0x426540,true));
  require(!StartupProfileActivation::originalProfileEvent(image,&api,image+0x426544,false));
  bool foreign=true;std::thread thread([&]{foreign=event();});thread.join();require(!foreign);
  require(event()&&scope.activated()&&installed==1);require(!event()&&installed==1);
 }
 require(!event());
 {
  bool live=true;StartupProfileActivation scope(image,&api,[&]{return live;},[&]{++installed;return true;});
  live=false;require(!event()&&!scope.activated()&&installed==1);live=true;require(!event());
 }
 {
  StartupProfileActivation outer(image,&api,[]{return true;},[&]{++installed;return true;});
  {StartupProfileActivation inner(image,&other,[]{return true;},[]{return false;});
   require(!event());require(!event(&other));require(!inner.activated());}
  require(event()&&outer.activated()&&installed==2);
 }
 {
  StartupProfileActivation scope(image,&api,[]{return true;},[&]()->bool{++installed;require(!event());throw std::runtime_error("Install failed");});
  require(!event()&&!scope.activated()&&installed==3);require(!event());
 }
 try{StartupProfileActivation scope(image,&api,[]{return true;},[]{return true;});throw std::runtime_error("Native scene threw");}catch(...){}
 require(!event());
 std::printf("PASS: %u pre-scene owned activation, generation retirement, nested dispatch, thread isolation and reentrancy assertions.\n",checks);
}
