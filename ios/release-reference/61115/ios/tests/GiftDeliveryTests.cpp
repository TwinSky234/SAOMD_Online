#include "../native/GiftDelivery.hpp"
#include <functional>
#include <cstdio>
#include <cstdlib>
#include <array>
static unsigned checks;
static void require(bool value) { if (!value) std::abort(); ++checks; }
template<class F> const void *vtable(const F &f) {
  static_assert(sizeof(F)==32);
  void *p=nullptr; std::memcpy(&p,reinterpret_cast<const unsigned char *>(&f)+24,8);
  return *static_cast<void **>(p);
}
using Reply=std::function<void(saomd::GiftVector *,std::int32_t,bool,const std::string &,std::int32_t)>;
int main() {
  static_assert(sizeof(std::string)==24);
  static_assert(sizeof(saomd::GiftVector)==24);
  bool called=false;
  std::unique_ptr<saomd::GiftDelivery> delivery;
  {
    // A heap capture deliberately outlives the original callback container.
    std::array<unsigned char,128> capture{}; capture[127]=42;
    Reply callback=[&,capture](saomd::GiftVector *items,std::int32_t total,bool ok,const std::string &message,std::int32_t response) {
      require(!called && capture[127]==42); called=true;
      require(ok && total==103 && message.empty() && response==200);
      require(items && items->size()==2);
      auto a=(*items)[0]; auto b=(*items)[1];
      require(a->id==41 && a->type==3 && a->reason_id==201 && a->amount==5 && a->expires==-1);
      require(b->id==42 && b->type==4 && b->item_id==1001 && b->level==1 && b->expires==1800000000);
      require(a->description.empty() && b->description.empty());
      // Mirror the ORIGINAL cleanup verified at0x401358, including string
      // ownership, rather than retaining a pointer into bridge stack storage.
      for (auto p:*items) delete p;
    };
    delivery=std::make_unique<saomd::GiftDelivery>(&callback,vtable(callback));
  }
  delivery->deliver({{41,0,201,3,1,5,-1},{42,1001,202,4,1,1,1800000000}},103);
  require(called);
  bool duplicate=false;
  try { delivery->deliver({},0); } catch (const std::runtime_error &) { duplicate=true; }
  require(duplicate); delivery->fail();
  unsigned failures=0;
  Reply callback=[&](saomd::GiftVector *items,std::int32_t total,bool ok,const std::string &message,std::int32_t response) {
    require(!items && !total && !ok && message.empty() && response==-1); ++failures;
  };
  saomd::GiftDelivery invalid(&callback,vtable(callback));
  bool rejected=false;
  try { invalid.deliver({{41,0,201,3,1,5,-1},{41,0,201,3,1,5,-1}},2); }
  catch (const std::invalid_argument &) { rejected=true; }
  require(rejected); invalid.fail(); invalid.fail(); require(failures==1);
  std::printf("PASS: %u Gift layout, asynchronous lifetime, ownership and callback assertions.\n",checks);
}
