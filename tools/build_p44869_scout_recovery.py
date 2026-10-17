"""Replace only the pinned Scout transport inside the signed V15 test split."""
import argparse,copy,hashlib,io,json,re,zipfile
from pathlib import Path
from p44869_multiplayer_gate import BOOT,LIB,ELF_SHA,is_signature
SOURCE_SHA='f1aac927d6204237a843c2c2632908e09b29f66447fd31903f71479d43cc974b'
TRANSPORT_SHA='8b8390241a53d84db1fd62dd1e5d159f9d62b36ed78b5fd55c84c4fc61d6ebf5'
def sha(b):return hashlib.sha256(b).hexdigest()
def prepare(source,transport,output,expected_source_sha=SOURCE_SHA):
 raw=source.read_bytes()
 if not re.fullmatch('[0-9a-f]{64}',expected_source_sha) or sha(raw)!=expected_source_sha:
  raise ValueError('Exact pinned source required')
 with zipfile.ZipFile(io.BytesIO(raw)) as z:
  if z.testzip() or len(z.namelist())!=len(set(z.namelist())):raise ValueError('Invalid source ZIP')
  original={i.filename:z.read(i) for i in z.infolist()}
  if sha(original[LIB])!=ELF_SHA:raise ValueError('Game native fingerprint mismatch')
  boot=original[BOOT].decode('utf-8');decoder=json.JSONDecoder();fragments=[]
  for match in re.finditer(r'eval\("',boot):
   text,_=decoder.raw_decode(boot[match.start()+5:])
   marker='/* SOURCE-ONLY Frida17/ARM64 bridge'
   if marker not in text:continue
   start=text.index(marker);end=text.index('/* Scout-first SAOMD build555',start)
   fragments.append(text[start:end])
  if len(fragments)!=1 or sha(fragments[0].encode())!=TRANSPORT_SHA:raise ValueError('Scout module drift')
  # The installed baseline predates the source-only duplicate recovery fix.
  decoded=next(decoder.raw_decode(boot[m.start()+5:])[0] for m in re.finditer(r'eval\("',boot)
    if ' function publishScoutRecovery(plan){' in decoder.raw_decode(boot[m.start()+5:])[0])
  begin=decoded.index(' function publishScoutRecovery(plan){')
  end=decoded.index(' function publishCachedOwnedProfile(profile){',begin)
  recovery=decoded[begin:end]
  if sha(recovery.encode())!='8b367201960af3185b15a4550ca1e152bd8174b46f72b6f3cd9107bc2b00f487':
   raise ValueError('Installed recovery function drift')
  repaired=recovery.replace('||plan.newMasterIds.length<1','',1)
  source_function=(Path(__file__).resolve().parents[1]/'client/r5_owned_native_append_source.js').read_text()
  a=source_function.index(' function publishScoutRecovery(plan){')
  function_end=source_function.index(' function publishCachedOwnedProfile(profile){',a)
  if repaired!=source_function[a:function_end]:raise ValueError('Source/artifact recovery mismatch')
  encoded_recovery=json.dumps(recovery)[1:-1]
  if boot.count(encoded_recovery)!=1:raise ValueError('Recovery function not unique')
  boot=boot.replace(encoded_recovery,json.dumps(repaired)[1:-1],1)
  old=json.dumps(fragments[0])[1:-1];new=json.dumps(transport.read_text(encoding='utf-8')+'\n')[1:-1]
  if boot.count(old)!=1:raise ValueError('Encoded module not unique')
  patched=boot.replace(old,new,1).encode('utf-8')
  output.parent.mkdir(parents=True,exist_ok=True)
  with zipfile.ZipFile(output,'x') as dst:
   for info in z.infolist():
    if not is_signature(info.filename):dst.writestr(copy.copy(info),patched if info.filename==BOOT else original[info.filename])
 with zipfile.ZipFile(output) as dst:
  if dst.testzip():raise ValueError('Candidate CRC failure')
  for name,value in original.items():
   if name!=BOOT and not is_signature(name) and dst.read(name)!=value:raise ValueError('Unrelated payload changed')
 return {'sourceSha256':sha(raw),'candidateSha256':sha(output.read_bytes()),'gameAndDexUnchanged':True,
  'multiplayerBridgeUnchanged':True,'oldTransportSha256':TRANSPORT_SHA,'newBootSha256':sha(patched),
  'duplicateRecoveryGuardFixed':True,'drawsSubmitted':0,'journalDiscarded':False,'signed':False,'installed':False}
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__)
 for key in ('source','transport','output'):p.add_argument('--'+key,type=Path,required=True)
 p.add_argument('--expected-source-sha',default=SOURCE_SHA)
 a=p.parse_args();report=prepare(a.source,a.transport,a.output,a.expected_source_sha)
 a.output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
 print(json.dumps(report,indent=2))
