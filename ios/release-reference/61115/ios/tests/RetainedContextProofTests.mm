#include "../native/RetainedContextProof.hpp"
#include "../native/ProfileNetworkActivation.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
static unsigned checks;
static void require(bool ok){++checks;if(!ok)abort();}
struct Runtime {unsigned magic=0x53414f;bool active=true;unsigned calls=0;};
static bool current(Runtime *r){require(r&&r->magic==0x53414f);++r->calls;return r->active;}
using Proof=BOOL(^)(void);
// Exactly the installer shape: copy a block from a temporary C++ installation
// closure, then use it after both closure and setup stack have disappeared.
__attribute__((noinline)) static Proof install(Runtime *r){
 Proof retained=nil;auto proof=SAORetainedContextProof(r,current);
 saomd::ProfileNetworkActivation activation;
 require(activation.attempt([proof]{return proof()!=NO;},[r,proof,&retained]{
  require(r->active);retained=[proof copy];return retained()!=NO;
 }));
 return retained;
}
__attribute__((noinline)) static unsigned churn(unsigned seed){volatile unsigned stack[4096];for(unsigned i=0;i<4096;++i)stack[i]=seed+i;return stack[4095];}
int main(){@autoreleasepool{
 auto runtime=std::make_unique<Runtime>();Proof proof=install(runtime.get());
 require(proof!=nil);for(unsigned i=0;i<32;++i){require(churn(i)>0);require(proof());}
 runtime->active=false;require(!proof());runtime->active=true;require(proof());
 require(runtime->calls>=36);
 Proof copy=[proof copy];proof=nil;require(copy());runtime->active=false;require(!copy());
 require(SAORetainedContextProof(static_cast<Runtime *>(nullptr),current)==nil);
 require(SAORetainedContextProof(runtime.get(),static_cast<bool(*)(Runtime *)>(nullptr))==nil);
 printf("PASS: %u retained native owner-proof, escaped installer, stack reuse, copy and retirement assertions.\n",checks);
}return 0;}
