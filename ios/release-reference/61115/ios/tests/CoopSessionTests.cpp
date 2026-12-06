#include "../native/CoopSession.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
int main(){using S=saomd::CoopSession;S state;
  auto first=state.begin("67872","11111111-1111-4111-8111-111111111111");
  require(state.directoryObserved(first,"67872"));require(state.phase()==S::Phase::AwaitNativeRoom);
  require(!state.nativeRoomJoined(first,"99999"));require(state.nativeRoomJoined(first,"67872"));
  require(!state.nativeRoster(first,{100000001,100000001}));require(state.nativeRoster(first,{100000001,100000002}));
  require(state.nativeLoading(first));require(!state.nativeReadyObserved(first,0));require(!state.nativeReadyObserved(first,100000003));
  require(state.nativeReadyObserved(first,100000001));require(state.nativeReadyObserved(first,100000002));require(state.readyCount()==2);
  require(state.nativeQuestStarted(first));require(state.nativeQuestEnded(first));require(state.readyCount()==0);
  require(state.nativeRoomLeft(first));require(state.phase()==S::Phase::Idle&&state.rosterCount()==0);
  auto second=state.begin("43463","22222222-2222-4222-8222-222222222222");require(second!=first);
  require(!state.directoryObserved(first,"67872"));require(!state.nativeRoomLeft(first));require(!state.nativeQuestEnded(first));
  require(state.nativeRoomJoined(second,"43463"));require(state.nativeRoster(second,{100000002}));require(state.nativeLoading(second));
  require(state.nativeQuestEnded(second));require(state.returnTimedOut(second));require(state.phase()==S::Phase::NeedsReconnect);
  bool blocked=false;try{state.begin("12345","33333333-3333-4333-8333-333333333333");}catch(const std::invalid_argument&){blocked=true;}require(blocked);
  require(state.nativePeerReset(second));require(state.phase()==S::Phase::Idle&&state.readyCount()==0&&state.rosterCount()==0);
  std::printf("PASS: %u co-op generation, native-authority and repeat-quest cleanup assertions.\n",checks);
}
