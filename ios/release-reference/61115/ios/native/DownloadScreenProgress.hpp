#pragma once
#include <cstdint>
#include <functional>
#include <limits>
namespace saomd {
// Original DownloadLayer owns its UI. A copied std::function retains only a
// raw layer pointer, so it must NEVER be kept across an asynchronous transfer.
class DownloadScreenProgress final {
public:
  struct Registration {
    void *callable=nullptr,*layer=nullptr,*ui=nullptr;
    bool visible=true;
    bool operator==(const Registration &b)const{return callable==b.callable&&layer==b.layer&&ui==b.ui;}
    explicit operator bool()const{return callable&&layer&&ui;}
  };
  using Read=std::function<Registration()>;
  using Show=std::function<void(void *,bool)>;
  using Update=std::function<void(void *,std::int32_t,std::int32_t,float)>;
private:
  Read read;Show show;Update update;Registration active{};
  std::uint64_t serial=0,files=0,bytes=0,totalFiles=0,totalBytes=0;
  bool initialized=false;
public:
  DownloadScreenProgress(Read r,Show s,Update u):read(std::move(r)),show(std::move(s)),update(std::move(u)){}
  // Called AFTER original onEnter has registered its progress callback.
  std::uint64_t entered(void *layer){
    active={};initialized=false;++serial;if(!serial)++serial;
    if(!layer)return 0;
    auto current=read();if(!current||current.layer!=layer)return 0;
    active=current;return serial;
  }
  // Called BEFORE original onExit/destruction. Reused addresses get new tokens.
  bool leaving(void *layer){if(active.layer!=layer)return false;active={};initialized=false;return true;}
  bool progress(std::uint64_t token,std::uint64_t completed,std::uint64_t count,std::uint64_t received,std::uint64_t size){
    if(!token||token!=serial||!active)return false;
    auto current=read();if(!(current==active))return false;
    if(!count||count>std::uint64_t(std::numeric_limits<std::int32_t>::max())||completed>count||!size||received>size)return false;
    if((completed==count)!=(received==size))return false;
    if(initialized&&(count!=totalFiles||size!=totalBytes||completed<files||received<bytes))return false;
    files=completed;bytes=received;totalFiles=count;totalBytes=size;initialized=true;
    // This is the same original UI pair called by DownloadLayer::progress
    // (0x86538), without inventing an EventAssetsManagerEx object or event code.
    show(active.ui,current.visible);
    update(active.ui,static_cast<std::int32_t>(completed),static_cast<std::int32_t>(count),
      static_cast<float>(100.0*static_cast<double>(received)/static_cast<double>(size)));
    return current.visible;
  }
};
}
