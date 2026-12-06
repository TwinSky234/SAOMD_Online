#include "../native/NativeTutorialProgress.hpp"
#include <cstdio>
#include <cstdlib>
#include <functional>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t n,T value){std::memcpy(static_cast<unsigned char *>(p)+n,&value,sizeof(value));}
static void reject(const std::function<void()> &call){bool rejected=false;try{call();}catch(const std::exception&){rejected=true;}require(rejected);}
int main(){
 alignas(8) unsigned char manager[72]{},left[48]{},right[48]{},a[16]{},b[16]{};
 auto addr=[](void *p){return reinterpret_cast<std::uintptr_t>(p);};auto sentinel=addr(manager)+0x30;
 put(manager,0x28,sentinel);require(saomd::readNativeTutorialProgress(manager).empty());reject([&]{saomd::readNativeTutorialProgress(nullptr);});
 put(manager,0x28,addr(left));put(manager,0x30,addr(left));put(manager,0x38,std::uint64_t(2));
 put(left,8,addr(right));put(left,0x10,sentinel);put(left,0x20,std::uint32_t(3));put(left,0x28,addr(a));
 put(right,0x10,addr(left));put(right,0x20,std::uint32_t(7));put(right,0x28,addr(b));
 put(a,0,std::uint32_t(3));put(a,4,std::uint32_t(1));put(a,8,std::uint32_t(4));put(a,12,std::uint8_t(1));
 put(b,0,std::uint32_t(7));put(b,4,std::uint32_t(2));put(b,8,std::uint32_t(8));
 auto before=std::vector<unsigned char>(manager,manager+72),beforeA=std::vector<unsigned char>(a,a+16);
 auto read=[&]{return saomd::readNativeTutorialProgress(manager);};auto rows=read();
 require(rows.size()==2&&rows[0].type==3&&rows[0].version==1&&rows[0].step==4&&rows[0].cleared);
 require(rows[1].type==7&&rows[1].version==2&&rows[1].step==8&&!rows[1].cleared);
 require(before==std::vector<unsigned char>(manager,manager+72)&&beforeA==std::vector<unsigned char>(a,a+16));
 put(b,12,std::uint8_t(2));reject([&]{read();});put(b,12,std::uint8_t(0));
 put(b,0,std::uint32_t(8));reject([&]{read();});put(b,0,std::uint32_t(7));
 put(right,0x10,sentinel);reject([&]{read();});put(right,0x10,addr(left));
 put(right,8,addr(left));reject([&]{read();});put(right,8,std::uintptr_t(0));
 put(manager,0x38,std::uint64_t(1));reject([&]{read();});put(manager,0x38,std::uint64_t(2));
 put(manager,0x28,addr(right));reject([&]{read();});put(manager,0x28,addr(left));
 put(right,0x28,addr(a));reject([&]{read();});put(right,0x28,addr(b));
 put(right,0x20,std::uint32_t(3));reject([&]{read();});put(right,0x20,std::uint32_t(7));
 put(right,0x20,UINT32_MAX);put(b,0,UINT32_MAX);put(b,4,UINT32_MAX);put(b,8,UINT32_MAX);
 rows=read();require(rows[1].type==UINT32_MAX&&rows[1].version==UINT32_MAX&&rows[1].step==UINT32_MAX);
 require(before==std::vector<unsigned char>(manager,manager+72));
 printf("PASS: %u native tutorial cache, incomplete steps, tree rejection and read-only preservation assertions.\n",checks);
}
