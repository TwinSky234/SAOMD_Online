#include "../native/NativeJSON.hpp"
#include <cstdio>
#include <cmath>
#include <cstdlib>
static unsigned checks;
static void require(bool value){if(!value){std::fprintf(stderr,"FAIL: native JSON assertion %u\n",checks+1);std::abort();}++checks;}
int main(){@autoreleasepool{
  auto receipt=saomd::nativeJSONMap(@{@"diamond":@14,@"acknowledged":@YES,@"ids":@[@41,@42],
    @"description":@"Yuuki — ユウキ",@"current":@{@"title":@[@{@"id":@1001,@"slot_id":@0}]},
    @"nullable":NSNull.null,@"unsigned":@4294967295ULL,@"elapsed":@1.25});
  require(receipt.asMap().at("diamond").tag()==2);
  require(receipt.asMap().at("acknowledged").tag()==8);
  require(receipt.asMap().at("description").tag()==9);
  require(receipt.asMap().at("ids").asVector().size()==2);
  require(receipt.asMap().at("current").asMap().at("title").asVector().size()==1);
  require(receipt.asMap().at("nullable").tag()==0);
  require(receipt.asMap().at("unsigned").tag()==3);
  require(receipt.asMap().at("elapsed").tag()==7);
  auto wide=saomd::nativeJSONMap(@{@"signed":@(-9223372036854775807LL),@"unsigned":@(18446744073709551615ULL)});
  require(wide.asMap().at("signed").tag()==4&&wide.asMap().at("unsigned").tag()==5);
  auto roundtrip=saomd::nativeJSONDictionary(wide.asMap());require([roundtrip[@"signed"]longLongValue]==-9223372036854775807LL&&[roundtrip[@"unsigned"]unsignedLongLongValue]==UINT64_MAX);
  require([saomd::nativeJSONDictionary(receipt.asMap())[@"ids"]isEqual:@[@41,@42]]);
  auto nativeBool=saomd::NativeValue::boolean(true);reinterpret_cast<unsigned char *>(&nativeBool)[7]=0xa5;
  saomd::NativeValueMap borrowed;borrowed.emplace("flag",nativeBool);
  require([saomd::nativeJSONDictionary(borrowed)[@"flag"]isEqual:@YES]);
  const unichar nulKey[]={'b',0,'k'};
  NSString *embeddedNUL=[NSString stringWithCharacters:nulKey length:3];
  for(id bad in @[@{@"string":[@"x" stringByPaddingToLength:65537 withString:@"x" startingAtIndex:0]},
                  @{@"number":@(NAN)},@{@"object":[NSData data]},@{@1:@"non-string key"},
                  @{embeddedNUL:@1}]){
    bool stopped=false;try{saomd::nativeJSONMap(bad);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  id nested=@1;for(int i=0;i<34;++i)nested=@[nested];
  bool stopped=false;try{saomd::nativeJSONMap(@{@"nested":nested});}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  std::printf("PASS: %u bounded native JSON conversion assertions; synthetic receipts only.\n",checks);
}return 0;}
