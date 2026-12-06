#include "../native/ProfileNetworkActivation.hpp"
#include "../native/NativeRegistrationMarker.hpp"
#include <cassert>
#include <cstdio>
int main(){unsigned checks=0,network=0;bool verified=true;
 auto proof=[&]{return verified;};saomd::ProfileNetworkActivation state;
 assert(saomd::acceptOwnedProfile(proof,[&]{assert(!state.attempt(proof,[&]{++network;return false;}));}));++checks;
 assert(!state.ready()&&state.attempts()==1&&network==1);++checks;
 assert(state.attempt(proof,[&]{++network;return true;}));++checks;
 assert(state.ready()&&state.attempts()==2);++checks;
 assert(state.attempt(proof,[&]{++network;return false;})&&network==2);++checks;
 verified=false;assert(!state.attempt(proof,[&]{++network;return true;}));++checks;
 assert(!saomd::acceptOwnedProfile(proof,[&]{++network;}));++checks;
 verified=true;state.refreshRequired();assert(!state.ready()&&state.attempts()==0);++checks;
 saomd::ProfileNetworkActivation failed;
 for(unsigned i=0;i<5;++i)assert(!failed.attempt(proof,[&]{++network;throw 1;return false;}));
 assert(failed.attempts()==3);++checks;
 assert(saomd::acceptOwnedProfile(proof,[]{throw 1;}));++checks;
 saomd::ProfileNetworkActivation nested;
 assert(nested.attempt(proof,[&]{assert(!nested.attempt(proof,[]{return true;}));++checks;return true;}));++checks;
 saomd::ProfileNetworkActivation retired;
 assert(!retired.attempt(proof,[&]{verified=false;return true;}));++checks;
 assert(!retired.ready()&&retired.attempts()==1);++checks;
 assert(!saomd::canCaptureOwnedProfile(false,100000396,100000396));++checks;
 assert(!saomd::canCaptureOwnedProfile(true,100000397,100000396));++checks;
 assert(!saomd::canCaptureOwnedProfile(true,1,1));++checks;
 assert(saomd::canCaptureOwnedProfile(true,100000396,100000396));++checks;
 using P=saomd::RegistrationMarkerPlan;
 for(auto n:{0LL,100000396LL}){assert(saomd::registrationMarkerPlan(n,100000396)==P::WriteRegistered);++checks;}
 assert(saomd::registrationMarkerPlan(1,100000396)==P::KeepRegistered);++checks;
 for(auto n:{-1LL,2LL,100000397LL,2147483648LL}){assert(saomd::registrationMarkerPlan(n,100000396)==P::Reject);++checks;}
 for(auto n:{0ULL,1ULL,2147483648ULL}){assert(saomd::registrationMarkerPlan(1,n)==P::Reject);++checks;}
 printf("PASS: %u independent profile acceptance, bounded network retry, reentry, retirement and original registration-marker assertions.\n",checks);
}
