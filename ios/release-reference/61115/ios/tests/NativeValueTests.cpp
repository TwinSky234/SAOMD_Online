#include "../native/NativeValue.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
static unsigned checks;
static void require(bool value) {if(!value)std::abort();++checks;}
int main() {
  using V=saomd::NativeValue;
  saomd::NativeValueMap nested;
  nested.emplace("master_title_id",V::unsignedInteger(1001));
  nested.emplace("slot_id",V::signedInteger(0));
  saomd::NativeValueVector titles;titles.push_back(V::map(std::move(nested)));
  saomd::NativeValueMap source;
  source.emplace("diamond",V::signedInteger(14));
  source.emplace("title",V::vector(std::move(titles)));
  source.emplace("description",V::string(std::string(200,'a')));
  V original=V::map(std::move(source));
  V copy=original;
  require(original.asMap().size()==3 && copy.asMap().size()==3);
  require(original.data()!=copy.data());
  require(original.asMap().at("description").data()!=copy.asMap().at("description").data());
  require(copy.asMap().at("title").asVector()[0].asMap().at("master_title_id").tag()==3);
  V moved=std::move(original);require(original.tag()==0 && moved.tag()==11);
  moved=V::boolean(true);require(moved.tag()==8);
  for (int i=0;i<100;++i) {V second=copy;second=V::vector({second,second});require(second.asVector().size()==2);}
  bool invalid=false;try{moved.asMap();}catch(const std::invalid_argument&){invalid=true;}require(invalid);
  std::printf("PASS: %u native Value deep-copy, move and recursive ownership assertions.\n",checks);
}
