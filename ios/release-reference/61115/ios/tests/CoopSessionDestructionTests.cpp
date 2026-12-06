#include "../native/CoopControllerSession.hpp"
#include <cstdio>
#include <cstdlib>
using namespace saomd;
static unsigned checks;static void require(bool ok){if(!ok)std::abort();++checks;}
int main(){
 CoopControllerSession session;const std::string first="11111111-1111-4111-8111-111111111111",second="22222222-2222-4222-8222-222222222222";
 auto one=session.begin("43463",first,true);
 require(session.observeNativeAttempt(one,77,1)&&!session.nativeLobbyBound());
 require(!session.observeNativeAttempt(one,88,2)&&!session.observeNativeLobby(one,77,1));
 require(session.originalRoomEnded("43463",77,1).session.empty());
 require(session.originalClientDestroyed(88,2).session.empty()&&session.active());
 require(session.originalClientDestroyed(77,1).session.empty()&&session.pending());
 require(session.takeDestroyedClient().session.empty());
 require(!session.observeNativeAttempt(one,77,1));
 require(session.finish(one,true));auto cleanup=session.takeDestroyedClient();
 require(cleanup.host&&cleanup.session==first&&!session.active());
 require(session.takeDestroyedClient().session.empty());
 auto two=session.begin("43463",second,false);
 require(!session.finish(one,true));require(session.observeNativeAttempt(two,77,2));
 require(session.originalClientDestroyed(77,1).session.empty()&&session.pending());
 require(session.finish(two,true)&&!session.nativeLobbyBound());
 require(session.originalRoomEnded("43463",77,2).session.empty());
 auto failed=session.originalClientDestroyed(77,2);require(failed.session==second&&!failed.host&&!session.active());
 auto three=session.begin("43463",first,true);
 require(session.observeNativeAttempt(three,77,3)&&session.finish(three,true));
 require(session.observeNativeLobby(three,77,3)&&session.nativeLobbyBound());
 auto joined=session.originalClientDestroyed(77,3);require(joined.session==first&&!session.active());
 auto four=session.begin("43463",second,false);
 require(session.observeNativeAttempt(four,77,4));require(session.originalClientDestroyed(77,4).session.empty());
 require(session.finish(four,false)&&!session.active());require(session.takeDestroyedClient().session.empty());
 std::printf("PASS: %u connect-attempt versus admission, early destructor, delayed reply and SDK-address reuse assertions.\n",checks);
}
