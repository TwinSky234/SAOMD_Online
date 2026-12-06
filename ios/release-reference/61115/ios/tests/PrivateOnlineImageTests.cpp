#include "../native/PrivateOnlineImage.hpp"
#include <vector>
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool ok){if(!ok)std::abort();++checks;}
int main(){
 std::vector<std::uint64_t> storage(0x700000/8);auto base=reinterpret_cast<std::uintptr_t>(storage.data());
 auto header=reinterpret_cast<mach_header_64 *>(base);header->magic=MH_MAGIC_64;header->cputype=CPU_TYPE_ARM64;header->filetype=MH_EXECUTE;header->ncmds=1;header->sizeofcmds=sizeof(segment_command_64);
 auto segment=reinterpret_cast<segment_command_64 *>(header+1);segment->cmd=LC_SEGMENT_64;segment->cmdsize=sizeof(*segment);std::strcpy(segment->segname,"__TEXT");segment->vmaddr=0x100000000;segment->filesize=segment->vmsize=storage.size()*8;
 for(auto word:saomd::privateImageWords)std::memcpy(reinterpret_cast<void *>(base+word.offset),&word.value,4);
 require(saomd::privateOnlineImageMatches(base));require(!saomd::privateOnlineImageMatches(0));
 for(auto word:saomd::privateImageWords){std::uint32_t bad=word.value^1;std::memcpy(reinterpret_cast<void *>(base+word.offset),&bad,4);require(!saomd::privateOnlineImageMatches(base));std::memcpy(reinterpret_cast<void *>(base+word.offset),&word.value,4);}
 header->cputype=CPU_TYPE_X86_64;require(!saomd::privateOnlineImageMatches(base));header->cputype=CPU_TYPE_ARM64;
 segment->filesize=4;require(!saomd::privateOnlineImageMatches(base));segment->filesize=segment->vmsize;
 segment->vmaddr=0;require(!saomd::privateOnlineImageMatches(base));segment->vmaddr=0x100000000;
 header->ncmds=257;require(!saomd::privateOnlineImageMatches(base));header->ncmds=1;
 segment->cmdsize=sizeof(*segment)+1;require(!saomd::privateOnlineImageMatches(base));segment->cmdsize=sizeof(*segment);
 require(saomd::privateOnlineImageMatches(base));
 std::printf("PASS: %u original ARM64 entry fingerprint, architecture, segment extent and load-command bound assertions.\n",checks);
}
