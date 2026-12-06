#pragma once
#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>

namespace saomd {
// gamelib::Product copy/destroy routines at 0x11a460 and 0x11a6e4.
struct DiamondShopProduct {
 std::string id, name;
 std::uint64_t unknown30=0;
 double price=0;
 std::string description, art;
 unsigned char unknown70[0x28]{};
 std::string unknown98;
 unsigned char unknownB0[0x28]{};
 std::string unknownD8, ends, displayPrice, unknown120, currency, begins;
 unsigned char flags[0x10]{};
 std::string unknown178, unknown190;
};
#if defined(__APPLE__)
static_assert(sizeof(DiamondShopProduct)==0x1a8);
static_assert(offsetof(DiamondShopProduct,price)==0x38);
static_assert(offsetof(DiamondShopProduct,art)==0x58);
static_assert(offsetof(DiamondShopProduct,displayPrice)==0x108);
static_assert(offsetof(DiamondShopProduct,flags)==0x168);
#endif
struct DiamondShopOffer {
 const char *sku;
 const char *checkout;
 const char *name;
 const char *description;
 const char *art;
 const char *banner;
};
inline constexpr DiamondShopOffer diamondShopOffers[]={
 {"BNEI0271_tier.8package3.qagl","bundle-9502901","Rainbow Essence Pack","75 Memory Diamonds + Rainbow Essence x3","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_31.png","images/diamond_shop/package_banner/202004_announce_pack_4.png"},
 {"BNEI0271_tier.18package1.qagl","bundle-9500901","New Year Great Pack Special","175 Memory Diamonds + upgrade materials","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_14.png","images/diamond_shop/package_banner/201901_announce_pack_2.png"},
 {"BNEI0271_tier.45package10.qagl","bundle-9502601","Almighty S. H. Crystal 50 Pack","450 Memory Diamonds + Almighty Hacking Crystal x50","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_28.png","images/diamond_shop/package_banner/202004_announce_pack_1.png"},
#define SAOMD_DIAMOND_OFFER(sku, checkout, diamonds, name, description, art, banner) {sku,checkout,name,description,art,banner},
#include "../data/RestoredDiamondShopOffers.inc"
#undef SAOMD_DIAMOND_OFFER
 {"md-5","md-5","Memory Diamond A","Get 5 Memory Diamonds","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_1.png",nullptr},
 {"md-25","md-25","Memory Diamond B","Get 25 Memory Diamonds","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_1.png",nullptr},
 {"md-50","md-50","Memory Diamond C","Get 50 Memory Diamonds","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_1.png",nullptr},
 {"md-125","md-125","Memory Diamond D","Get 125 Memory Diamonds","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_1.png",nullptr},
 {"md-250","md-250","Memory Diamond E","Get 250 Memory Diamonds","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_1.png",nullptr},
 {"md-360","md-360","Memory Diamond F","Get 360 Memory Diamonds","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_1.png",nullptr},
 {"md-700","md-700","Memory Diamond G","Get 700 Memory Diamonds","images/diamond_shop/list_ver_1_16/image_diamond_shop_list_1.png",nullptr},
};
inline std::vector<DiamondShopProduct> diamondShopProducts(){
 std::vector<DiamondShopProduct> products;
 products.reserve(sizeof(diamondShopOffers)/sizeof(diamondShopOffers[0]));
 for(const auto &offer:diamondShopOffers){
  DiamondShopProduct row;
  row.id=offer.sku;row.name=offer.name;row.description=offer.description;
  // The native renderer takes the substring after the last slash. A bare
  // filename yields an empty string and the row fails the artwork check.
  row.art=offer.art;
  row.displayPrice="S$0.00";row.currency="SGD";
  products.push_back(std::move(row));
 }
 return products;
}
inline const DiamondShopOffer *diamondShopOffer(const std::string &sku){
 for(const auto &offer:diamondShopOffers)if(sku==offer.sku)return &offer;
 return nullptr;
}
}
