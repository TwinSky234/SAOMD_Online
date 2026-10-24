"""Stage pre-native/registration hooks in pinned V95 base; never install.

Preserves the installed v0.4 identity implementation. Decodes the pinned base
and accepts a D8-built support DEX; replaces only classes.dex and
adds classes5.dex. Activation requires the separate guarded native candidate.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import struct
import zipfile
import zlib
from p44869_multiplayer_gate import is_signature

BASE_SHA='65fff035038a0aa3b0032e6b3452be5e7a1d56a7f63a88a32f53c7858933c5f9'
CLASS='Lorg/cocos2dx/lib/SaomdOriginalFirstLogin;'


def support_classes(raw):
    if (len(raw)<112 or not raw.startswith(b'dex\n') or
        struct.unpack_from('<I',raw,32)[0]!=len(raw) or
        hashlib.sha1(raw[32:]).digest()!=raw[12:32] or
        zlib.adler32(raw[12:])!=struct.unpack_from('<I',raw,8)[0]):
        raise ValueError('invalid support DEX identity')
    def word(at):return struct.unpack_from('<I',raw,at)[0]
    def string(index):
        at=word(word(60)+index*4)
        while raw[at]&128:at+=1
        at+=1
        return raw[at:raw.index(0,at)].decode('ascii')
    names={string(word(word(68)+word(word(100)+i*32)*4)) for i in range(word(96))}
    expected={'Lorg/cocos2dx/lib/'+name+';' for name in
              ['SaomdFirstLoginLedger','SaomdFirstLoginLedger$Store','SaomdOriginalFirstLogin','SaomdOriginalFirstLogin$1','SaomdOriginalFirstLogin$TutorialRequest','SaomdOriginalFirstLogin$TutorialResponse']}
    if names!=expected:raise ValueError('unexpected support DEX classes')
    return sorted(names)


def patch_method(text, signature, edit):
    pattern=r'(?m)^\.method '+re.escape(signature)+r'\r?\n[\s\S]*?^\.end method'
    matches=list(re.finditer(pattern,text))
    if len(matches)!=1:
        raise ValueError('unexpected method definition: '+signature)
    match=matches[0];body=match.group()
    if CLASS in body:
        raise ValueError('startup hooks already present')
    return text[:match.start()]+edit(body)+text[match.end():]


def once(body, anchor, addition, before=True):
    if body.count(anchor)!=1:
        raise ValueError('unexpected hook anchor')
    return body.replace(anchor, addition+anchor if before else anchor+addition,1)


def hooks(activity,identity):
    def loader(body):
        if body.count('Ljava/lang/System;->loadLibrary(Ljava/lang/String;)V')!=1:
            raise ValueError('unexpected native loader')
        anchor='    :try_start_0'
        return once(body,anchor,'    invoke-static {p0}, '+CLASS+'->beforeNativeLoad(Landroid/content/Context;)V\n\n')
    activity=patch_method(activity,'public onLoadNativeLibraries()V',loader)
    def credential(body):
        anchor='    const-string v7, "v0.4 installation-credential-created"'
        return once(body,anchor,'    invoke-static {v5}, '+CLASS+'->credentialWritten(Ljava/lang/String;)V\n\n')
    identity=patch_method(identity,'private static credential(Landroid/content/Context;)Ljava/lang/String;',credential)
    def registered(body):
        invoke='    invoke-static {p1, v6}, '+CLASS+'->registeredFromResponse(Ljava/lang/String;Lorg/json/JSONObject;)V\n\n'
        body=once(body,'    const-string v5, "v0.4 enrollment-confirmed-existing"',invoke)
        body=once(body,'    :cond_2\n',invoke,before=False)
        return once(body,'    goto/16 :goto_0\n',
            '    invoke-static {v3}, '+CLASS+'->registrationFailed(Ljava/net/HttpURLConnection;)V\n\n')
    identity=patch_method(identity,'private static serverRegister(Landroid/content/Context;Ljava/lang/String;)V',registered)
    return activity,identity


def update_support(base,support_dex,output):
    if hashlib.sha256(base.read_bytes()).hexdigest()!='bc4c1a361604e0019371a302d77632438aa2f2982857bcd185446a4725c2dfa0':
        raise ValueError('wrong V106 observer base')
    if output.exists():raise FileExistsError(output)
    support=support_dex.read_bytes();classes=support_classes(support)
    with zipfile.ZipFile(base) as before,zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED) as after:
        if 'classes5.dex' not in before.namelist():raise ValueError('support slot absent')
        for info in before.infolist():
            if not is_signature(info.filename):after.writestr(info,support if info.filename=='classes5.dex' else before.read(info))
    with zipfile.ZipFile(base) as before,zipfile.ZipFile(output) as after:
        changed=[n for n in before.namelist() if not is_signature(n) and before.read(n)!=after.read(n)]
        if changed!=['classes5.dex'] or after.testzip():raise ValueError('unexpected base changes')
    report={'scope':'isolated-tutorial-scout-support','changed_entries':changed,'support_classes':classes,'candidate_sha256':hashlib.sha256(output.read_bytes()).hexdigest()}
    output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n');return report


def build(base,support_dex,apktool,output):
    if hashlib.sha256(base.read_bytes()).hexdigest()!=BASE_SHA:
        raise ValueError('not the pinned V95 5595 base')
    if output.exists() or output.with_suffix('.json').exists():
        raise FileExistsError('candidate exists')
    support=support_dex.read_bytes();classes=support_classes(support)
    # Decode the pinned input here; never trust an older mutable decoded tree.
    decoded=output.with_suffix('.decoded')
    if decoded.exists():raise FileExistsError('candidate decoded tree exists')
    output.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(['java','-jar',str(apktool),'d','-r','--no-assets','-o',str(decoded),str(base)],check=True)
    relative=Path('smali/org/cocos2dx/lib')
    paths=[decoded/relative/(name+'.smali') for name in ['Cocos2dxActivity','SaomdStandaloneIdentity']]
    original=[p.read_text(encoding='utf-8') for p in paths]
    patched=hooks(*original)
    for path,value in zip(paths,patched):path.write_text(value,encoding='utf-8')
    output.parent.mkdir(parents=True,exist_ok=True)
    rebuilt=output.with_suffix('.rebuilt.apk')
    subprocess.run(['java','-jar',str(apktool),'b',str(decoded),'-o',str(rebuilt)],check=True)
    with zipfile.ZipFile(rebuilt) as built: dex=built.read('classes.dex')
    with zipfile.ZipFile(base) as before,zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED) as after:
        if 'classes5.dex' in before.namelist():raise ValueError('occupied support dex slot')
        for info in before.infolist():
            if is_signature(info.filename):continue
            after.writestr(info,dex if info.filename=='classes.dex' else before.read(info))
        after.writestr('classes5.dex',support)
    with zipfile.ZipFile(base) as before,zipfile.ZipFile(output) as after:
        changed=[n for n in before.namelist() if not is_signature(n) and before.read(n)!=after.read(n)]
        if changed!=['classes.dex'] or after.testzip():
            raise ValueError('candidate changed unexpected base entries')
    report=dict(scope='original-first-login-observer-candidate',base_sha256=BASE_SHA,
        candidate_sha256=hashlib.sha256(output.read_bytes()).hexdigest(),changed_entries=changed,
        support_dex_sha256=hashlib.sha256(support).hexdigest(),support_classes=classes,
        added_entries=['classes5.dex'],native_startup_activation=False,
        native_libraries_changed=False,installed_clients_changed=False,account_state_changed=False,
        source_hooks=[dict(file=p.name,before=hashlib.sha256(a.encode()).hexdigest(),
                          after=hashlib.sha256(b.encode()).hexdigest()) for p,a,b in zip(paths,original,patched)])
    output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    return report


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ['base','support-dex','apktool','output']:
        parser.add_argument('--'+name,type=Path,required=True)
    a=parser.parse_args();print(json.dumps(build(a.base,a.support_dex,a.apktool,a.output),indent=2))
