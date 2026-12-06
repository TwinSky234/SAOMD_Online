#include "../native/WalletRefreshEpoch.hpp"
#include <cassert>
#include <cstdio>
int main(){
 saomd::WalletRefreshEpoch epoch{100};int native=100;
 // A draw finishes after the first server read starts. Its newer balance
 // must survive the stale reply. A second read can then refresh normally.
 native=75;assert(!epoch.unchanged(native));assert(native==75);
 assert(epoch.unchanged(native));native=80;assert(epoch.confirm(native,80));
 // Each later order uses the updated expected balance, not the Shop's initial
 // balance or a cached order receipt. Duplicate refreshes do not add a pack.
 assert(epoch.unchanged(native));native=85;assert(epoch.confirm(native,85));
 assert(epoch.unchanged(native));assert(epoch.confirm(native,85));assert(native==85);
 // An unrelated claim during the next request requires another fresh read.
 native=91;assert(!epoch.unchanged(native));assert(native==91);
 native=92;assert(!epoch.unchanged(native));assert(epoch.unchanged(native));
 assert(!epoch.confirm(native,93));assert(!epoch.unchanged(-1));
 std::puts("PASS: native wallet interleaving, stale-reply rejection, repeated order and readback checks; no native saves.");
}
