create table saomd.scout_rotation_variants (
  week_slot smallint primary key check (week_slot between 0 and 20),
  banner_id text not null unique references saomd.banners(id),
  art_sha256 text not null check (art_sha256 ~ '^[a-f0-9]{64}$'),
  pool_size integer not null check (pool_size > 0),
  total_weight bigint not null check (total_weight between 1 and 2147483647)
);
alter table saomd.scout_rotation_variants enable row level security;
revoke all on saomd.scout_rotation_variants from public, anon, authenticated;

create temporary table recovered_scout_variants on commit drop as
select x->>0 as id, (x->>1)::integer as source_id, (x->>2)::smallint as week_slot,
  x->>3 as name, x->>4 as art, x->>5 as art_sha256, x->6 as featured,
  (x->>7)::integer as base_source, x->>8 as note, x->9 as pool
from jsonb_array_elements($variants$[
["personal-standard-20012-normal-v1",20012,1,"Start Dash Scout — SAO Saga Rate-Up","20012_scout_top.png","13a7212a85bc07c003e2ca96b1c07204962d9749ed9f259d4932f6176e944316",[14001,34001,64001,84001,94001,104001],20011,"Revive reconstruction. Featured characters have double weight within the original 4-star pool. Draw Rates shows the full pool.",[[12001,2698],[12002,2698],[12003,2698],[12004,2698],[12005,2698],[12006,2698],[13001,665],[13002,665],[13003,665],[13004,665],[13005,665],[13006,665],[13007,665],[13008,665],[13009,665],[14001,336],[22001,2698],[22002,2698],[23001,665],[23002,665],[24001,168],[24002,168],[24003,168],[24004,168],[34001,336],[62001,2698],[62002,2698],[62003,2698],[63001,665],[63002,665],[63003,665],[63004,665],[64001,336],[82001,2698],[82002,2698],[82003,2698],[82004,2698],[83001,665],[83002,665],[83003,665],[84001,336],[84002,168],[92001,2698],[92002,2698],[92003,2698],[93001,665],[94001,336],[102001,2698],[102002,2698],[103001,665],[103002,665],[104001,336],[122001,2698],[123001,665],[124001,168],[143001,665],[143002,665],[143003,665],[143004,665],[163001,665],[163002,665],[163003,665],[163004,665],[164001,168]]],
["personal-standard-20013-normal-v1",20013,4,"Start Dash Scout — HF & LS Saga Rate-Up","20013_scout_top.png","5169d5e255072a0c88d47930c59a016100a304311dfde7b806485077e866dd44",[24003,24004,84002,164001],20011,"Revive reconstruction. Featured characters have double weight within the original 4-star pool. Draw Rates shows the full pool.",[[12001,2414],[12002,2414],[12003,2414],[12004,2414],[12005,2414],[12006,2414],[13001,595],[13002,595],[13003,595],[13004,595],[13005,595],[13006,595],[13007,595],[13008,595],[13009,595],[14001,168],[22001,2414],[22002,2414],[23001,595],[23002,595],[24001,168],[24002,168],[24003,336],[24004,336],[34001,168],[62001,2414],[62002,2414],[62003,2414],[63001,595],[63002,595],[63003,595],[63004,595],[64001,168],[82001,2414],[82002,2414],[82003,2414],[82004,2414],[83001,595],[83002,595],[83003,595],[84001,168],[84002,336],[92001,2414],[92002,2414],[92003,2414],[93001,595],[94001,168],[102001,2414],[102002,2414],[103001,595],[103002,595],[104001,168],[122001,2414],[123001,595],[124001,168],[143001,595],[143002,595],[143003,595],[143004,595],[163001,595],[163002,595],[163003,595],[163004,595],[164001,336]]],
["personal-standard-20014-normal-v1",20014,7,"Start Dash Scout — ALO & GGO Saga Rate-Up","20014_scout_top.png","fda739b0155c9211696d4435ebfed3be03a15ca6f8063db48dca024ad2d3acd2",[24001,24002,124001],20011,"Revive reconstruction. Featured characters have double weight within the original 4-star pool. Draw Rates shows the full pool.",[[12001,284],[12002,284],[12003,284],[12004,284],[12005,284],[12006,284],[13001,70],[13002,70],[13003,70],[13004,70],[13005,70],[13006,70],[13007,70],[13008,70],[13009,70],[14001,21],[22001,284],[22002,284],[23001,70],[23002,70],[24001,42],[24002,42],[24003,21],[24004,21],[34001,21],[62001,284],[62002,284],[62003,284],[63001,70],[63002,70],[63003,70],[63004,70],[64001,21],[82001,284],[82002,284],[82003,284],[82004,284],[83001,70],[83002,70],[83003,70],[84001,21],[84002,21],[92001,284],[92002,284],[92003,284],[93001,70],[94001,21],[102001,284],[102002,284],[103001,70],[103002,70],[104001,21],[122001,284],[123001,70],[124001,42],[143001,70],[143002,70],[143003,70],[143004,70],[163001,70],[163002,70],[163003,70],[163004,70],[164001,21]]],
["personal-standard-20021-normal-v1",20021,2,"ALfheim Online Reborn — Kirito & Asuna Rate-Up","20021_scout_top.png","d54814eed9efb2512208ff45c49695245ccd09418ded505908948a15b6081b0e",[34002,164002],20023,"Revive reconstruction. Featured characters have double weight within the new 4-star group. Draw Rates shows the full pool.",[[12001,9230],[12002,9230],[12003,9230],[12004,9230],[12005,9230],[12006,9230],[13001,2275],[13002,2275],[13003,2275],[13004,2275],[13005,2275],[13006,2275],[13007,2275],[13008,2275],[13009,2275],[14001,504],[22001,9230],[22002,9230],[23001,2275],[23002,2275],[24001,504],[24002,504],[24003,504],[24004,504],[34001,504],[34002,1248],[62001,9230],[62002,9230],[62003,9230],[63001,2275],[63002,2275],[63003,2275],[63004,2275],[64001,504],[82001,9230],[82002,9230],[82003,9230],[82004,9230],[83001,2275],[83002,2275],[83003,2275],[84001,504],[84002,504],[84003,624],[92001,9230],[92002,9230],[92003,9230],[93001,2275],[94001,504],[102001,9230],[102002,9230],[103001,2275],[103002,2275],[104001,504],[104002,624],[122001,9230],[123001,2275],[124001,504],[143001,2275],[143002,2275],[143003,2275],[143004,2275],[144001,624],[163001,2275],[163002,2275],[163003,2275],[163004,2275],[164001,504],[164002,1248]]],
["personal-standard-20022-normal-v1",20022,5,"ALfheim Online Reborn — Silica/Lisbeth/Sinon Rate-Up","20022_scout_top.png","92f80544e9ca93e7d8cff0fe5611ff09a557cbec73572b456e4d562d458d36c4",[84003,104002,144001],20023,"Revive reconstruction. Featured characters have double weight within the new 4-star group. Draw Rates shows the full pool.",[[12001,9230],[12002,9230],[12003,9230],[12004,9230],[12005,9230],[12006,9230],[13001,2275],[13002,2275],[13003,2275],[13004,2275],[13005,2275],[13006,2275],[13007,2275],[13008,2275],[13009,2275],[14001,504],[22001,9230],[22002,9230],[23001,2275],[23002,2275],[24001,504],[24002,504],[24003,504],[24004,504],[34001,504],[34002,546],[62001,9230],[62002,9230],[62003,9230],[63001,2275],[63002,2275],[63003,2275],[63004,2275],[64001,504],[82001,9230],[82002,9230],[82003,9230],[82004,9230],[83001,2275],[83002,2275],[83003,2275],[84001,504],[84002,504],[84003,1092],[92001,9230],[92002,9230],[92003,9230],[93001,2275],[94001,504],[102001,9230],[102002,9230],[103001,2275],[103002,2275],[104001,504],[104002,1092],[122001,9230],[123001,2275],[124001,504],[143001,2275],[143002,2275],[143003,2275],[143004,2275],[144001,1092],[163001,2275],[163002,2275],[163003,2275],[163004,2275],[164001,504],[164002,546]]],
["personal-standard-20034-normal-v1",20034,0,"Refreshing Wind Bonds — Asuna 4x Rate-Up","20034_scout_top_s.png","d082ea8b136b79ae1c351dd4429eb96b7218de016a64ffe0e9236b3fc5085c42",[64002],20033,"Revive reconstruction. The featured unit has four times its base chance (1.28% per draw). Draw Rates shows the full pool.",[[12001,3550],[12002,3550],[12003,3550],[12004,3550],[12005,3550],[12006,3550],[13001,875],[13002,875],[13003,875],[13004,875],[13005,875],[13006,875],[13007,875],[13008,875],[13009,875],[14001,140],[22001,3550],[22002,3550],[23001,875],[23002,875],[24001,140],[24002,140],[24003,140],[24004,140],[24005,84],[34001,140],[34002,140],[62001,3550],[62002,3550],[62003,3550],[63001,875],[63002,875],[63003,875],[63004,875],[64001,140],[64002,1344],[82001,3550],[82002,3550],[82003,3550],[82004,3550],[83001,875],[83002,875],[83003,875],[84001,140],[84002,140],[84003,140],[84004,84],[92001,3550],[92002,3550],[92003,3550],[93001,875],[94001,140],[102001,3550],[102002,3550],[103001,875],[103002,875],[104001,140],[104002,140],[104003,84],[122001,3550],[123001,875],[124001,140],[143001,875],[143002,875],[143003,875],[143004,875],[144001,140],[163001,875],[163002,875],[163003,875],[163004,875],[164001,140],[164002,140],[164004,84]]],
["personal-standard-20031-normal-v1",20031,3,"Refreshing Wind Bonds — Asuna & Leafa Rate-Up","20031_scout_top.png","a229189e694fd34b49b6551b5eed6873712d4f8c3b415321ac43324f47c59744",[64002,164004],20033,"Revive reconstruction. Featured characters have double weight within the new 4-star group. Draw Rates shows the full pool.",[[12001,710],[12002,710],[12003,710],[12004,710],[12005,710],[12006,710],[13001,175],[13002,175],[13003,175],[13004,175],[13005,175],[13006,175],[13007,175],[13008,175],[13009,175],[14001,28],[22001,710],[22002,710],[23001,175],[23002,175],[24001,28],[24002,28],[24003,28],[24004,28],[24005,48],[34001,28],[34002,28],[62001,710],[62002,710],[62003,710],[63001,175],[63002,175],[63003,175],[63004,175],[64001,28],[64002,96],[82001,710],[82002,710],[82003,710],[82004,710],[83001,175],[83002,175],[83003,175],[84001,28],[84002,28],[84003,28],[84004,48],[92001,710],[92002,710],[92003,710],[93001,175],[94001,28],[102001,710],[102002,710],[103001,175],[103002,175],[104001,28],[104002,28],[104003,48],[122001,710],[123001,175],[124001,28],[143001,175],[143002,175],[143003,175],[143004,175],[144001,28],[163001,175],[163002,175],[163003,175],[163004,175],[164001,28],[164002,28],[164004,96]]],
["personal-standard-20035-normal-v1",20035,6,"Refreshing Wind Bonds — Lisbeth 4x Rate-Up","20035_scout_top_s.png","9daa29b70a796e5a078c3ec9d46a2ddf0f7f490b033f691cbd0e5a65705ef51f",[104003],20033,"Revive reconstruction. The featured unit has four times its base chance (1.28% per draw). Draw Rates shows the full pool.",[[12001,3550],[12002,3550],[12003,3550],[12004,3550],[12005,3550],[12006,3550],[13001,875],[13002,875],[13003,875],[13004,875],[13005,875],[13006,875],[13007,875],[13008,875],[13009,875],[14001,140],[22001,3550],[22002,3550],[23001,875],[23002,875],[24001,140],[24002,140],[24003,140],[24004,140],[24005,84],[34001,140],[34002,140],[62001,3550],[62002,3550],[62003,3550],[63001,875],[63002,875],[63003,875],[63004,875],[64001,140],[64002,84],[82001,3550],[82002,3550],[82003,3550],[82004,3550],[83001,875],[83002,875],[83003,875],[84001,140],[84002,140],[84003,140],[84004,84],[92001,3550],[92002,3550],[92003,3550],[93001,875],[94001,140],[102001,3550],[102002,3550],[103001,875],[103002,875],[104001,140],[104002,140],[104003,1344],[122001,3550],[123001,875],[124001,140],[143001,875],[143002,875],[143003,875],[143004,875],[144001,140],[163001,875],[163002,875],[163003,875],[163004,875],[164001,140],[164002,140],[164004,84]]],
["personal-standard-20032-normal-v1",20032,9,"Refreshing Wind Bonds — Yuuki/Silica/Lisbeth Rate-Up","20032_scout_top.png","b1cb0a48d19828ee7500f2ffa8939bb6b096d52a752d1de5bd997fe2477c8a17",[24005,84004,104003],20033,"Revive reconstruction. Featured characters have double weight within the new 4-star group. Draw Rates shows the full pool.",[[12001,710],[12002,710],[12003,710],[12004,710],[12005,710],[12006,710],[13001,175],[13002,175],[13003,175],[13004,175],[13005,175],[13006,175],[13007,175],[13008,175],[13009,175],[14001,28],[22001,710],[22002,710],[23001,175],[23002,175],[24001,28],[24002,28],[24003,28],[24004,28],[24005,84],[34001,28],[34002,28],[62001,710],[62002,710],[62003,710],[63001,175],[63002,175],[63003,175],[63004,175],[64001,28],[64002,42],[82001,710],[82002,710],[82003,710],[82004,710],[83001,175],[83002,175],[83003,175],[84001,28],[84002,28],[84003,28],[84004,84],[92001,710],[92002,710],[92003,710],[93001,175],[94001,28],[102001,710],[102002,710],[103001,175],[103002,175],[104001,28],[104002,28],[104003,84],[122001,710],[123001,175],[124001,28],[143001,175],[143002,175],[143003,175],[143004,175],[144001,28],[163001,175],[163002,175],[163003,175],[163004,175],[164001,28],[164002,28],[164004,42]]],
["personal-standard-20036-normal-v1",20036,12,"Refreshing Wind Bonds — Yuuki 4x Rate-Up","20036_scout_top_s.png","81ec59bb1fb164be50b17ac53153b0c2d3a525e9f9ef64e1943131c9cf53cdc0",[24005],20033,"Revive reconstruction. The featured unit has four times its base chance (1.28% per draw). Draw Rates shows the full pool.",[[12001,3550],[12002,3550],[12003,3550],[12004,3550],[12005,3550],[12006,3550],[13001,875],[13002,875],[13003,875],[13004,875],[13005,875],[13006,875],[13007,875],[13008,875],[13009,875],[14001,140],[22001,3550],[22002,3550],[23001,875],[23002,875],[24001,140],[24002,140],[24003,140],[24004,140],[24005,1344],[34001,140],[34002,140],[62001,3550],[62002,3550],[62003,3550],[63001,875],[63002,875],[63003,875],[63004,875],[64001,140],[64002,84],[82001,3550],[82002,3550],[82003,3550],[82004,3550],[83001,875],[83002,875],[83003,875],[84001,140],[84002,140],[84003,140],[84004,84],[92001,3550],[92002,3550],[92003,3550],[93001,875],[94001,140],[102001,3550],[102002,3550],[103001,875],[103002,875],[104001,140],[104002,140],[104003,84],[122001,3550],[123001,875],[124001,140],[143001,875],[143002,875],[143003,875],[143004,875],[144001,140],[163001,875],[163002,875],[163003,875],[163004,875],[164001,140],[164002,140],[164004,84]]],
["personal-standard-20037-normal-v1",20037,15,"Refreshing Wind Bonds — Leafa 4x Rate-Up","20037_scout_top_s.png","4f00b14b7013aca798fc07d49f9933d2cfad08cb2da06113f6dd97d3aa91eefd",[164004],20033,"Revive reconstruction. The featured unit has four times its base chance (1.28% per draw). Draw Rates shows the full pool.",[[12001,3550],[12002,3550],[12003,3550],[12004,3550],[12005,3550],[12006,3550],[13001,875],[13002,875],[13003,875],[13004,875],[13005,875],[13006,875],[13007,875],[13008,875],[13009,875],[14001,140],[22001,3550],[22002,3550],[23001,875],[23002,875],[24001,140],[24002,140],[24003,140],[24004,140],[24005,84],[34001,140],[34002,140],[62001,3550],[62002,3550],[62003,3550],[63001,875],[63002,875],[63003,875],[63004,875],[64001,140],[64002,84],[82001,3550],[82002,3550],[82003,3550],[82004,3550],[83001,875],[83002,875],[83003,875],[84001,140],[84002,140],[84003,140],[84004,84],[92001,3550],[92002,3550],[92003,3550],[93001,875],[94001,140],[102001,3550],[102002,3550],[103001,875],[103002,875],[104001,140],[104002,140],[104003,84],[122001,3550],[123001,875],[124001,140],[143001,875],[143002,875],[143003,875],[143004,875],[144001,140],[163001,875],[163002,875],[163003,875],[163004,875],[164001,140],[164002,140],[164004,1344]]],
["personal-standard-20038-normal-v1",20038,18,"Refreshing Wind Bonds — Silica 4x Rate-Up","20038_scout_top_s.png","3a261d6710978a3cf5ebb6cbcd6d8900ccf40f2d32950be7919becfdd5015f73",[84004],20033,"Revive reconstruction. The featured unit has four times its base chance (1.28% per draw). Draw Rates shows the full pool.",[[12001,3550],[12002,3550],[12003,3550],[12004,3550],[12005,3550],[12006,3550],[13001,875],[13002,875],[13003,875],[13004,875],[13005,875],[13006,875],[13007,875],[13008,875],[13009,875],[14001,140],[22001,3550],[22002,3550],[23001,875],[23002,875],[24001,140],[24002,140],[24003,140],[24004,140],[24005,84],[34001,140],[34002,140],[62001,3550],[62002,3550],[62003,3550],[63001,875],[63002,875],[63003,875],[63004,875],[64001,140],[64002,84],[82001,3550],[82002,3550],[82003,3550],[82004,3550],[83001,875],[83002,875],[83003,875],[84001,140],[84002,140],[84003,140],[84004,1344],[92001,3550],[92002,3550],[92003,3550],[93001,875],[94001,140],[102001,3550],[102002,3550],[103001,875],[103002,875],[104001,140],[104002,140],[104003,84],[122001,3550],[123001,875],[124001,140],[143001,875],[143002,875],[143003,875],[143004,875],[144001,140],[163001,875],[163002,875],[163003,875],[163004,875],[164001,140],[164002,140],[164004,84]]],
["personal-standard-20043-normal-v1",20043,8,"VR World Halloween Party — All Halloween Characters","20043_scout_top.png","b1208e6d1e65808f0926bf3d5ebbdb28fed238bdc84cae15c2efcb56a5997b2e",[34003,64003,84006,104004,104005,144002],20033,"Revive reconstruction. All six featured characters have equal weight. Draw Rates shows the full pool.",[[12001,16330],[12002,16330],[12003,16330],[12004,16330],[12005,16330],[12006,16330],[13001,4025],[13002,4025],[13003,4025],[13004,4025],[13005,4025],[13006,4025],[13007,4025],[13008,4025],[13009,4025],[14001,504],[22001,16330],[22002,16330],[23001,4025],[23002,4025],[24001,504],[24002,504],[24003,504],[24004,504],[24005,504],[34001,504],[34002,504],[34003,1288],[62001,16330],[62002,16330],[62003,16330],[63001,4025],[63002,4025],[63003,4025],[63004,4025],[64001,504],[64002,504],[64003,1288],[82001,16330],[82002,16330],[82003,16330],[82004,16330],[83001,4025],[83002,4025],[83003,4025],[84001,504],[84002,504],[84003,504],[84004,504],[84006,1288],[92001,16330],[92002,16330],[92003,16330],[93001,4025],[94001,504],[102001,16330],[102002,16330],[103001,4025],[103002,4025],[104001,504],[104002,504],[104003,504],[104004,1288],[104005,1288],[122001,16330],[123001,4025],[124001,504],[143001,4025],[143002,4025],[143003,4025],[143004,4025],[144001,504],[144002,1288],[163001,4025],[163002,4025],[163003,4025],[163004,4025],[164001,504],[164002,504],[164004,504]]],
["personal-standard-20041-normal-v1",20041,11,"VR World Halloween Party — Kirito/Asuna/Sinon Rate-Up","20041_scout_top.png","18c56d6487888d569b9b0b6d4b6feb499ffe64fbcfe0e65523d973fd8461dd1a",[34003,104004,144002],20033,"Revive reconstruction. Featured characters have double weight within the new 4-star group. Draw Rates shows the full pool.",[[12001,48990],[12002,48990],[12003,48990],[12004,48990],[12005,48990],[12006,48990],[13001,12075],[13002,12075],[13003,12075],[13004,12075],[13005,12075],[13006,12075],[13007,12075],[13008,12075],[13009,12075],[14001,1512],[22001,48990],[22002,48990],[23001,12075],[23002,12075],[24001,1512],[24002,1512],[24003,1512],[24004,1512],[24005,1512],[34001,1512],[34002,1512],[34003,5152],[62001,48990],[62002,48990],[62003,48990],[63001,12075],[63002,12075],[63003,12075],[63004,12075],[64001,1512],[64002,1512],[64003,2576],[82001,48990],[82002,48990],[82003,48990],[82004,48990],[83001,12075],[83002,12075],[83003,12075],[84001,1512],[84002,1512],[84003,1512],[84004,1512],[84006,2576],[92001,48990],[92002,48990],[92003,48990],[93001,12075],[94001,1512],[102001,48990],[102002,48990],[103001,12075],[103002,12075],[104001,1512],[104002,1512],[104003,1512],[104004,5152],[104005,2576],[122001,48990],[123001,12075],[124001,1512],[143001,12075],[143002,12075],[143003,12075],[143004,12075],[144001,1512],[144002,5152],[163001,12075],[163002,12075],[163003,12075],[163004,12075],[164001,1512],[164002,1512],[164004,1512]]],
["personal-standard-20042-normal-v1",20042,14,"VR World Halloween Party — Silica/Lisbeth/Yuuki Rate-Up","20042_scout_top.png","4fa2b483ac5ab2e214f3b4fac4d4d6daad3f4a9ae572eb143a8d3284c7bc8167",[64003,84006,104005],20033,"Revive reconstruction. Featured characters have double weight within the new 4-star group. Draw Rates shows the full pool.",[[12001,48990],[12002,48990],[12003,48990],[12004,48990],[12005,48990],[12006,48990],[13001,12075],[13002,12075],[13003,12075],[13004,12075],[13005,12075],[13006,12075],[13007,12075],[13008,12075],[13009,12075],[14001,1512],[22001,48990],[22002,48990],[23001,12075],[23002,12075],[24001,1512],[24002,1512],[24003,1512],[24004,1512],[24005,1512],[34001,1512],[34002,1512],[34003,2576],[62001,48990],[62002,48990],[62003,48990],[63001,12075],[63002,12075],[63003,12075],[63004,12075],[64001,1512],[64002,1512],[64003,5152],[82001,48990],[82002,48990],[82003,48990],[82004,48990],[83001,12075],[83002,12075],[83003,12075],[84001,1512],[84002,1512],[84003,1512],[84004,1512],[84006,5152],[92001,48990],[92002,48990],[92003,48990],[93001,12075],[94001,1512],[102001,48990],[102002,48990],[103001,12075],[103002,12075],[104001,1512],[104002,1512],[104003,1512],[104004,2576],[104005,5152],[122001,48990],[123001,12075],[124001,1512],[143001,12075],[143002,12075],[143003,12075],[143004,12075],[144001,1512],[144002,2576],[163001,12075],[163002,12075],[163003,12075],[163004,12075],[164001,1512],[164002,1512],[164004,1512]]]
]$variants$::jsonb) x;

do $$
begin
  if exists (
    select 1 from recovered_scout_variants v
    left join saomd.banners b on b.id = v.id and b.historical_source_id = v.source_id
      and b.provenance = 'personal_standard_fallback' and b.historical_art_file = v.art
    left join saomd.content_source_assets a on a.art_file = v.art and a.sha256 = v.art_sha256
    where b.id is null or a.art_file is null or b.ends_at > statement_timestamp()
       or char_length(v.name) > 96
  ) then raise exception 'Recovered Scout identity, artwork, or existing schedule mismatch'; end if;
  if exists (
    select 1 from recovered_scout_variants v
    cross join lateral jsonb_array_elements_text(v.featured) f(id)
    where not exists (select 1 from saomd.characters c where c.id = f.id::bigint and c.rarity = 4)
  ) then raise exception 'Featured Scout master missing'; end if;
end;
$$;

update saomd.banners b set name = v.name, cost = 25, active = false,
  starts_at = null, ends_at = null, step_rules = null, rules_note = v.note,
  registered_live_draw_enabled = true,
  draw_options = jsonb_build_object('revision',coalesce((b.draw_options->>'revision')::integer,0)+1,
    'provenance','personal_standard_fallback', 'options','[{"count":1,"cost":25},{"count":11,"cost":250}]'::jsonb,
    'sources',jsonb_build_array('original Scout artwork SHA-256 ' || v.art_sha256,
       'early verified family pool ' || v.base_source, v.note), 'featured_character_ids',v.featured)
from recovered_scout_variants v where b.id = v.id;

delete from saomd.banner_pool p using recovered_scout_variants v where p.banner_id = v.id;

insert into saomd.banner_pool(banner_id,character_id,weight)
select v.id,(u->>0)::bigint,(u->>1)::integer
from recovered_scout_variants v cross join lateral jsonb_array_elements(v.pool) u;

insert into saomd.scout_rotation_variants(week_slot,banner_id,art_sha256,pool_size,total_weight)
select v.week_slot,v.id,v.art_sha256,count(*),sum(p.weight)
from recovered_scout_variants v join saomd.banner_pool p on p.banner_id = v.id
group by v.week_slot,v.id,v.art_sha256;

CREATE OR REPLACE FUNCTION saomd.refresh_restored_scout_rotation()
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  anchor constant timestamptz := '2026-11-26 00:00:00+00';
  at_time timestamptz := statement_timestamp() + interval '15 minutes';
  week_number integer;
  week_start timestamptz;
  week_end timestamptz;
  normal_id text;
  variant_id text;
  step_id constant text := 'personal-stepup-archive-21181-v3';
  scout record;
begin
  if at_time < anchor then
    return;
  end if;
  if not pg_catalog.pg_try_advisory_xact_lock(31761, 1) then
    return;
  end if;

  week_number := floor(extract(epoch from at_time - anchor) / 604800)::integer;
  week_start := anchor + week_number * interval '168 hours';
  week_end := week_start + interval '168 hours';
  normal_id := (array['historical-refreshing-wind-20033-v1',
                      'historical-start-dash-20011-v1',
                      'historical-alo-reborn-20023-v1'])[1 + week_number % 3];

  update saomd.banners b set active = true, starts_at = week_start, ends_at = week_end
  where b.id = normal_id and b.provenance = 'historical_verified'
    and b.registered_live_draw_enabled and b.draw_options is not null and b.step_rules is null
    and exists (select 1 from saomd.banner_pool p where p.banner_id = b.id and p.weight > 0)
    and exists (select 1 from saomd.content_source_assets a where a.art_file = b.historical_art_file)
    and (b.starts_at,b.ends_at) is distinct from (week_start,week_end);

  select v.banner_id into variant_id
  from saomd.scout_rotation_variants v
  join saomd.banners b on b.id = v.banner_id
  join saomd.content_source_assets art on art.art_file = b.historical_art_file and art.sha256 = v.art_sha256
  where v.week_slot = week_number % 21
    and b.provenance = 'personal_standard_fallback'
    and b.registered_live_draw_enabled and b.draw_options is not null and b.step_rules is null
    and exists (select 1 from saomd.banner_pool p where p.banner_id = b.id
      having count(*) = v.pool_size and sum(p.weight) = v.total_weight);

  update saomd.banners b set active = true, starts_at = week_start, ends_at = week_end
  where b.id = variant_id and (b.starts_at,b.ends_at) is distinct from (week_start,week_end);

  if week_number % 3 = 2 then
    update saomd.banners b set starts_at = week_start, ends_at = week_end
    where b.id = step_id and b.active and b.registered_live_draw_enabled and b.step_rules is not null
      and exists (select 1 from saomd.content_assets
        where path = 'banner-preview/21181_scout_top_s.png' and active and data is not null)
      and (b.starts_at,b.ends_at) is distinct from (week_start,week_end);
  end if;

  for scout in
    select b.id, b.name, a.path, b.rules_note
    from saomd.banners b
    join saomd.content_assets a on a.path = 'banner-preview/' ||
      case when b.id = step_id then '21181_scout_top_s.png' else b.historical_art_file end
    where b.id in (normal_id, step_id, variant_id) and b.active and b.registered_live_draw_enabled
      and (b.starts_at,b.ends_at) = (week_start,week_end) and a.active and a.data is not null
  loop
    insert into saomd.notices (rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
    values (
      scout.id || ':' || week_number, scout.name,
      case when scout.id = variant_id then scout.rules_note
        else 'Open Scout for the featured characters, prices, and draw rates.' end, 'event',
      week_start, week_end, true,
      'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/asset?path=' ||
      replace(scout.path,'/','%2F')
    ) on conflict (rotation_key) do nothing;
  end loop;
end;
$function$;
