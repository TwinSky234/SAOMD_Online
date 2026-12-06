#pragma once
#include <mach-o/loader.h>
#include <mach/machine.h>
#include <cstdint>
#include <cstddef>
#include <cstring>
namespace saomd {
struct PrivateImageWord {std::uint32_t offset,value;};
inline constexpr PrivateImageWord privateImageWords[]={
 {0x3fbe0c,0xa9bd57f6},{0x2ad7c,0xd10183ff},{0x5a5d14,0xd105c3ff},
 {0x426350,0xd10183ff},{0x66409c,0xa9be4ff4},{0x554c8,0xd100c3ff}};
// Packaging separately SHA-checks the complete original image. These untouched
// entry fingerprints and loaded segment bounds reject accidental wrong-image
// activation after re-signing has changed the on-disk signature bytes.
inline bool privateOnlineImageMatches(std::uintptr_t base){
 if(!base)return false;auto header=reinterpret_cast<const mach_header_64 *>(base);
 if(header->magic!=MH_MAGIC_64||header->cputype!=CPU_TYPE_ARM64||header->filetype!=MH_EXECUTE||
  !header->ncmds||header->ncmds>256||header->sizeofcmds>1048576)return false;
 auto cursor=reinterpret_cast<const unsigned char *>(header+1),end=cursor+header->sizeofcmds;
 const segment_command_64 *text=nullptr;
 for(unsigned i=0;i<header->ncmds;++i){
  if(std::size_t(end-cursor)<sizeof(load_command))return false;
  auto command=reinterpret_cast<const load_command *>(cursor);
  if(command->cmdsize<sizeof(load_command)||command->cmdsize>std::size_t(end-cursor))return false;
  if(command->cmd==LC_SEGMENT_64){
   if(command->cmdsize<sizeof(segment_command_64))return false;
   auto segment=reinterpret_cast<const segment_command_64 *>(command);
   if(std::strncmp(segment->segname,"__TEXT",16)==0){if(text)return false;text=segment;}
  }
  cursor+=command->cmdsize;
 }
 if(!text||text->vmaddr!=0x100000000ull||text->fileoff!=0||text->filesize>text->vmsize)return false;
 for(auto word:privateImageWords){
  if(text->filesize<4||word.offset>text->filesize-4)return false;
  std::uint32_t actual;std::memcpy(&actual,reinterpret_cast<const void *>(base+word.offset),4);
  if(actual!=word.value)return false;
 }
 return true;
}
}
