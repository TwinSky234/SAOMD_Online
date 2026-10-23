"""V89b ARM-only cached-item handoff; retain all existing formation/member code."""
import argparse,hashlib,json,zipfile
from pathlib import Path
from build_multiplayer_identity_probe import repack
ROOT=Path(__file__).resolve().parents[1]
PINS={'5555':'d02cd17ca25435ec8f9043074b0af62f925f987a72449020f8b2b1a0d7dc1767','5595':'c64467e552d387fbd87530ad58a46dbfc0ff24de7b9fdae6ffcc4a86aade4009'}
BOOT='lib/arm64-v8a/libsaomd_boot.js.so'
sha=lambda b:hashlib.sha256(b).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--inputs',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();a.output.mkdir(exist_ok=False)
 old=(ROOT/'client/experimental/quest_rewards_v89.js').read_text(encoding='utf-8').encode();new=(ROOT/'client/experimental/quest_rewards_v97.js').read_text(encoding='utf-8').encode()
 assert sha(old)=='4cdc246b5aade91b38f811758ff357c6209c08a9a2cc5ce8bd9d8142ebf8e09f'
 report={}
 for port,pin in PINS.items():
  source=a.inputs/(port+'-arm64-aligned-debugSigned.apk');assert sha(source.read_bytes())==pin
  with zipfile.ZipFile(source) as z:
   boot=z.read(BOOT);assert boot.count(old)==1;patched=boot.replace(old,new,1)
   before=b'globalThis.SAOMDQuestRewardsV89=installQuestRewardsV89(';after=b'globalThis.SAOMDQuestRewardsV97=installQuestRewardsV97('
   assert patched.count(before)==1;patched=patched.replace(before,after,1)
   # Use the existing validated Town SDK service callback. No new frame/JNI hook.
   anchor=b"        if(this.row.kind==='party' && env.SAOMDQuestCoopDirectory)"
   assert patched.count(anchor)==1
   patched=patched.replace(anchor,b"        if(this.row.kind==='town' && env.SAOMDQuestRewardsV97)\n          env.SAOMDQuestRewardsV97.refreshItemsFromTownTick();\n"+anchor,1)
   depart=b"   report('coop-depart-formation-retained',{id,members:ids.length,backendWritten:false});"
   assert patched.count(depart)==1
   patched=patched.replace(depart,depart+b"\n   if(env.SAOMDQuestRewardsV97)env.SAOMDQuestRewardsV97.observeDepart(owner);",1)
   town=b"onLeave(){if(this.recovered){endedSession={...saved,owner:partyOwner};saved=null;partyOwner=null;}}"
   assert patched.count(town)==1
   patched=patched.replace(town,town[:-1]+b"if(env.SAOMDQuestRewardsV97)env.SAOMDQuestRewardsV97.onTownReturned();}",1)
   keep={n:sha(z.read(n)) for n in z.namelist() if not n.upper().startswith('META-INF/')}
  output=a.output/(port+'-arm64.apk');repack(source,output,{BOOT:patched})
  with zipfile.ZipFile(output) as z:assert [n for n in z.namelist() if sha(z.read(n))!=keep[n]]==[BOOT]
  report[port]={'sha256':sha(output.read_bytes()),'source_sha256':pin,'module_sha256':sha(new),'changed_entries':[BOOT],'base_changed':False,'formation_module_changed':False,'existing_lifecycle_observer_calls_added':True,'native_game_changed':False,'reward_grants_enabled':False}
 (a.output/'build.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
