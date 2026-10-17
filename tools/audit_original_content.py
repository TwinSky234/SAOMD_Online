"""Inventory exact original download bytes available locally; never fetch old hosts.

Reads ZIP entries as streams. Matching a filename is insufficient: both the
original declared size and MD5 must match. SHA-256 records a modern content ID.
Does not extract files, publish a release, replace assets, or contact Android.
"""
import argparse,hashlib,json,re,zipfile
from collections import Counter
from contextlib import ExitStack
from pathlib import Path

ORIGINAL_SHA='604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8'

def safe_path(value):
 if not isinstance(value,str) or not value or len(value)>300 or '\\' in value or ':' in value or value.startswith('/'):
  raise ValueError('Unsafe original asset path')
 if any(part in ('','.','..') for part in value.split('/')):raise ValueError('Unsafe original asset path')
 return value

def validate_manifest(manifest):
 assets=manifest.get('assets')
 if not isinstance(assets,dict) or not 1<=len(assets)<=100000:raise ValueError('Invalid original asset count')
 for name,row in assets.items():
  safe_path(name)
  if not isinstance(row,dict) or type(row.get('size')) is not int or not 0<row['size']<=256*1024*1024:
   raise ValueError('Invalid original asset size')
  if not isinstance(row.get('md5'),str) or not re.fullmatch('[0-9a-f]{32}',row['md5']):
   raise ValueError('Invalid original digest')
 return assets

def file_sha(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()

def verify_entry(archive,entry,row):
 if entry.file_size!=row['size']:return None
 md5=hashlib.md5();sha=hashlib.sha256();size=0
 with archive.open(entry) as stream:
  while chunk:=stream.read(1024*1024):
   size+=len(chunk)
   if size>row['size']:raise ValueError('Entry exceeds original size')
   md5.update(chunk);sha.update(chunk)
 if size!=row['size'] or md5.hexdigest()!=row['md5']:return None
 return sha.hexdigest()

def audit(original,supplements):
 if file_sha(original)!=ORIGINAL_SHA:raise ValueError('Original APK fingerprint mismatch')
 with ExitStack() as stack:
  paths=[original,*supplements];archives=[];sources=[]
  for path in paths:
   archive=stack.enter_context(zipfile.ZipFile(path))
   if len(archive.namelist())!=len(set(archive.namelist())):raise ValueError('Duplicate ZIP entries')
   archives.append(archive);sources.append({'name':path.name,'sha256':file_sha(path),'bytes':path.stat().st_size})
  manifest_raw=archives[0].read('assets/en/project.manifest')
  manifest=json.loads(manifest_raw);assets=validate_manifest(manifest)
  indexes=[{i.filename:i for i in z.infolist()} for z in archives]
  rows=[];counts=Counter();categories=Counter()
  for name,rule in assets.items():
   matched=None;present=False
   for k,(z,index) in enumerate(zip(archives,indexes)):
    for entry_name in ('assets/en/'+name,'assets/'+name):
     entry=index.get(entry_name)
     if entry is None:continue
     present=True
     digest=verify_entry(z,entry,rule)
     if digest:
      matched={'source':k,'entry':entry_name,'sha256':digest};break
    if matched:break
   status='verified' if matched else 'different-bytes' if present else 'missing'
   counts[status]+=1
   if not matched:categories[str(rule.get('category','unknown'))]+=1
   rows.append({'path':name,'size_bytes':rule['size'],'md5':rule['md5'],
    'category':rule.get('category'),'subCategory':rule.get('subCategory'),
    'status':status,**(matched or {})})
  return {'scope':'saomd240-local-original-download-availability','sources':sources,
   'manifest_sha256':hashlib.sha256(manifest_raw).hexdigest(),
   'records':len(rows),'declared_bytes':sum(r['size_bytes'] for r in rows),
   'counts':dict(counts),'unavailable_by_category':dict(categories),
   'complete':counts['verified']==len(rows),'network_requests':0,'published':False,
   'note':'Archive packages and individual files can overlap; declared bytes are not unique installed bytes.',
   'assets':rows}

if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument('--original',type=Path,required=True)
 p.add_argument('--supplement',type=Path,action='append',default=[])
 p.add_argument('--output',type=Path,required=True)
 a=p.parse_args();result=audit(a.original,a.supplement)
 a.output.parent.mkdir(parents=True,exist_ok=True)
 with a.output.open('x',encoding='utf-8') as out:json.dump(result,out,indent=2,ensure_ascii=False);out.write('\n')
 print(json.dumps({k:v for k,v in result.items() if k!='assets'},indent=2))
