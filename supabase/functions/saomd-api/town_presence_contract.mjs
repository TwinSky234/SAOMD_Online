export type TownPresenceInput={room_id:string,character_id:number,x:number,y:number,facing:number};
export function validateTownPresenceInput(v:unknown):TownPresenceInput{
 if(v===null||typeof v!=="object"||Array.isArray(v))throw Error("Object required");
 const o=v as Record<string,unknown>,keys=Object.keys(o);
 if(keys.some(k=>!["room_id","character_id","x","y","facing"].includes(k)))throw Error("Unknown request fields");
 if(typeof o.room_id!=="string"||!/^town-[a-z0-9_-]{1,32}$/.test(o.room_id))throw Error("Invalid room_id");
 if(typeof o.character_id!=="number"||!Number.isSafeInteger(o.character_id)||o.character_id<1||o.character_id>4294967295)throw Error("Invalid character_id");
 for(const k of ["x","y"] as const)if(typeof o[k]!=="number"||!Number.isFinite(o[k])||o[k]<-100000||o[k]>100000)throw Error("Invalid "+k);
 if(typeof o.facing!=="number"||!Number.isInteger(o.facing)||o.facing<-1||o.facing>1)throw Error("Invalid facing");
 return o as TownPresenceInput;
}
