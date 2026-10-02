#!/usr/bin/env python3
"""Read-only build555 updater/string xref reconnaissance.

Input is the currently installed ARM64 split APK copied by the PowerShell wrapper.
This tool never writes to Android, backend, wallet, ownership, or the APK.
"""
from __future__ import annotations
import argparse, json, struct, zipfile, hashlib
from pathlib import Path

TERMS = [
    b"Updating", b"Initializing", b"Download", b"download",
    b"asset_hash", b"manifest_master", b"tips_download",
    b"manifest", b"asset", b"version"
]

def u32(data, off):
    return struct.unpack_from("<I", data, off)[0]

def sx(value, bits):
    sign=1 << (bits-1)
    return (value ^ sign)-sign

def parse_elf_loads(data):
    if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        raise SystemExit("Expected little-endian ELF64")
    phoff=struct.unpack_from("<Q",data,0x20)[0]
    phentsz=struct.unpack_from("<H",data,0x36)[0]
    phnum=struct.unpack_from("<H",data,0x38)[0]
    loads=[]
    for i in range(phnum):
        o=phoff+i*phentsz
        p_type,p_flags=struct.unpack_from("<II",data,o)
        if p_type != 1: continue
        p_offset,p_vaddr,p_paddr,p_filesz,p_memsz,p_align=struct.unpack_from("<QQQQQQ",data,o+8)
        loads.append(dict(offset=p_offset,vaddr=p_vaddr,filesz=p_filesz,memsz=p_memsz,flags=p_flags,align=p_align))
    return loads

def off_to_va(loads, off):
    for s in loads:
        if s["offset"] <= off < s["offset"]+s["filesz"]:
            return s["vaddr"]+(off-s["offset"])
    return None

def va_to_off(loads, va):
    for s in loads:
        if s["vaddr"] <= va < s["vaddr"]+s["filesz"]:
            return s["offset"]+(va-s["vaddr"])
    return None

def executable_ranges(loads):
    return [(s["offset"],s["offset"]+s["filesz"],s["vaddr"]) for s in loads if s["flags"] & 1]

def decode_adrp(insn, pc):
    if insn & 0x9F000000 != 0x90000000:
        return None
    immlo=(insn>>29)&3
    immhi=(insn>>5)&0x7ffff
    imm=sx((immhi<<2)|immlo,21)<<12
    return (pc & ~0xfff)+imm, insn & 31

def decode_add_imm(insn):
    # ADD (immediate), 32/64-bit, S=0/op=0.
    if insn & 0x7F000000 != 0x11000000:
        return None
    rd=insn&31
    rn=(insn>>5)&31
    imm12=(insn>>10)&0xfff
    shift=(insn>>22)&1
    return rn,rd,imm12<<(12 if shift else 0)

def find_adrp_add_refs(data, loads, target_va):
    refs=[]
    for start,end,base_va in executable_ranges(loads):
        lim=end-8
        for off in range(start,lim,4):
            a=u32(data,off)
            pc=base_va+(off-start)
            dec=decode_adrp(a,pc)
            if not dec: continue
            page,reg=dec
            # Compiler can insert one instruction between ADRP and ADD.
            for delta in (4,8,12):
                if off+delta+4>end: continue
                b=u32(data,off+delta)
                add=decode_add_imm(b)
                if not add: continue
                rn,rd,imm=add
                if rn != reg: continue
                addr=page+imm
                if addr == target_va:
                    refs.append(dict(rva=pc,add_rva=pc+delta,register=reg))
    return refs

def find_ascii(data, needle):
    out=[]; pos=0
    while True:
        pos=data.find(needle,pos)
        if pos<0: return out
        out.append(pos); pos+=1

def window_words(data, loads, rva, before=8, after=16):
    off=va_to_off(loads,rva)
    if off is None: return []
    start=max(0,off-before*4); end=min(len(data),off+after*4)
    base=off_to_va(loads,start)
    rows=[]
    for o in range(start,end-(end-start)%4,4):
        rows.append({"rva":hex(base+(o-start)),"word":f"{u32(data,o):08x}"})
    return rows

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("apk",type=Path)
    ap.add_argument("--output",type=Path,required=True)
    args=ap.parse_args()
    with zipfile.ZipFile(args.apk) as z:
        name="lib/arm64-v8a/libcocos2dcpp.so"
        if name not in z.namelist():
            raise SystemExit("ARM64 split does not contain "+name)
        elf=z.read(name)
    loads=parse_elf_loads(elf)
    findings=[]
    seen=set()
    for term in TERMS:
        for off in find_ascii(elf,term):
            va=off_to_va(loads,off)
            if va is None: continue
            key=(term.decode("ascii","replace"),va)
            if key in seen: continue
            seen.add(key)
            refs=find_adrp_add_refs(elf,loads,va)
            findings.append({
                "term":term.decode("ascii","replace"),
                "file_offset":hex(off),"rva":hex(va),
                "adrp_add_refs":[{**r,"window":window_words(elf,loads,r["rva"])} for r in refs]
            })
    report={
        "scope":"P4.23-read-only-installed-arm64-update-stage-static-trace",
        "apk_sha256":hashlib.sha256(args.apk.read_bytes()).hexdigest(),
        "libcocos2dcpp_sha256":hashlib.sha256(elf).hexdigest(),
        "libcocos2dcpp_bytes":len(elf),
        "load_segments":loads,
        "terms":findings
    }
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print("PASS: read-only static updater trace created")
    print("libcocos2dcpp bytes:",len(elf))
    print("string hits:",len(findings))
    for row in findings:
        if row["term"] in ("Updating","Initializing","asset_hash","manifest_master","tips_download"):
            print(row["term"],row["rva"],"refs",len(row["adrp_add_refs"]))
    print("Saved:",args.output)

if __name__=="__main__":
    main()
