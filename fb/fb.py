#!/usr/bin/env python3

from struct import unpack, pack

import json
import os.path
import xxtea


KEY = bytes([70, 209, 70, 121, 194, 125, 158, 246, 16, 110, 87, 22, 244, 23, 132, 100])

simpletypes = {
    "uint8": ("B", 1),
    "uint16": ("H", 2),
    "uint32": ("I", 4),
    "int8": ("b", 1),
    "int16": ("h", 2),
    "int32": ("i", 4),
    "float": ("f", 4),
}


def tohex(s):
    res = ""
    i = 0
    for c in s:
        if i > 0 and i % 4 == 0:
            res += " "
        i += 1
        res += "%02x" % c
    return res


def string_reader(data, pos):
    off = data.get(pos, "uint32")
    return data.getString(pos + off)


def array_reader(data, pos, tp):
    off = data.get(pos, "uint32")
    return Array(data, pos + off, tp)


def table_reader(data, pos, tp):
    off = data.get(pos, "uint32")
    return Table(data, pos + off, tp)


def struct_reader(data, pos, tp):
    return Struct(data, pos, tp)


def unkn_reader(data, pos):
    off = data.get(pos, "uint32")
    x = pos + off
    v = data.get(x, "int32")
    return ("#unknown", off, v, x - v)


class Schema(object):
    def __init__(self):
        self.types = []
        self.roottype = "root"

    def getTypeInfo(self, name):
        for tp in self.types:
            if tp["name"] == name:
                return tp

    def isRefType(self, name):
        if isinstance(name, list):
            return True

        if name == "string":
            return True

        tpinfo = self.getTypeInfo(name)
        if tpinfo and tpinfo["type"] == "table":
            return True

    def getItemSize(self, name):
        if name is None:
            return 4

        if isinstance(name, list):
            return 4

        if name in simpletypes:
            return simpletypes[name][1]

        if name == "string":
            return 4

        tpinfo = self.getTypeInfo(name)
        if tpinfo:
            if tpinfo["type"] == "table":
                return 4
            if tpinfo["type"] == "struct":
                res = 0
                for f in tpinfo["fields"]:
                    res += self.getItemSize(f["type"])
                return res


class Data(object):
    def __init__(self, data, string_mode="utf8", schema=None):
        self.string_mode = string_mode
        self.schema = schema if schema else Schema()
        self._data = data
        self._vtables = {}

    def getLen(self):
        return len(self._data)

    def getBytes(self, pos, size):
        return self._data[pos : pos + size]

    def get(self, pos, tp):
        conv, size = simpletypes[tp]
        return unpack(conv, self.getBytes(pos, size))[0]

    def getString(self, pos):
        size = self.get(pos, "uint32")
        s = self.getBytes(pos + 4, size)
        if self.string_mode == "utf8":
            return s.decode("utf8")
        if self.string_mode == "hex":
            return tohex(s)
        if self.string_mode == "xxtea":
            res = xxtea.decrypt(s, KEY, False)
            (l,) = unpack("I", res[-4:])  # noqa: E741
            res = res[: l - 1].decode("utf8")
            return res
        return s

    def getVTable(self, pos):
        if pos not in self._vtables:
            self._vtables[pos] = VTable(self, pos)
        return self._vtables[pos]

    def getReader(self, tp):
        if tp is None:
            return unkn_reader

        if isinstance(tp, list):
            return lambda data, pos: array_reader(data, pos, tp[0])

        if tp == "string":
            return string_reader

        if tp in simpletypes:
            return lambda data, pos: data.get(pos, tp)

        tpinfo = self.schema.getTypeInfo(tp)
        if tpinfo:
            if tpinfo["type"] == "table":
                return lambda data, pos: table_reader(data, pos, tp)
            if tpinfo["type"] == "struct":
                return lambda data, pos: struct_reader(data, pos, tp)
            # if tpinfo["type"] == "enum":
            #     return lambda data, pos: enum_reader(data, pos, tp)

        if isinstance(tp, str):
            return lambda data, pos: table_reader(data, pos, tp)

    def getRoot(self):
        off = self.get(0, "uint32")
        return Table(self, off, self.schema.roottype)


class VTable(object):
    def __init__(self, data, pos):
        vt_len = data.get(pos, "uint16")
        self.data_len = data.get(pos + 2, "uint16")
        self.fields = []
        for i in range(4, vt_len, 2):
            self.fields.append(data.get(pos + i, "uint16"))


class Table(object):
    def __init__(self, data, pos, tp=None):
        self.data = data
        self.pos = pos
        self.tp = tp
        self._typeinfo = None
        self.vtable = self.data.getVTable(pos - self.data.get(pos, "int32"))

    def getTypeInfo(self):
        if self._typeinfo is None:
            self._typeinfo = self.data.schema.getTypeInfo(self.tp)

        return self._typeinfo

    def iterFields(self):
        ti = self.getTypeInfo()
        flds = ti["fields"]
        i = 0
        # print(self.tp, self.vtable.fields)
        while i < len(flds):
            if i < len(self.vtable.fields):
                off = self.vtable.fields[i]
                if off:
                    # print(self.tp, flds[i]['name'])
                    yield flds[i]["name"]
            i += 1

    def __contains__(self, name):
        for f in self.iterFields():
            if f == name:
                return True

    def __getitem__(self, name):
        ti = self.getTypeInfo()
        i = 0
        flds = ti["fields"]
        n = len(flds)
        while i < n:
            fld = flds[i]
            if fld["name"] == name:
                break
            i += 1

        if i == n:
            return

        if i >= len(self.vtable.fields):
            return

        off = self.vtable.fields[i]
        if not off:
            return
        fldtype = fld["type"]
        if "type_prefix" in fld:
            fldtype = self[fld["type_prefix"]] + fldtype
        r = self.data.getReader(fldtype)
        return r(self.data, self.pos + off)

    def __getattr__(self, name):
        return self[name]


class Struct(object):
    def __init__(self, data, pos, tp):
        self.data = data
        self.pos = pos
        self.tp = tp
        self._typeinfo = None

    def getTypeInfo(self):
        if self._typeinfo is None:
            self._typeinfo = self.data.schema.getTypeInfo(self.tp)

        return self._typeinfo

    def iterFields(self):
        ti = self.getTypeInfo()
        flds = ti["fields"]
        for f in flds:
            yield f["name"]

    def __getitem__(self, name):
        ti = self.getTypeInfo()
        flds = ti["fields"]
        i = 0
        off = 0
        while i < len(flds):
            f = flds[i]
            if f["name"] == name:
                break

            n = self.data.schema.getItemSize(f["type"])
            off += n
            i += 1

        if i == len(flds):
            return

        r = self.data.getReader(f["type"])
        return r(self.data, self.pos + off)

    def __getattr__(self, name):
        return self[name]


class Array(object):
    def __init__(self, data, pos, tp):
        self.data = data
        self.pos = pos
        self.tp = tp

    def __len__(self):
        r = self.data.get(self.pos, "uint32")
        return r

    def __getitem__(self, idx):
        if idx < 0:
            idx += len(self)
        if idx < 0 or idx >= len(self):
            raise IndexError("Index out of range")

        itsz = self.data.schema.getItemSize(self.tp)
        rdr = self.data.getReader(self.tp)
        return rdr(self.data, self.pos + 4 + idx * itsz)

    def __iter__(self):
        for i in range(len(self)):
            yield self[i]


class Builder(object):
    def __init__(self, schema, string_mode="utf8"):
        self._schema = schema
        self._data = []
        self._vtables = {}
        self._len = 0
        self._string_mode = string_mode

    def getData(self):
        return b"".join(reversed(self._data))

    def alignTo(self, n, ext=0):
        k = n - (self._len + ext) % n
        k %= n
        if k:
            self._data.append(b"\x00" * k)
            self._len += k
        return self._len

    def writeSimple(self, tp, v):
        fmt, size = simpletypes[tp]
        self.alignTo(size)
        self._data.append(pack(fmt, v))
        self._len += size
        return self._len

    def writeString(self, val):
        if self._string_mode == "hex":
            b = bytes.fromhex(val.replace(" ", ""))
        elif self._string_mode == "utf8":
            b = val.encode("utf8")
        elif self._string_mode == "xxtea":
            b = val.encode("utf8")
            b += b"\x00"
            n = len(b)
            b += b"\x00" * ((4 - n % 4) % 4)
            b += pack("I", n)
            b = xxtea.encrypt(b, KEY, False)
        else:
            b = val
        n = len(b)
        self.alignTo(4, n + 1)
        b = pack("I", n) + b + b"\x00"
        self._data.append(b)
        self._len += len(b)
        return self._len

    def writeOffset(self, offset):
        p = self.alignTo(4)
        return self.writeSimple("uint32", p - offset + 4)

    def writeArray(self, data, eltp):
        if self._schema.isRefType(eltp):
            refs = []
            for d in data:
                refs.append(self.writeObject(d, eltp))
            for off in reversed(refs):
                self.writeOffset(off)
            return self.writeSimple("uint32", len(refs))

        elsize = self._schema.getItemSize(eltp)
        n = len(data)
        self.alignTo(4, n * elsize)
        for d in reversed(data):
            self.writeObject(d, eltp)
        return self.writeSimple("uint32", len(data))

    def writeStruct(self, data, tp):
        ti = self._schema.getTypeInfo(tp)
        flds = ti["fields"]
        dt = b""

        for f in flds:
            fn = f["name"]
            ft = f["type"]
            if ft not in simpletypes:
                raise Exception(f'Type "{ft}" is not supported in struct')

            fmt, siz = simpletypes[ft]
            while len(dt) % siz != 0:
                dt += b"\x00"
            dt += pack(fmt, data[fn])

        n = len(dt)
        if n > 4:
            n = 4
        self.alignTo(n, len(dt))
        self._data.append(dt)
        self._len += len(dt)
        return self._len

    def writeTable(self, data, tp):
        ti = self._schema.getTypeInfo(tp)
        flds = ti["fields"]

        def getFldIdx(fn):
            i = 0
            while i < len(flds):
                if flds[i]["name"] == fn:
                    return i
                i += 1

        def getType(fn):
            for f in flds:
                if f["name"] == fn:
                    fldtype = f["type"]
                    if "type_prefix" in f:
                        fldtype = data[f["type_prefix"]] + fldtype
                    return fldtype

        def isStructType(ft):
            tpinfo = self._schema.getTypeInfo(ft)
            return tpinfo is not None and tpinfo["type"] == "struct"

        def zeroStruct(ft):
            return {sf["name"]: 0 for sf in self._schema.getTypeInfo(ft)["fields"]}

        offsets = {}
        flds1 = []
        flds2 = []
        flds4 = []
        for f in flds:
            fn = f["name"]
            ft = f["type"]
            if fn not in data:
                if isStructType(ft):
                    n = self._schema.getItemSize(ft)
                    if n == 1:
                        flds1.append(fn)
                    elif n == 2:
                        flds2.append(fn)
                    else:
                        flds4.append(fn)
                continue
            ft = getType(fn)
            n = self._schema.getItemSize(ft)
            if n == 1:
                flds1.append(fn)
            elif n == 2:
                flds2.append(fn)
            else:
                flds4.append(fn)

            if not self._schema.isRefType(ft):
                continue

            offsets[fn] = self.writeObject(data[fn], ft)

        idxes = []
        end = self._len
        idxes.append((-1, end))
        for fn in reversed(flds4):
            fld_def = flds[getFldIdx(fn)]
            ft = getType(fn) if fn in data else fld_def["type"]
            fidx = getFldIdx(fn)
            if fn not in data:
                if isStructType(ft):
                    x = self.writeObject(zeroStruct(ft), ft)
                    idxes.append((fidx, x))
                continue
            if self._schema.isRefType(ft):
                x = self.writeOffset(offsets[fn])
                idxes.append((fidx, x))
                continue
            x = self.writeObject(data[fn], ft)
            idxes.append((fidx, x))

        for fn in reversed(flds2):
            fld_def = flds[getFldIdx(fn)]
            ft = getType(fn) if fn in data else fld_def["type"]
            fidx = getFldIdx(fn)
            if fn not in data:
                if isStructType(ft):
                    x = self.writeObject(zeroStruct(ft), ft)
                    idxes.append((fidx, x))
                continue
            x = self.writeObject(data[fn], ft)
            idxes.append((fidx, x))

        for fn in reversed(flds1):
            fld_def = flds[getFldIdx(fn)]
            ft = getType(fn) if fn in data else fld_def["type"]
            fidx = getFldIdx(fn)
            if fn not in data:
                if isStructType(ft):
                    x = self.writeObject(zeroStruct(ft), ft)
                    idxes.append((fidx, x))
                continue
            x = self.writeObject(data[fn], ft)
            idxes.append((fidx, x))

        idxes.sort()
        xxoff = self.alignTo(4)
        vtbl = b""
        npos = -1
        for pos, off in idxes:
            while npos < pos:
                vtbl += pack("H", 0)
                npos += 1
            vtbl += pack("H", xxoff - off + 4)
            npos += 1
        #    while npos < len(flds):
        #      vtbl += pack('H', 0)
        #      npos += 1

        vtbl = pack("H", len(vtbl) + 2) + vtbl
        if vtbl in self._vtables:
            off = self._vtables[vtbl] - xxoff - 4
        else:
            off = len(vtbl)
        res = self.writeSimple("int32", off)
        if off > 0:
            self._data.append(vtbl)
            self._len += len(vtbl)
            self._vtables[vtbl] = self._len

        return res

    def writeObject(self, data, tp):
        if isinstance(tp, list):
            return self.writeArray(data, tp[0])

        if tp == "string":
            return self.writeString(data)

        if tp in simpletypes:
            return self.writeSimple(tp, data)

        tpinfo = self._schema.getTypeInfo(tp)
        if tpinfo:
            if tpinfo["type"] == "struct":
                return self.writeStruct(data, tp)
            if tpinfo["type"] == "table":
                return self.writeTable(data, tp)


def loadSchema(fname):
    res = Schema()
    if os.path.exists(fname):
        with open(fname, "r", encoding="utf8") as f:
            d = json.load(f)
        res.types = d["types"]
        res.roottype = d["roottype"]
    return res


def tojson(o):
    if isinstance(o, tuple):
        return o
    if o is None or isinstance(o, (str, int, float)):
        return o

    if isinstance(o, Array):
        res = []
        for it in o:
            res.append(tojson(it))
        return res

    if isinstance(o, (Table, Struct)):
        res = {}
        for f in o.iterFields():
            res[f] = tojson(getattr(o, f))
        return res


def get_schema(args, fname):
    if args.schema:
        schema_file = args.schema
    else:
        schema_file = os.path.basename(fname)
        schema_file = os.path.splitext(schema_file)[0] + ".schema"
        schema_file = os.path.join(os.path.abspath(os.path.dirname(__file__)), "schema", schema_file)

    return loadSchema(schema_file)


def get_dstfile(args, fname, ext):
    outname = args.dst_file
    if outname is None:
        outname = os.path.splitext(fname)[0] + ext
        if args.out_dir:
            outname = os.path.basename(outname)
    if args.out_dir:
        outname = os.path.join(args.out_dir, outname)

    return outname


def convert_to_json(args):
    for fname in args.FILE:
        schema = get_schema(args, fname)
        with open(fname, mode="rb") as f:
            data = Data(f.read(), args.mode, schema=schema)
        jsondata = json.dumps(tojson(data.getRoot()), indent=2, ensure_ascii=False)
        outname = get_dstfile(args, fname, ".json")
        with open(outname, "w", encoding="utf8") as f_out:
            f_out.write(jsondata)


def convert_to_fb(args):
    for fname in args.FILE:
        schema = get_schema(args, fname)
        with open(fname, mode="r", encoding="utf8") as f:
            data = json.loads(f.read())
        b = Builder(schema, args.mode)
        o = b.writeObject(data, schema.roottype)
        b.writeOffset(o)
        outname = get_dstfile(args, fname, ".bin")
        with open(outname, "wb") as f:
            f.write(b.getData())


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="Converts flatbuffers to/from json")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("-u", "--utf8", dest="mode", action="store_const", const="utf8", default="xxtea")
    group.add_argument("-x", "--hex", dest="mode", action="store_const", const="hex", default="xxtea")
    parser.add_argument("-O", "--out-dir")
    parser.add_argument("-j", "--to-json", dest="operation", action="store_const", const=convert_to_json, default=convert_to_fb, help="Converts flat buffer to json")
    parser.add_argument("-s", "--schema")
    parser.add_argument("FILE", nargs="+")
    parser.add_argument("-o", "--outfile", dest="dst_file")
    args = parser.parse_args()
    if len(args.FILE) > 1 and args.dst_file:
        parser.error("OUTFILE is not allowed with multiple FILE")
    args.operation(args)
