#pragma once
#include <functional>
#include <stdexcept>
namespace saomd {
// Owner-validated refresh of already materialized data. No DTO adoption/free.
class OwnedProfileRefresh final {
 bool used_=false;
public:
 bool used()const{return used_;}
 bool deliver(const std::function<bool()> &current,const std::function<bool()> &validate,
              const std::function<bool()> &activate,const std::function<void()> &notify){
  if(used_||!current||!validate||!activate||!notify||!current()||!validate()||!current())return false;
  if(!activate()||!current())return false;
  used_=true; // An event may reenter or retire its scene; it can never be emitted twice.
  notify();return true;
 }
};
}
