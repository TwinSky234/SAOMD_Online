#include "../native/CoopRoomName.hpp"
#include <cstdio>
#include <cstdlib>
int main(){unsigned checks=0;auto check=[&](bool b){if(!b)std::abort();++checks;};
 for(unsigned bits=0;bits<8;++bits)check(saomd::routeOriginalCoopCreate(bits&1,bits&2,bits&4,3,43463,123456789,123456789,"43463","43463","","")==(bits==7));
 check(saomd::routeOriginalCoopCreate(true,true,true,3,43463,123456789,123456789,"43463","43463","12345","67890"));
 for(unsigned state=0;state<10;++state)check(saomd::routeOriginalCoopCreate(true,true,true,state,43463,123456789,123456789,"43463","43463","","")==(state==3));
 check(!saomd::routeOriginalCoopCreate(true,true,true,3,43464,123456789,123456789,"43463","43463","",""));
 check(!saomd::routeOriginalCoopCreate(true,true,true,3,43463,987654321,123456789,"43463","43463","",""));
 check(!saomd::routeOriginalCoopCreate(true,true,true,3,43463,123456789,123456789,"43464","43463","",""));
 for(auto bad:{"abcd1","1234","123456","named-room"}){check(!saomd::privateRoomNumber(bad));check(!saomd::routeOriginalCoopCreate(true,true,true,3,43463,123456789,123456789,"43463","43463",bad,""));}
 std::printf("PASS: %u original CREATE reservation, owner, native phase and room-name routing assertions.\n",checks);
}
