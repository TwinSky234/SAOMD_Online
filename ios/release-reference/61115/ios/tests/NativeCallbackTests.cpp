#include "../native/NativeCallback.hpp"
#include "../native/StartupDelivery.hpp"
#include <array>
#include <functional>
#include <memory>
#include <string>
#include <vector>
#include <cstdio>
#include <cstdlib>

static unsigned assertions;
static void require(bool value) { if (!value) std::abort(); ++assertions; }
template<class F> const void *vtable(const F &f) {
  static_assert(sizeof(F) == 32);
  void *callable;
  std::memcpy(&callable, reinterpret_cast<const unsigned char *>(&f) + 24, 8);
  require(callable != nullptr);
  return *static_cast<void **>(callable);
}
int main() {
  // Preserve a small inline lambda after its original std::function is gone.
  int output = 0;
  std::unique_ptr<saomd::NativeCallback> small;
  {
    std::function<void(int)> original = [&output](int n) { output = n; };
    small = std::make_unique<saomd::NativeCallback>(&original, vtable(original));
  }
  small->invoke<int>(7);
  require(output == 7);
  small.reset();

  // Deep copy a heap capture including vector/string ownership across delay.
  std::weak_ptr<int> weak;
  std::unique_ptr<saomd::NativeCallback> heap;
  {
    auto lifetime = std::make_shared<int>(19); weak = lifetime;
    std::array<int, 32> capture{}; capture[31] = 4;
    std::vector<std::string> words{"saved", "receipt"};
    std::function<void(const std::vector<void *> &, bool)> original =
      [lifetime, capture, words, &output](const std::vector<void *> &rows, bool ok) {
        output = *lifetime + capture[31] + static_cast<int>(rows.size()) + (ok ? static_cast<int>(words.size()) : 0);
      };
    heap = std::make_unique<saomd::NativeCallback>(&original, vtable(original));
    require(!weak.expired());
  }
  require(!weak.expired());
  std::vector<void *> rows{nullptr, nullptr, nullptr};
  heap->invoke<const std::vector<void *> &, bool>(rows, true);
  require(output == 28);
  auto moved = std::make_unique<saomd::NativeCallback>(std::move(*heap));
  heap.reset();
  moved->invoke<const std::vector<void *> &, bool>(rows, false);
  require(output == 26);
  moved.reset();
  require(weak.expired());

  // A fingerprint mismatch must never invoke or destroy an unrelated callable.
  std::function<void()> original = [&output] { ++output; };
  bool rejected = false;
  try { saomd::NativeCallback bad(&original, reinterpret_cast<void *>(1)); }
  catch (const std::invalid_argument &) { rejected = true; }
  require(rejected && output == 26);
  std::function<void()> empty;
  rejected = false;
  try { saomd::NativeCallback bad(&empty, reinterpret_cast<void *>(1)); }
  catch (const std::invalid_argument &) { rejected = true; }
  require(rejected);
  std::unique_ptr<saomd::RegistrationDelivery> registration;unsigned registered=0;
  {
    std::function<void(bool,std::string,int)> callback=[&](bool ok,std::string message,int code){require(ok&&message.empty()&&code==200);++registered;};
    registration=std::make_unique<saomd::RegistrationDelivery>(&callback,vtable(callback));
  }
  registration->complete(true);require(registered==1);rejected=false;
  try{registration->complete(true);}catch(const std::runtime_error&){rejected=true;}require(rejected&&registered==1);
  unsigned failures=0;
  std::function<void(bool,std::string,int)> failed=[&](bool ok,std::string message,int code){require(!ok&&message.empty()&&code==-1);++failures;};
  saomd::RegistrationDelivery failure(&failed,vtable(failed));
  require(failure.settle(false,true)&&failures==1);
  require(!failure.settle(false,true)&&!failure.settle(true,true)&&failures==1);
  saomd::RegistrationDelivery stale(&failed,vtable(failed));
  require(!stale.settle(false,false)&&failures==1);
  require(!stale.settle(false,true)&&failures==1); // A new scene cannot revive it.
  std::unique_ptr<saomd::RegistrationDelivery> reentrantRegistration;
  std::function<void(bool,std::string,int)> reentrantCallback=[&](bool ok,std::string message,int code){
    require(ok&&message.empty()&&code==200);++registered;
    require(!reentrantRegistration->settle(false,true));
    throw std::runtime_error("Synthetic original callback failure");
  };
  reentrantRegistration=std::make_unique<saomd::RegistrationDelivery>(&reentrantCallback,vtable(reentrantCallback));
  rejected=false;
  try{reentrantRegistration->settle(true,true);}catch(const std::runtime_error&){rejected=true;}
  require(rejected&&registered==2&&!reentrantRegistration->settle(false,true));
  // The ability callback passes its eighth value parameter on the ARM64 stack.
  unsigned abilities=0;std::unique_ptr<saomd::NativeCallback> ability;
  {
    std::function<void(int,const std::vector<int> &,const std::string &,const std::vector<int> &,const std::vector<int> &,int,bool,int)> callback=
      [&](int node,const std::vector<int> &items,const std::string &stats,const std::vector<int> &active,const std::vector<int> &passive,int diamonds,bool ok,int status){require(node==149&&items.size()==2&&stats=="attributes"&&active[0]==2&&passive[0]==0&&diamonds==12&&ok&&status==200);++abilities;};
    ability=std::make_unique<saomd::NativeCallback>(&callback,vtable(callback));
  }
  std::vector<int> materials{1,2},active{2,2,2},passive{0,0,0};std::string attributes="attributes";
  ability->invoke<int,const std::vector<int> &,const std::string &,const std::vector<int> &,const std::vector<int> &,int,bool,int>(149,materials,attributes,active,passive,12,true,200);require(abilities==1);
  std::printf("PASS: %u native callback lifetime/ABI assertions.\n", assertions);
}
