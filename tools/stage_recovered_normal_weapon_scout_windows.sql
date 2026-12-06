-- The recovered normal Weapon Scouts require the signed iOS pins from 61105.
-- Keep the dedicated ALfheim and Halloween windows and their original shop rules.
begin;

create temporary table restored_normal_weapon_scouts on commit drop as
select r.*, timestamptz '2026-12-07 00:00:00+00'+r.week_index*interval '7 days' as starts_at,
  timestamptz '2026-12-07 00:00:00+00'+(r.week_index+1)*interval '7 days' as ends_at
from jsonb_to_recordset($rows$[
  {"client_id":1610051,"id":"archived-normal-weapons-10051-v1","title":"Fairy Realm’s Harvest Prayer Weapons","archive_path":"005/10051_weapon_top_s.png","sha256":"04b7cc69cc160dc435dd9b98d9231e3c1bc96a7fd7294aa946f8888d587b71a6","bytes":280871,"week_index":0,"featured":[1400254,1100324,1800244,1500264]},
  {"client_id":1610061,"id":"archived-normal-weapons-10061-v1","title":"Burning Fire Weapons","archive_path":"006/10061_weapon_top_s.png","sha256":"3f56c7e20dc12de0e251c00003311440dbe85e6d45cb85922897beb7a8d261ef","bytes":311181,"week_index":0,"featured":[1800204,1500224,1100294,1600164]},
  {"client_id":1610071,"id":"archived-normal-weapons-10071-v1","title":"Christmas Gifts Weapons I","archive_path":"007/10071_weapon_top_s.png","sha256":"d4b8b4062fbdc4d650b60d658f70867316429a105d8e3ce97bbcc539baff1445","bytes":325042,"week_index":2,"featured":[1200144,1300204,1800254,1100344,1500274]},
  {"client_id":1610072,"id":"archived-normal-weapons-10072-v1","title":"Christmas Gifts Weapons II","archive_path":"007/10072_weapon_top_s.png","sha256":"9b4396c2a7a1ee6a1692b2e0abfc0c94b493314086729234537e8e39a03a7aff","bytes":323287,"week_index":2,"featured":[1400264,1600184,1400274,1100334]},
  {"client_id":1610081,"id":"archived-normal-weapons-10081-v1","title":"New Year’s First Dance Weapons","archive_path":"008/10081_weapon_top_s.png","sha256":"1b2559ee83fdc060fbeb75e1744acbcf550284e96cdc4ff4d102f51b84c9293e","bytes":297266,"week_index":3,"featured":[1100444,1300224,1400294,1700204,1800284]},
  {"client_id":1610091,"id":"archived-normal-weapons-10091-v1","title":"Deep Sea God’s Guidance Weapons","archive_path":"009/10091_weapon_top_s.png","sha256":"ebc7dfb82de9abf6316d22a5c570865c1481b9b0d6cd18d901ff381d72b8f8c6","bytes":208769,"week_index":1,"featured":[1800214,1300194,1500234,1100384]},
  {"client_id":1610101,"id":"archived-normal-weapons-10101-v1","title":"Hollow Realization Weapons","archive_path":"010/10101_weapon_top_s.png","sha256":"deab0ff81293330153c90f7bf3cd54a6e0d74cea309592795740a15b57ecceb8","bytes":264349,"week_index":1,"featured":[1200154,1300284,1100274,1300294]},
  {"client_id":1610111,"id":"archived-normal-weapons-10111-v1","title":"Valentine’s Day 2017 Weapons","archive_path":"011/10111_weapon_top_s.png","sha256":"911486dfc472498a64c5e1f8424e3107365c81d9935ee2f540c2d8bf333761e2","bytes":255223,"week_index":9,"featured":[1300244,1400334,1700224,1100504]},
  {"client_id":1610131,"id":"archived-normal-weapons-10131-v1","title":"The Accelerating Reality Weapons","archive_path":"013/10131_weapon_top_s.png","sha256":"8e3195175163ca8c4941cab051941ca38f51648bb0bd46777915c74863c05984","bytes":209195,"week_index":3,"featured":[1100514,1300254,1600214,1400344,1500324]},
  {"client_id":1610141,"id":"archived-normal-weapons-10141-v1","title":"Hooray ★ Love Cheers Weapons","archive_path":"014/10141_weapon_top_s.png","sha256":"bea527be90ebc68a5690ef63bb7f327ac3bc2d0ea208aaf402b7c944c907610f","bytes":249043,"week_index":4,"featured":[1700234,1100414,1400194,1500334,1300164]},
  {"client_id":1610151,"id":"archived-normal-weapons-10151-v1","title":"Spring Breeze Hina-Matsuri Festival Weapons","archive_path":"015/10151_weapon_top_s.png","sha256":"26c4fdd38536af0e61e17edf5c651d30c417e0bdfdf224047b3d97a28595268f","bytes":242424,"week_index":12,"featured":[1100594,1400364,1300324]},
  {"client_id":1610161,"id":"archived-normal-weapons-10161-v1","title":"Deadly Beautiful Kunoichi Weapons","archive_path":"016/10161_weapon_top_s.png","sha256":"76965a3362c8b2dba81681a4cdc8ac01a08d965ead1ec21dacf8d8ee994e66be","bytes":269692,"week_index":4,"featured":[1300234,1100464,1400324,1800294,1500314]},
  {"client_id":1610171,"id":"archived-normal-weapons-10171-v1","title":"Alicization – The Knights’ Encounter Weapons","archive_path":"017/10171_weapon_top_s.png","sha256":"144276465599b664a46343fae045b2ed80ad6ba16491577e0de43cf5beeacc9c","bytes":256955,"week_index":5,"featured":[1100484,1100494]},
  {"client_id":1610181,"id":"archived-normal-weapons-10181-v1","title":"Enduring Love in Another Space Weapons","archive_path":"018/10181_weapon_top_s.png","sha256":"514f55409f8e200ecd2dcfa970dc5fc1a98d48216fd2a2f62122904d5a037bf9","bytes":259580,"week_index":5,"featured":[1100584,1800304,1400384,1500374,1700244,1300304]},
  {"client_id":1610191,"id":"archived-normal-weapons-10191-v1","title":"Blooming School Life Weapons","archive_path":"019/10191_weapon_top_s.png","sha256":"0801e692a962ef686730e6b64e908a0553ced95362d0fb81d855f429efa76107","bytes":252873,"week_index":6,"featured":[1100604,1500384,1700254]},
  {"client_id":1610201,"id":"archived-normal-weapons-10201-v1","title":"Princess from the Virtual World Weapons","archive_path":"020/10201_weapon_top_s.png","sha256":"b6c5ef021b813a9064b1b05d30a47fe5ac5651aa75ed3df9616a35e936755824","bytes":266443,"week_index":6,"featured":[1400374,1100574,1800314,1300314,1500364,1600234]},
  {"client_id":1610211,"id":"archived-normal-weapons-10211-v1","title":"To Your Heart – Maid in Balmy Breeze Weapons","archive_path":"021/10211_weapon_top_s.png","sha256":"2fd58b80ec99bd2a40ac872fd74e22a87156e43da10676646b61632a538f69b0","bytes":276338,"week_index":7,"featured":[1100614,1800334,1400394,1500394,1700264,1300344]},
  {"client_id":1610221,"id":"archived-normal-weapons-10221-v1","title":"Beautiful Girls Playing in the Water Weapons","archive_path":"022/10221_weapon_top_s.png","sha256":"97427766d8d29a6b2ba0fb926a08865ce32749a5cd3d02cd2304a32e98d49752","bytes":267991,"week_index":7,"featured":[1500424,1100674,1400424]},
  {"client_id":1610241,"id":"archived-normal-weapons-10241-v1","title":"Poetry of Constellation Weapons","archive_path":"024/10241_weapon_top_s.png","sha256":"ab04e794e106f4e3e068ad2c365f0e01b484accb5247758d17f7082eb2103155","bytes":269122,"week_index":8,"featured":[1100624,1900014,1900024,1300354]},
  {"client_id":1610251,"id":"archived-normal-weapons-10251-v1","title":"Eternal Love – Dreaming Brides Weapons","archive_path":"025/10251_weapon_top_s.png","sha256":"eb563fe548149a648bfa00c236b2cf0160c12bb6f0fdc20b7b9c7bbc1391b91d","bytes":289612,"week_index":8,"featured":[1100634,1300364,1400404,1500404,1700274]},
  {"client_id":1610271,"id":"archived-normal-weapons-10271-v1","title":"Workers’ Cosplay Paradise Weapons","archive_path":"027/10271_weapon_top_s.png","sha256":"3871fe11c0c5da7f6827667a08e8113eaa184395207138ca2fc6b65ef74f36e8","bytes":216695,"week_index":9,"featured":[1600244,1300374,1500434,1100664,1400414,1900034]},
  {"client_id":1610281,"id":"archived-normal-weapons-10281-v1","title":"Raindrops Concerto Weapons","archive_path":"028/10281_weapon_top_s.png","sha256":"ddc127f32e7d87bd220841e23a9ba00588f4f86fc8ce2826d48b13e0062431c1","bytes":241374,"week_index":10,"featured":[1700284,1200164,1100654]},
  {"client_id":1610291,"id":"archived-normal-weapons-10291-v1","title":"Tropical Dream Weapons","archive_path":"029/10291_weapon_top_s.png","sha256":"112f48e4c5843a9033977efa77bdc244653679e415af7a98eb79878cadd3015c","bytes":254597,"week_index":10,"featured":[1100734,1400434,1300394,1100704,1200194]},
  {"client_id":1610301,"id":"archived-normal-weapons-10301-v1","title":"Yukata Night Weapons","archive_path":"030/10301_weapon_top_s.png","sha256":"96a249a6b5001fcc2aa777e18d12ce25e790e183ed97161c3cfa11790053e696","bytes":283689,"week_index":11,"featured":[1300414,1400444,1600264,1900084,1200204]},
  {"client_id":1610311,"id":"archived-normal-weapons-10311-v1","title":"Promised Night of the Stars Weapons","archive_path":"031/10311_weapon_top_s.png","sha256":"9bde86f2d557bb21eac7404cd9c909d273def752a9fd57265f301ad37333d42b","bytes":269895,"week_index":11,"featured":[1400454,1200224,1300404]},
  {"client_id":1610321,"id":"archived-normal-weapons-10321-v1","title":"Character Enhancement Vote Weapons","archive_path":"032/10321_weapon_top_s.png","sha256":"88b3367dd3651466da904e6a5119ef7270781d0cff0225bb7187e1e2ca98fcbd","bytes":269307,"week_index":12,"featured":[1300464,1100564,1300454,1100554,1100794]},
  {"client_id":1610331,"id":"archived-normal-weapons-10331-v1","title":"Beaming Summer Gals Weapons","archive_path":"033/10331_weapon_top_s.png","sha256":"0f36c43bfbf76667f4ca8550702d408cb20b1a9addec331169f8629926e2ac2f","bytes":256005,"week_index":13,"featured":[1300434,1900124,1600274,1400464,1500444]},
  {"client_id":1610341,"id":"archived-normal-weapons-10341-v1","title":"The Stormy Sea Jolly Roger Weapons","archive_path":"034/10341_weapon_top_s.png","sha256":"86bfa2f59da35f97f76201885946eefc24fcfb89d40f4a42dbc916da56c183a6","bytes":289271,"week_index":13,"featured":[1300444,1400474,1600284,1100744,1200214]},
  {"client_id":1610351,"id":"archived-normal-weapons-10351-v1","title":"Summer Night Festa Weapons","archive_path":"035/10351_weapon_top_s.png","sha256":"97ea568609752b9625bc5191537a84fe682a7f568cff323f987a681e234e90e4","bytes":250573,"week_index":14,"featured":[1100724,1300424,1900104]},
  {"client_id":1610371,"id":"archived-normal-weapons-10371-v1","title":"Proof of Trust × Bonds of Fate Weapons","archive_path":"037/10371_weapon_top_s.png","sha256":"0259c085d834ce07c1d259188c9372931834e8698b65fc9d9ba4bd78a5c338f7","bytes":258361,"week_index":14,"featured":[1700304,1100874,1200254,1300514]},
  {"client_id":1610401,"id":"archived-normal-weapons-10401-v1","title":"Alicization – The World Spins with Swords Weapons","archive_path":"040/10401_weapon_top_s.png","sha256":"5cdacaa9130d628a858bbeb57ad20ff8604407e9f0c3624ad550a6ed5dc785fa","bytes":261479,"week_index":15,"featured":[1100924,1100914]},
  {"client_id":1610411,"id":"archived-normal-weapons-10411-v1","title":"First Anniversary Countdown Vote Weapons","archive_path":"041/10411_weapon_top_s.png","sha256":"e1634256a48f71b848e23a9f3b3c3fd7cc3acfa8e48be604c270cb74e8273264","bytes":202329,"week_index":15,"featured":[1100884,1300524,1100894,1100904,1900144]},
  {"client_id":1610421,"id":"archived-normal-weapons-10421-v1","title":"Memory of Friendship & Passing of Time Weapons","archive_path":"042/10421_weapon_top_s.png","sha256":"8f84ac5ee57164b60b7251ccd1e80907a6f58b8444a1c6a0d3d14412fed154a1","bytes":248959,"week_index":16,"featured":[1300534,1100934,1400514,1500494]},
  {"client_id":1610431,"id":"archived-normal-weapons-10431-v1","title":"Chivalric Mens’ Uproarious Banquet Weapons","archive_path":"043/10431_weapon_top_s.png","sha256":"a02f3e8b44d6df796ae76477aff41c304da75bf951d5967fcba2160df8638793","bytes":223521,"week_index":16,"featured":[1100834,1500464]},
  {"client_id":1610441,"id":"archived-normal-weapons-10441-v1","title":"Moonlight Halloween Parade Weapons","archive_path":"044/10441_weapon_top_s.png","sha256":"79261961774e1cb9157b35c5afa98f772046b6f6930303278427e61ceab57e0c","bytes":244562,"week_index":46,"featured":[1100804,1200234,1100814,1800354]},
  {"client_id":1610451,"id":"archived-normal-weapons-10451-v1","title":"Happy Halloween Night Weapons","archive_path":"045/10451_weapon_top_s.png","sha256":"7806a160a4fb469f53cb99a8880ced0609e2408905d0061c2a8a55a973a457ee","bytes":231705,"week_index":46,"featured":[1600294,1400484,1500454,1300474]},
  {"client_id":1610461,"id":"archived-normal-weapons-10461-v1","title":"Baton of Friendship! Sports Festival Weapons","archive_path":"046/10461_weapon_top_s.png","sha256":"bb55d41821b73907ea88320216708c2b39aad069d7afc490d1948abf9f5ec63d","bytes":230528,"week_index":17,"featured":[1300484,1400494,1100824,1900134]},
  {"client_id":1610481,"id":"archived-normal-weapons-10481-v1","title":"Great Enhancement Vote Weapons","archive_path":"048/10481_weapon_top_s.png","sha256":"126e1712c216c2faa62ac65bd772b535f00e065ecfe3125112a22b61b13101a7","bytes":217099,"week_index":17,"featured":[1200274,1100884,1300524,1100894]}
]$rows$::jsonb)
 as r(client_id integer,id text,title text,archive_path text,sha256 text,bytes integer,week_index integer,featured jsonb);

do $guard$
begin
  if (select count(*) from restored_normal_weapon_scouts)<>38
     or exists (select 1 from restored_normal_weapon_scouts group by week_index having count(*)>2)
     or exists (
      select 1 from restored_normal_weapon_scouts w
      where not exists (
        select 1 from saomd.scout_archive_urls a
        where (a.archive_path,a.sha256,a.byte_size)=(w.archive_path,w.sha256,w.bytes)
      ) or exists (
        select 1 from jsonb_array_elements_text(w.featured) equipped(id)
        where not exists (
          select 1 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
          where m.source_name='equipment' and m.collection='equipments' and m.record_key=equipped.id
            and s.source_sha256='749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb'
            and m.payload->>'rarity'='4' and m.payload->>'category'='1'
        )
      )
     )
  then raise exception 'A restored Weapon Scout is missing an original poster or featured equipment'; end if;

  if exists (
    select 1 from restored_normal_weapon_scouts w
    join saomd.website_weapon_scout_catalog c on c.client_id=w.client_id or c.id=w.id
    where (c.client_id,c.id,c.name,c.archive_path) is distinct from (w.client_id,w.id,w.title,w.archive_path)
  ) or exists (
    select 1 from restored_normal_weapon_scouts w
    join saomd.weapon_scout_windows a on a.client_id=w.client_id
      and tstzrange(w.starts_at,w.ends_at,'[)')&&tstzrange(a.starts_at,a.ends_at,'[)')
    where (a.starts_at,a.ends_at) is distinct from (w.starts_at,w.ends_at)
  )
  then raise exception 'A restored Weapon Scout has a conflicting publication'; end if;
end
$guard$;

alter table saomd.weapon_scout_windows
  drop constraint weapon_scout_windows_client_id_check,
  add constraint weapon_scout_windows_client_id_check
    check (client_id in (1555102,1555103) or client_id between 1610000 and 1699999);

insert into saomd.website_weapon_scout_catalog (client_id,id,name,archive_path)
select client_id,id,title,archive_path from restored_normal_weapon_scouts
on conflict (client_id) do nothing;

insert into saomd.weapon_scout_windows (client_id,starts_at,ends_at)
select client_id,starts_at,ends_at from restored_normal_weapon_scouts
on conflict (client_id,starts_at) do nothing;

set constraints all immediate;
select count(*) AS scheduled_weapon_scouts,min(starts_at) as first_start,max(ends_at) as last_end
from restored_normal_weapon_scouts;

commit;
