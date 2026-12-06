#import "../backend/SAOStartupFileMap.h"
#include <string>
#include <cstring>
// At entry of original FileUtils::fullPathForFilename (build609 0xa05e24),
// replace only x1 for this invocation. Its original ARM64 absolute-path branch
// copies the string to its x8 result; the replacement is owned through return.
// No search-root, filename cache, save file or global offline flag is changed.
extern "C" void *sao_startup_filename_enter(SAOStartupFileMap *map,void *files,const std::string *name,
    std::uintptr_t image,const std::string **replacement) noexcept {
 if(!map||!files||!name||!image||!replacement||!NSThread.isMainThread)return nullptr;
 *replacement=nullptr;
 try{
  void *singleton=nullptr;std::memcpy(&singleton,reinterpret_cast<void *>(image+0x155ae50),8);
  if(files!=singleton)return nullptr;
  const auto *table=*static_cast<const std::uintptr_t **>(files);
  if(!table||table[7]!=image+0xa05e24)return nullptr;
  if(name->empty()||name->size()>1024||name->find('\0')!=std::string::npos)return nullptr;
  NSString *logical=[[NSString alloc]initWithBytes:name->data() length:name->size() encoding:NSUTF8StringEncoding];
  NSString *path=[map pathForOriginalName:logical];if(!path)return nullptr;
  NSData *bytes=[path dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
  if(!bytes.length||bytes.length>4096)return nullptr;
  auto owned=new std::string(static_cast<const char *>(bytes.bytes),bytes.length);*replacement=owned;return owned;
 }catch(...){return nullptr;}
}
extern "C" void sao_startup_filename_return(void *handle) noexcept {
 if(handle)delete static_cast<std::string *>(handle);
}
