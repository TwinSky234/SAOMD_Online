"""Read the repository's JSON FlatBuffers schemas without generated bindings.

Unknown (null) schema fields are omitted, never guessed. Input is bounded and
validated; unsupported/encrypted data is rejected rather than reported as JSON.
"""
import struct

SCALARS = {'bool':'?', 'int8':'b','uint8':'B','int16':'h','uint16':'H',
           'int32':'i','uint32':'I','int64':'q','uint64':'Q','float':'f','double':'d'}

class DecodeError(ValueError):
    pass

class Decoder:
    def __init__(self, data, schema, string_mode="xxtea"):
        self.data = data
        self.string_mode = string_mode
        self.schema = schema
        self.types = {t['name']: t for t in schema['types']}
        self.budget = 10_000_000
        self.omitted = set()

    def bounds(self, pos, size):
        if pos < 0 or size < 0 or pos + size > len(self.data):
            raise DecodeError(f'Out of bounds: offset={pos}, size={size}, file={len(self.data)}')

    def unpack(self, fmt, pos):
        self.bounds(pos, struct.calcsize('<'+fmt))
        return struct.unpack_from('<'+fmt, self.data, pos)[0]

    def indirect(self, pos):
        off = self.unpack('I', pos)
        if off < 4:
            raise DecodeError(f'Invalid relative offset at {pos}')
        self.bounds(pos+off, 1)
        return pos + off

    def layout(self, name):
        t = self.types[name]
        if t['type'] != 'struct':
            raise DecodeError(f'Not an inline struct: {name}')
        offset, alignment, fields = 0, 1, []
        for f in t['fields']:
            kind = f['type']
            if kind in SCALARS:
                size = align = struct.calcsize('<'+SCALARS[kind])
            elif isinstance(kind, str) and kind in self.types:
                size, align, _ = self.layout(kind)
            else:
                raise DecodeError(f'Unsupported struct field {kind!r}')
            offset = (offset + align-1)//align*align
            fields.append((f, offset))
            offset += size
            alignment = max(alignment, align)
        return (offset+alignment-1)//alignment*alignment, alignment, fields

    def value(self, kind, pos, depth=0):
        self.budget -= 1
        if self.budget < 0 or depth > 100:
            raise DecodeError('Complexity limit exceeded')
        if isinstance(kind, list):
            if len(kind) != 1:
                raise DecodeError('Invalid vector schema')
            start = self.indirect(pos)
            count = self.unpack('I', start)
            item = kind[0]
            if isinstance(item, str) and item in SCALARS:
                stride = struct.calcsize('<'+SCALARS[item])
            elif isinstance(item, str) and item in self.types and self.types[item]['type']=='struct':
                stride = self.layout(item)[0]
            else:
                stride = 4
            self.bounds(start+4, count*stride)
            if count > self.budget:
                raise DecodeError('Vector exceeds decode budget')
            return [self.value(item,start+4+i*stride,depth+1) for i in range(count)]
        if kind in SCALARS:
            return self.unpack(SCALARS[kind],pos)
        if kind == 'string':
            start = self.indirect(pos)
            size = self.unpack('I', start)
            self.bounds(start+4, size+1)
            if self.data[start+4+size] != 0:
                raise DecodeError('String missing terminator')
            try:
                raw = self.data[start+4:start+4+size]
                if self.string_mode == 'xxtea':
                    import xxtea
                    from fb.fb import KEY
                    if len(raw) < 8 or len(raw) % 4:
                        raise DecodeError('Invalid encrypted string length')
                    raw = xxtea.decrypt(raw, KEY, False)
                    length = struct.unpack('<I',raw[-4:])[0]
                    if not 1 <= length <= len(raw)-4 or raw[length-1] != 0:
                        raise DecodeError('Invalid decrypted string length or terminator')
                    raw = raw[:length-1]
                return raw.decode('utf-8')
            except UnicodeDecodeError as exc:
                raise DecodeError(f'Invalid UTF-8 at {start}') from exc
        if kind not in self.types:
            raise DecodeError(f'Unknown type: {kind}')
        t = self.types[kind]
        if t['type'] == 'struct':
            size, _, fields = self.layout(kind)
            self.bounds(pos,size)
            return {f['name']:self.value(f['type'],pos+off,depth+1) for f,off in fields}
        if t['type'] != 'table':
            raise DecodeError(f'Unsupported type: {t["type"]}')
        start = self.indirect(pos)
        vtable = start-self.unpack('i',start)
        vsize = self.unpack('H',vtable)
        object_size = self.unpack('H',vtable+2)
        if vsize < 4 or vsize%2 or object_size < 4:
            raise DecodeError(f'Invalid table at {start}')
        self.bounds(vtable,vsize)
        self.bounds(start,object_size)
        result = {}
        for i,f in enumerate(t['fields']):
            slot = 4+2*i
            off = self.unpack('H',vtable+slot) if slot < vsize else 0
            ft = f['type']
            if 'type_prefix' in f:
                ft = result[f['type_prefix']] + ft
            if ft is None:
                self.omitted.add(kind+'.'+f['name'])
                continue
            if off:
                if off < 4 or off >= object_size:
                    raise DecodeError(f'Invalid field offset at {start}')
                result[f['name']] = self.value(ft,start+off,depth+1)
            elif isinstance(ft,str) and ft in SCALARS:
                result[f['name']] = f.get('default',False if ft=='bool' else 0)
            elif isinstance(ft,list):
                result[f['name']] = []
            else:
                result[f['name']] = None
        return result

    def decode(self):
        return self.value(self.schema['roottype'],0)
