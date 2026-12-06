#include "../native/PhotonMessageScopes.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks,frees;static void require(bool n){if(!n)std::abort();++checks;}
int main(){
  saomd::PhotonMessageScopes scopes([](void *p){require(p!=nullptr);delete static_cast<int *>(p);++frees;});
  int viewA,viewB,packetA,packetB;auto a=scopes.begin(&viewA,new int(1),&packetA,0);auto b=scopes.begin(&viewB,new int(2),&packetB,99);
  require(a.generation&&b.generation&&a.generation!=b.generation&&!scopes.empty());
  int rejected;require(!scopes.begin(&viewA,&rejected,&packetA,0).generation&&frees==0);
  require(!scopes.constructed(a,&packetB,0,false));require(!scopes.constructed(a,&packetA,1,false));require(!scopes.constructed(a,&packetA,0,true));
  require(scopes.constructed(a,&packetA,0,false));require(!scopes.constructed(a,&packetA,0,false));
  require(!scopes.destructorReturned(a)&&frees==0); // Constructor return must not release a borrowed payload.
  require(scopes.constructed(b,&packetB,99,false));auto retiringB=scopes.destructorEntered(&viewB);
  require(retiringB.generation==b.generation&&!scopes.destructorEntered(&viewB).generation&&frees==0);
  require(scopes.destructorReturned(retiringB)&&frees==1);require(!scopes.destructorReturned(retiringB));
  auto retiringA=scopes.destructorEntered(&viewA);require(frees==1&&scopes.destructorReturned(retiringA)&&frees==2&&scopes.empty());
  auto next=scopes.begin(&viewA,new int(3),&packetB,9);require(next.generation!=a.generation);
  require(!scopes.constructed(a,&packetA,0,false)&&!scopes.destructorReturned(a)&&frees==2);
  require(scopes.constructed(next,&packetB,9,false));require(scopes.destructorEntered(&viewA).generation==next.generation);
  require(scopes.destructorReturned(next)&&frees==3&&scopes.empty());
  printf("PASS: %u incoming message nested lifetime, original destructor and address-reuse assertions.\n",checks);
}
