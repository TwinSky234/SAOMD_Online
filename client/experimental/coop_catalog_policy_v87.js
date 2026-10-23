'use strict';
function createCoopCatalogPolicy(value){
 if(!value||value.version!==87||value.build!==555||!Array.isArray(value.approved)||!value.approved.length)throw Error('Co-op catalog missing');
 const entries=new Map();
 for(const row of value.approved){
  if(!Array.isArray(row)||row.length!==2||!Number.isInteger(row[0])||row[0]<1||row[0]>2147483647||entries.has(row[0])||
   !Array.isArray(row[1])||!row[1].length||new Set(row[1]).size!==row[1].length||row[1].some(d=>!Number.isInteger(d)||d<1||d>255))throw Error('Co-op catalog invalid');
  entries.set(row[0],new Set(row[1]));
 }
 return Object.freeze({hasQuest:id=>entries.has(id),supports:(id,native,difficulty)=>Number.isInteger(native)&&native>=1&&native<=255&&entries.get(id)?.has(difficulty)===true,size:entries.size});
}
if(typeof module!=='undefined')module.exports={createCoopCatalogPolicy};
