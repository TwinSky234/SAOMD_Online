export const REVISION='approximate-seven-v1';
export const IDS=Object.freeze([35001,65001,25001,25002,85001,145001,105003]);
export function pick(random=()=>crypto.getRandomValues(new Uint32Array(1))[0]){
 const bound=Math.floor(4294967296/IDS.length)*IDS.length;
 for(let n=0;n<100;n++){const value=random();if(!Number.isInteger(value)||value<0||value>4294967295)throw Error('Invalid entropy');if(value<bound)return IDS[value%IDS.length];}
 throw Error('Entropy unavailable');
}
export function validateClaim(value){
 if(!value||Object.keys(value).sort().join(',')!=='build,protocol,revision'||value.build!==555||value.protocol!==1||value.revision!==REVISION)throw Error('Invalid tutorial claim');
}
export function banner(){return {info:{id:4005,type:4,name:'Free Tutorial Scout',description:'One free five-star character. Private reconstruction; seven characters with equal odds.',button_image_path:'',opened_at:0,closed_at:2147483647,step:0,step_type:[],label_image:[]},item:[],price_list:[{consume_type:1,consume_master_item_id:0,remain_limit_count:1,count_type:1,price:0,bonus_item_id:0}]};}
