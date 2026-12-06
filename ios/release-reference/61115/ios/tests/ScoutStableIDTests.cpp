#include "../native/ScoutStableIDs.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool b){if(!b)std::abort();++checks;}
template<class F>static void rejects(F f){bool stopped=false;try{f();}catch(const std::invalid_argument&){stopped=true;}require(stopped);}
int main(){using namespace saomd;
  std::vector<ScoutNativeID> old={{1001,700,41},{2001,800,1}};
  std::vector<ScoutOwnedID> after={{35001,900},{2001,800},{1001,700},{36001,901}};
  auto a=scoutStableIDs(old,after);
  require(a.size()==4);require(a[0].master==1001&&a[0].native==41&&a[0].backend==700);
  require(a[1].master==2001&&a[1].native==1);require(a[2].native==2&&a[3].native==3);
  std::reverse(after.begin(),after.end());auto b=scoutStableIDs(old,after);
  for(unsigned i=0;i<a.size();++i)require(a[i].master==b[i].master&&a[i].backend==b[i].backend&&a[i].native==b[i].native);
  auto again=scoutStableIDs(a,after);for(unsigned i=0;i<a.size();++i)require(a[i].native==again[i].native);
  require(old[0].native==41&&old[1].native==1);
  rejects([&]{scoutStableIDs(old,{});});
  rejects([&]{scoutStableIDs(old,{{1001,700}});});
  rejects([&]{scoutStableIDs(old,{{1001,701},{2001,800}});});
  rejects([&]{scoutStableIDs(old,{{1001,700},{2001,700}});});
  rejects([&]{scoutStableIDs(old,{{1001,700},{1001,800}});});
  for(auto n:{0u,0x80000000u,0xffffffffu}){
    rejects([&]{scoutStableIDs({},{{n,1}});});rejects([&]{scoutStableIDs({},{{1,n}});});
    rejects([&]{scoutStableIDs({{1,1,n}},{{1,1}});});
  }
  rejects([&]{scoutStableIDs({{1,1,1},{2,2,1}},{{1,1},{2,2}});});
  rejects([&]{scoutStableIDs({{1,1,1},{2,1,2}},{{1,1},{2,2}});});
  rejects([&]{scoutStableIDs({{1,1,1},{1,2,2}},{{1,1}});});
  rejects([&]{scoutStableIDs({},std::vector<ScoutOwnedID>(10001));});
  auto first=scoutStableIDs({},{{2,3},{1,2}});require(first[0].master==1&&first[0].native==1&&first[1].native==2);
  std::printf("PASS: %u Scout stable-ID and recovery-order assertions.\n",checks);
}
