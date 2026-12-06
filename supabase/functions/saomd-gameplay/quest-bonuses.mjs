import original from './original-quest-bonuses.json' with {type:'json'};

if(original.sources.bonus_mission!=='f2b59e77b4f2f155000e25fc78aae1b62e62c6fc29a80f7c9f7323fa361e6932'||
   original.sources.bonus_mission_contents!=='91c3e5dc927e7e4181f143dc9e67cc409a63493cf57d6085a6503ef7a3215eb8')
 throw Error('Wrong original quest bonus catalog');

export function earnedExtraQuestBonuses(run,level,evidence,paid){
 if(run.world_id!==9001||run.outcome!=='success')return [];
 const {clear_s_rank_time:s,clear_a_rank_time:a,clear_b_rank_time:b}=level;
 const seconds=run.duration_ms/1000;
 const rank=seconds>0&&s>0&&a>=s&&b>=a
  ?seconds<=s?1:seconds<=a?2:seconds<=b?3:4
  :0;
 return (original.groups[level.bonus_missions_id]??[])
  .filter(([slot,type,condition,group])=>group>0&&!paid.has(slot)&&(
   slot===0||
   (type===1&&rank>0&&condition>=1&&condition<=3&&rank<=condition)||
   (type===4&&evidence?.deaths!==undefined&&evidence.deaths<=condition)||
   (type===10&&condition===0&&evidence?.all_enemies_defeated===true)))
  .map(([slot,,,reward_group_id])=>({slot,reward_group_id}));
}
