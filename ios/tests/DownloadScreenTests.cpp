#include "../native/DownloadScreenProgress.hpp"
#include <cstdio>
#include <cstdlib>
#include <cmath>
static unsigned checks;static void require(bool v){if(!v)std::abort();++checks;}
int main(){
  using Screen=saomd::DownloadScreenProgress;
  int layer,ui,callable,other;Screen::Registration current{&callable,&layer,&ui};
  unsigned shows=0,updates=0;float percent=-1;bool shown=false;std::int32_t done=-1,total=-1;
  Screen screen([&]{return current;},[&](void *p,bool visible){require(p==&ui);shown=visible;++shows;},
    [&](void *p,std::int32_t d,std::int32_t t,float pc){require(p==&ui);done=d;total=t;percent=pc;++updates;});
  require(screen.entered(nullptr)==0);require(screen.entered(&other)==0);
  auto token=screen.entered(&layer);require(token!=0);
  require(!screen.progress(token,0,0,0,0)); // bundle/cache hit: no fabricated 100% event
  require(!screen.progress(token,4,3,0,100));require(!screen.progress(token,0,3,101,100));
  require(!screen.progress(token,3,3,99,100));require(!screen.progress(token,2,3,100,100));
  require(!screen.progress(token,0,2147483648ULL,0,100));require(updates==0);
  require(screen.progress(token,0,3,0,100));require(percent==0&&done==0&&total==3);
  require(screen.progress(token,1,3,25,100));require(std::fabs(percent-25)<0.01f&&done==1);
  current.visible=false;require(!screen.progress(token,1,3,25,100));require(!shown);current.visible=true;
  require(!screen.progress(token,0,3,25,100));require(!screen.progress(token,1,3,24,100));
  require(!screen.progress(token,1,4,25,100));require(!screen.progress(token,1,3,25,101));
  current.callable=&other;require(!screen.progress(token,2,3,75,100));current.callable=&callable;
  require(!screen.leaving(&other));require(screen.leaving(&layer));
  require(!screen.progress(token,2,3,75,100));
  auto next=screen.entered(&layer);require(next!=token&&next); // same addresses, new scene generation
  require(!screen.progress(token,2,3,75,100));require(screen.progress(next,3,3,100,100));
  require(percent==100&&done==3&&total==3&&shows==updates&&updates==4&&shown);
  current={};require(!screen.progress(next,3,3,100,100));
  current={&callable,&layer,&ui};require(screen.entered(nullptr)==0);
  require(!screen.progress(next,3,3,100,100));
  // A transfer may start before the original layer enters. Bind only after
  // its callback exists; closing rejects an already-queued completion update.
  require(!screen.progress(0,0,2,0,100));
  auto late=screen.entered(&layer);require(late!=next&&late);
  require(screen.progress(late,1,2,40,100));
  require(screen.leaving(&layer));require(!screen.progress(late,2,2,100,100));
  auto again=screen.entered(&layer);require(again!=late);
  require(!screen.progress(late,2,2,100,100));require(screen.progress(again,0,2,0,100));
  auto nextPhase=screen.entered(&layer);
  require(nextPhase!=again&&screen.progress(nextPhase,0,5,0,200));
  require(!screen.progress(again,2,2,100,100));
  std::printf("Original Download screen progress/lifetime checks: %u passed (synthetic, no native scene/network)\n",checks);
}
