"""Strict one-class ART gateway DEX contract for M8's one-time BASE append.

The user's pinned signed original BASE remains PRIVATE and unchanged in GitHub.
Only this new FIRST-PARTY gateway may occupy classes2.dex. Source-only tools;
never sign, install, call ADB or send paid Supabase requests.
"""
import hashlib
import re
import struct
import zlib

EXPECTED_CLASS="Lorg/cocos2dx/lib/SaomdStandaloneScoutGateway;"
EXPECTED_WORKER="Lorg/cocos2dx/lib/SaomdStandaloneScoutGateway$ScoutNetworkTask;"
EXPECTED_PROBE="Lorg/cocos2dx/lib/SaomdStandaloneScoutGateway$OriginalVerifierProbeTask;"
EXPECTED_AUTH_PROOF="Lorg/cocos2dx/lib/SaomdStandaloneScoutGateway$AuthenticatedOwnedProof;"
EXPECTED_CONTENT_SYNC="Lorg/cocos2dx/lib/SaomdStandaloneScoutGateway$ContentSyncTask;"
EXPECTED_STORY_SYNC="Lorg/cocos2dx/lib/SaomdStandaloneScoutGateway$StoryNetworkTask;"
REQUIRED_STORY_SIGNATURES={
    "startStoryProgressSyncFromNative":"()Z",
    "cachedStoryProgressFromNative":"()Ljava/lang/String;",
    "submitStoryClearFromNative":"(JJLjava/lang/String;)Z",
    "submitStoryBattleClearFromNative":"(JJ)Z",
    "submitStoryReadClearFromNative":"(J)Z",
    "retryPendingStoryClearFromNative":"()Z",
    "storyCacheAgeMsFromNative":"()J",
    "awaitStoryProgressFromNative":"(I)Ljava/lang/String;",
}
REQUIRED_METHODS=frozenset({
    "preview", "confirmedDraw", "claimNativeDelivery",
    "acknowledgeVerifiedNativeReadback", "pendingStatus",
    "refreshOriginalV05aVerifier", "existingCredential",
    "existingPublicReceipt","submitAsync","takeAsyncResult",
    "submitAckAsync", "refreshPreviewCacheAsync", "cachedPreview",
    "cachedPreviewAgeMs", "confirmedDrawFromNative",
    "claimNativeDeliveryFromNative",
    "acknowledgeVerifiedNativeReadbackFromNative",
    "cachedOwnedProfileFromNative",
    "awaitCachedPreviewFromNative",
    "restoreCachedOwnedProofEpochFromNative",
    "pendingRecoveryFromNative",
    "acknowledgeRecoveredNativeReadbackFromNative",
    "refreshOriginalVerifierAsyncFromNative",
    "authenticatedOwnedProofEpochFromNative",
    "startContentSyncFromNative","contentSyncStatusFromNative",
    "startStoryProgressSyncFromNative","cachedStoryProgressFromNative",
    "submitStoryClearFromNative","submitStoryBattleClearFromNative",
    "submitStoryReadClearFromNative","retryPendingStoryClearFromNative",
    "storyCacheAgeMsFromNative","awaitStoryProgressFromNative"
})

class GatewayDexError(ValueError):
    pass

def inspect_gateway_dex(data):
    if type(data) is not bytes or not 1024<=len(data)<=2*1024*1024:
        raise GatewayDexError("Bounded, complete new gateway DEX required")
    if not re.fullmatch(rb"dex\n03[5-9]\x00",data[:8]):
        raise GatewayDexError("Unsupported ART dex header")
    u16=lambda pos:struct.unpack_from("<H",data,pos)[0]
    u32=lambda pos:struct.unpack_from("<I",data,pos)[0]
    if u32(0x20)!=len(data) or u32(0x24)!=0x70 or u32(0x28)!=0x12345678:
        raise GatewayDexError("Invalid original ART DEX size/header/endian")
    if hashlib.sha1(data[32:]).digest()!=data[12:32] or (
        zlib.adler32(data[12:])&0xffffffff)!=u32(8):
        raise GatewayDexError("ART DEX embedded SHA1/Adler32 failed")
    def region(start,size,stride):
        if start<0x70 or size<1 or size>50000 or start+size*stride>len(data):
            raise GatewayDexError("Invalid ART table extent")
    strings,so=u32(0x38),u32(0x3c)
    types,to=u32(0x40),u32(0x44)
    protos,po=u32(0x48),u32(0x4c)
    methods,mo=u32(0x58),u32(0x5c)
    classes,co=u32(0x60),u32(0x64)
    for x in [(so,strings,4),(to,types,4),(po,protos,12),
              (mo,methods,8),(co,classes,32)]:
        region(*x)
    def leb(pos):
        result=0
        for shift in range(0,35,7):
            if pos>=len(data):raise GatewayDexError("Truncated LEB128 string")
            b=data[pos];pos+=1;result|=(b&127)<<shift
            if not b&128:return result,pos
        raise GatewayDexError("Invalid LEB128 string")
    def string(index):
        if not 0<=index<strings:raise GatewayDexError("Invalid name string index")
        at=u32(so+index*4)
        if not 0<=at<len(data):raise GatewayDexError("String data pointer outside DEX")
        _,at=leb(at)
        try:return data[at:data.index(0,at)].decode("utf-8")
        except (ValueError,UnicodeDecodeError) as e:raise GatewayDexError("Invalid string data") from e
    typs=[string(u32(to+i*4)) for i in range(types)]
    defs=[]
    for idx in range(classes):
        tidx=u32(co+idx*32)
        if tidx>=len(typs):raise GatewayDexError("Invalid defined ART class type index")
        defs.append(typs[tidx])
    if len(defs)!=6 or set(defs)!={EXPECTED_CLASS,EXPECTED_WORKER,EXPECTED_PROBE,
            EXPECTED_AUTH_PROOF,EXPECTED_CONTENT_SYNC,EXPECTED_STORY_SYNC}:
        raise GatewayDexError("classes2.dex class whitelist mismatch; observed="+repr(sorted(defs)))
    def proto_descriptor(index):
        if not 0<=index<protos:raise GatewayDexError("Invalid method proto index")
        _,return_idx,params_off=struct.unpack_from("<III",data,po+index*12)
        if return_idx>=len(typs):raise GatewayDexError("Invalid method return type")
        params=[]
        if params_off:
            if params_off+4>len(data):raise GatewayDexError("Invalid method parameter list")
            count=u32(params_off)
            if count>64 or params_off+4+count*2>len(data):
                raise GatewayDexError("Invalid method parameter count")
            for i in range(count):
                tidx=u16(params_off+4+i*2)
                if tidx>=len(typs):raise GatewayDexError("Invalid method parameter type")
                params.append(typs[tidx])
        return "("+ "".join(params) +")"+typs[return_idx]

    method_names=set()
    method_signatures={}
    for idx in range(methods):
        owner,proto_idx,name_idx=struct.unpack_from("<HHI",data,mo+idx*8)
        if owner>=len(typs):raise GatewayDexError("Invalid method owner type")
        if typs[owner]==EXPECTED_CLASS:
            name=string(name_idx)
            method_names.add(name)
            method_signatures.setdefault(name,set()).add(proto_descriptor(proto_idx))
    if not REQUIRED_METHODS<=method_names:
        raise GatewayDexError("New gateway DEX missing critical private journal/verified refresh methods")
    for name,descriptor in REQUIRED_STORY_SIGNATURES.items():
        observed=method_signatures.get(name,set())
        if observed!={descriptor}:
            raise GatewayDexError(
                "P4.36 story JNI signature mismatch for "+name+
                "; expected="+descriptor+" observed="+repr(sorted(observed)))
    return {"format":"new-standalone-art-classes2",
        "classDefinitions":defs,
        "methodNames":sorted(method_names),
        "methodSignatures":{k:sorted(v) for k,v in sorted(method_signatures.items())},
        "storyMethodSignatures":dict(REQUIRED_STORY_SIGNATURES),
        "size":len(data),"sha256":hashlib.sha256(data).hexdigest(),
        "originalIdentityRecompiled":False,
        "originalProfileRecompiled":False,"isInstallableApk":False}
