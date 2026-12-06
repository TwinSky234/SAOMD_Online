/*
 * P4.34 READ-ONLY quest/release runtime probe for original build-555 ARM64.
 * No replacements, no return-value edits, no backend calls and no save writes.
 *
 * Static provenance:
 * - GameApi::fetchQuestDetail starts at RVA 0xdd54e8 and receives
 *   (GameApi*, quest_id, DifficultyLevel).
 * - GameApi::fetchQuestResult starts at RVA 0xdd48a4 and receives
 *   (GameApi*, quest_result_id).
 * - GameApi::fetchClearedQuestKeyList starts at RVA 0xdea8a4 and uses
 *   the original route "user/cleared-quests".
 * - feature release gate is RVA 0xdeffb4.
 * - release presence check is RVA 0xfc4fc0 (LocalStorage key releaseId_{0}).
 * - function lock check is RVA 0xfc50e8 (LocalStorage key function_lock_{0}).
 *
 * P4.31/P4.32/P4.33 Town patches do not modify the probe targets.
 */
'use strict';

const EXPECTED = Object.freeze([
  [0xdd54e8,'fc6fbaa9fa6701a9f85f02a9f65703a9'],
  [0xdd48a4,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xdea8a4,'f85fbca9f65701a9f44f02a9fd7b03a9'],
  [0xdeffb4,'f44fbea9fd7b01a9fd430091f303012a'],
  [0xfc4fc0,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xfc50e8,'f657bda9f44f01a9fd7b02a9fd830091'],
  [0xba3f5c,'e0030032c0035fd6']
]);
const MISSION_GATE_RETURNS = new Set(['0x1239858','0x1239944']);
const listeners=[];
let installed=false;
let lastQuest=null;

function emit(event,details={}){
  try{send({event,...details});}catch(_){}
}
function hex(bytes){
  if(bytes===null)return '';
  const a=new Uint8Array(bytes),out=[];
  for(const value of a)out.push(value.toString(16).padStart(2,'0'));
  return out.join('');
}
function offset(base,address){
  try{return address.sub(base).toString();}catch(_){return 'unknown';}
}
function verify(base){
  for(const [off,want] of EXPECTED){
    const got=hex(base.add(off).readByteArray(want.length/2));
    if(got!==want){
      emit('p434-fingerprint-rejected',{offset:'0x'+off.toString(16),expected:want,actual:got});
      return false;
    }
  }
  // The two original Mission feature-gate BL instructions must still exist.
  const gate1=hex(base.add(0x1239854).readByteArray(4));
  const gate2=hex(base.add(0x1239940).readByteArray(4));
  if(gate1!=='d8d9ee97'||gate2!=='9dd9ee97'){
    emit('p434-fingerprint-rejected',{offset:'mission-gate-calls',gate1,gate2});
    return false;
  }
  return true;
}
function attach(base,off,callbacks){
  listeners.push(Interceptor.attach(base.add(off),callbacks));
}

function install(module){
  if(installed||module.name!=='libcocos2dcpp.so')return;
  if(Process.arch!=='arm64'||Process.pointerSize!==8){
    emit('p434-unsupported-architecture',{architecture:Process.arch});
    return;
  }
  const base=module.base;
  try{
    if(!verify(base))return;

    attach(base,0xdd54e8,{
      onEnter(args){
        const questId=args[1].toUInt32();
        const difficulty=args[2].toUInt32()&0xff;
        lastQuest={questId,difficulty,at:Date.now()};
        emit('p434-quest-detail',{
          questId,difficulty,caller:offset(base,this.returnAddress)
        });
      }
    });

    attach(base,0xdd48a4,{
      onEnter(args){
        emit('p434-quest-result-fetch',{
          questResultId:args[1].toUInt32(),
          selectedQuestId:lastQuest?lastQuest.questId:null,
          selectedDifficulty:lastQuest?lastQuest.difficulty:null,
          selectionAgeMs:lastQuest?Math.max(0,Date.now()-lastQuest.at):null,
          caller:offset(base,this.returnAddress)
        });
      }
    });

    attach(base,0xdea8a4,{
      onEnter(){
        emit('p434-cleared-quests-fetch',{
          caller:offset(base,this.returnAddress),
          selectedQuestId:lastQuest?lastQuest.questId:null
        });
      }
    });

    attach(base,0xdeffb4,{
      onEnter(args){
        this.releaseId=args[1].toUInt32();
        this.caller=offset(base,this.returnAddress);
        this.mission=MISSION_GATE_RETURNS.has(this.caller);
        if(this.mission||this.releaseId===1){
          emit('p434-release-gate-enter',{
            releaseId:this.releaseId,caller:this.caller,missionCallsite:this.mission
          });
        }
      },
      onLeave(result){
        if(this.mission||this.releaseId===1){
          emit('p434-release-gate-return',{
            releaseId:this.releaseId,caller:this.caller,missionCallsite:this.mission,
            unlocked:!!(result.toInt32()&1)
          });
        }
      }
    });

    attach(base,0xfc4fc0,{
      onEnter(args){
        this.releaseId=args[0].toUInt32();
        this.caller=offset(base,this.returnAddress);
      },
      onLeave(result){
        if(this.releaseId===1){
          emit('p434-release-presence',{
            releaseId:this.releaseId,caller:this.caller,
            present:!!(result.toInt32()&1)
          });
        }
      }
    });

    attach(base,0xfc50e8,{
      onEnter(args){
        this.releaseId=args[0].toUInt32();
        this.caller=offset(base,this.returnAddress);
      },
      onLeave(result){
        if(this.releaseId===1){
          emit('p434-function-lock',{
            releaseId:this.releaseId,caller:this.caller,
            locked:!!(result.toInt32()&1)
          });
        }
      }
    });

    attach(base,0xba3f5c,{
      onEnter(){this.caller=offset(base,this.returnAddress);},
      onLeave(result){
        // fc4fc0 calls this at return RVA 0xfc4ff0 while deciding whether
        // releaseId_{N} or the offline availability mask is authoritative.
        if(this.caller==='0xfc4ff0'){
          emit('p434-release-driver-mode',{
            caller:this.caller,offlineBranch:!!(result.toInt32()&1)
          });
        }
      }
    });

    installed=true;
    emit('p434-probe-ready',{
      build:555,mode:'read-only-quest-progression',
      writes:false,replacements:false,backendCalls:false,
      targets:{
        fetchQuestDetail:'0xdd54e8',
        fetchQuestResult:'0xdd48a4',
        fetchClearedQuestKeyList:'0xdea8a4',
        releaseGate:'0xdeffb4'
      }
    });
  }catch(error){
    for(const listener of listeners.splice(0)){
      try{listener.detach();}catch(_){}
    }
    emit('p434-hook-installation-failed',{reason:String(error&&error.message||error)});
  }
}

const observer=Process.attachModuleObserver({
  onAdded(module){
    try{install(module);}catch(error){
      emit('p434-module-observer-failed',{reason:String(error&&error.message||error)});
    }
  }
});
