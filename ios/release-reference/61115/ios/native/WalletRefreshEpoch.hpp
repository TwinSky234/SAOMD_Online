#pragma once
#include <cstdint>
namespace saomd {
// A full-screen Shop prevents new draw actions, but an earlier draw/claim may
// finish while its /me request is in flight. Require a fresh server read after
// any such native wallet change instead of replacing a newer native balance.
struct WalletRefreshEpoch {
 std::int32_t expected;
 bool unchanged(std::int32_t observed){
  if(observed<0)return false;
  if(observed!=expected){expected=observed;return false;}
  return true;
 }
 bool confirm(std::int32_t observed,std::int32_t desired){expected=observed;return desired>=0&&observed==desired;}
};
}
