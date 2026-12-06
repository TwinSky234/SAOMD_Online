#include "../native/PhotonActorIdentity.hpp"
#include <cstdio>
#include <cstdlib>
#include <initializer_list>
using Identity=saomd::PhotonActorIdentity;
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
int main(){
  std::uint64_t result=0;
  require(Identity::translate(1,123456789,123456789,result)==Identity::Decision::Translated&&result==1);
  require(Identity::translate(1,123456789,987654321,result)==Identity::Decision::Unchanged&&result==987654321);
  require(Identity::translate(123456789,123456789,123456789,result)==Identity::Decision::Unchanged&&result==123456789);
  require(Identity::translate(1,INT32_MAX,INT32_MAX,result)==Identity::Decision::Translated&&result==1);
  for(auto value:{std::uint64_t(0),std::uint64_t(1),std::uint64_t(99999999),std::uint64_t(INT32_MAX)+1,UINT64_MAX})
    require(Identity::translate(1,123456789,value,result)==Identity::Decision::Block&&result==value);
  require(Identity::translate(0,123456789,123456789,result)==Identity::Decision::Block);
  require(Identity::translate(UINT64_MAX,123456789,123456789,result)==Identity::Decision::Block);
  require(Identity::translate(987654321,123456789,123456789,result)==Identity::Decision::Block&&result==123456789);
  require(Identity::translate(1,99999999,123456789,result)==Identity::Decision::Block);
  require(Identity::translate(1,std::uint32_t(INT32_MAX)+1,123456789,result)==Identity::Decision::Block);
  printf("PASS: %u scoped Party actor identity, self/peer separation and collision rejection assertions.\n",checks);
}
