#include "../native/OwnedProfileRefresh.hpp"
#include <cassert>
#include <cstdio>
int main(){
 unsigned checks=0,events=0,activations=0;bool current=true,valid=true;
 auto live=[&]{return current;};auto proof=[&]{return valid;};auto activate=[&]{activations++;return true;};
 saomd::OwnedProfileRefresh ok;
 assert(ok.deliver(live,proof,activate,[&]{events++;current=false;}));checks++;
 assert(events==1&&activations==1&&ok.used());checks++;
 assert(!ok.deliver(live,proof,activate,[&]{events++;}));checks++;
 for(int failure=0;failure<3;failure++){
  saomd::OwnedProfileRefresh no;current=failure!=0;valid=failure!=1;
  assert(!no.deliver(live,proof,[&]{return failure!=2;},[&]{events++;}));checks++;
  assert(!no.used()&&events==1);checks++;
 }
 current=valid=true;saomd::OwnedProfileRefresh reentrant;
 assert(reentrant.deliver(live,proof,activate,[&]{events++;assert(!reentrant.deliver(live,proof,activate,[&]{events++;}));checks++;}));checks++;
 assert(events==2);checks++;
 saomd::OwnedProfileRefresh retired;current=true;
 assert(!retired.deliver(live,proof,[&]{current=false;return true;},[&]{events++;}));checks++;
 current=true;saomd::OwnedProfileRefresh throwing;
 try{throwing.deliver(live,proof,activate,[]{throw 1;});assert(false);}catch(int){checks++;}
 assert(throwing.used()&&!throwing.deliver(live,proof,activate,[&]{events++;}));checks++;
 printf("PASS: %u retained owned-profile validation, retirement, reentry and exactly-once event assertions.\n",checks);
}
