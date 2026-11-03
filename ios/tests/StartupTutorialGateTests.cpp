#include "../native/StartupTutorialGate.hpp"
#include <cassert>
#include <cstdio>
#include <initializer_list>
int main(){
 unsigned checks=0;
 for(auto caller:{std::uintptr_t(0x4fdaf0),std::uintptr_t(0x721b1c),std::uintptr_t(0x721a28),std::uintptr_t(0x229b64),std::uintptr_t(0)})
  for(unsigned mask=0;mask<32;++mask){
   bool expected=mask==31&&(caller==0x4fdaf0||caller==0x721b1c);
   assert(saomd::startupTutorialPreferenceRoute(caller,mask&1,mask&2,mask&4,mask&8,mask&16)==expected);
   ++checks;
  }
 std::printf("PASS: %u startup tutorial routing guards; no account/save access.\n",checks);
}
