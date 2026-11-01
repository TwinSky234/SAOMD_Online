"""Audit original startup UI and stage only missing, hash-pinned resource files.

Never edits the input IPA or game/account save data. Game assets stay local;
only the audit report belongs in Git. This is not a complete downloadable release.
"""
import argparse,hashlib,json,plistlib
from pathlib import Path,PurePosixPath
import zipfile

EXECUTABLE='3073798751e1d3e66a7797e3c41318f2f76dc7bab037bec4bcfca6208df89b6d'
def logical(value):
    if not isinstance(value,str) or not value or any(c in value for c in ['\\','%',':','?','#','\0']):raise ValueError('Invalid resource path')
    parts=PurePosixPath(value)
    if parts.is_absolute() or str(parts)!=value or any(x in ['.','..'] for x in parts.parts) or parts.parts[0] not in ['fonts','ui']:
        raise ValueError('Resource path escapes its declared root')
    return value

def prepare(ipa,catalog_path,cache,out):
    catalog=json.loads(catalog_path.read_text());cache=cache.resolve();out=out.resolve()
    assert catalog['scope']=='exact-original-startup-ui-subset' and catalog['schema']==1 and catalog['complete_native_release'] is False
    assert 1<=len(catalog['files'])<=64 and not out.exists(),'Use a new overlay directory'
    rows=[];pending=[];seen=set()
    with zipfile.ZipFile(ipa) as archive:
        metadata=plistlib.loads(archive.read('Payload/QAGL.app/Info.plist'))
        assert metadata['CFBundleIdentifier']=='jp.co.bandainamcoent.BNEI0292' and str(metadata['CFBundleVersion'])=='609'
        assert hashlib.sha256(archive.read('Payload/QAGL.app/QAGL')).hexdigest()==EXECUTABLE
        names=set(archive.namelist())
        for spec in catalog['files']:
            name=logical(spec['logical_path']);assert name not in seen;seen.add(name)
            digest=spec['sha256'];size=spec['byte_size'];assert isinstance(size,int) and 0<size<=8388608
            assert len(digest)==64 and all(c in '0123456789abcdef' for c in digest)
            entry='Payload/QAGL.app/en/'+name
            if entry in names:
                data=archive.read(entry);assert len(data)==size and hashlib.sha256(data).hexdigest()==digest,'Preserve differing native iOS resources: '+name
                state='bundled-identical'
            else:
                source=(cache/name).resolve();assert source.is_relative_to(cache)
                data=source.read_bytes();assert len(data)==size and hashlib.sha256(data).hexdigest()==digest,'Recovered resource identity mismatch'
                pending.append((entry,data));state='recovered-overlay'
            rows.append(dict(logical_path=name,sha256=digest,byte_size=size,state=state))
    # Validate everything BEFORE creating an output directory or copying assets.
    out.mkdir(parents=True,exist_ok=False)
    for entry,data in pending:
        target=out/entry;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
    report=dict(scope='ios609-original-startup-ui-overlay',native_build=609,original_executable_sha256=EXECUTABLE,
      complete_native_release=False,input_ipa_modified=False,accounts_or_formations_modified=False,physical_device_validated=False,
      bundled_identical=len(rows)-len(pending),recovered_files=len(pending),recovered_bytes=sum(len(b) for _,b in pending),resources=rows)
    (out/'resource-manifest.json').write_text(json.dumps(report,indent=2)+'\n')
    return report

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('ipa',type=Path);p.add_argument('catalog',type=Path);p.add_argument('cache',type=Path);p.add_argument('output',type=Path);p.add_argument('--report',type=Path)
    a=p.parse_args();report=prepare(a.ipa,a.catalog,a.cache,a.output)
    if a.report:a.report.write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:report[k] for k in ['bundled_identical','recovered_files','recovered_bytes','input_ipa_modified','accounts_or_formations_modified']}))
