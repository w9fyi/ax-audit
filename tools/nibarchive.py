#!/usr/bin/env python3
"""Minimal NIBArchive reader/writer for inspecting & editing string values.
Format (little-endian):
  magic[10] = "NIBArchive"
  int32 const1, int32 const2
  int32 objectCount, int32 objectsOffset
  int32 keyCount,    int32 keysOffset
  int32 valueCount,  int32 valuesOffset
  int32 classNameCount, int32 classNamesOffset
Objects:   [classNameIndex varint][valuesIndex varint][valueCount varint]
Keys:      [length varint][utf8 bytes]
Values:    [keyIndex varint][type byte][payload]
            type 0=int8,1=int16,2=int32,3=int64,4=true(0),5=false(0),
                 6=float(4),7=double(8),8=data:[len varint][bytes],
                 9=nil? ,10=object:int32
ClassNames:[length varint][extraCount int32?]... we only read names loosely.
Varint: 7 bits/byte LE; byte with high bit SET terminates.
"""
import struct, sys, json

def read_varint(buf, p):
    val = 0; shift = 0
    while True:
        b = buf[p]; p += 1
        val |= (b & 0x7F) << shift
        if b & 0x80:  # high bit set => last byte
            break
        shift += 7
    return val, p

def write_varint(val):
    out = bytearray()
    while True:
        b = val & 0x7F
        val >>= 7
        if val == 0:
            out.append(b | 0x80); break
        else:
            out.append(b)
    return bytes(out)

class Nib:
    def __init__(self, data):
        self.data = bytearray(data)
        assert data[:10] == b"NIBArchive", "bad magic"
        h = struct.unpack_from("<10x i i i i i i i i i i", data, 0)
        (self.const1, self.const2,
         self.objCount, self.objOff,
         self.keyCount, self.keyOff,
         self.valCount, self.valOff,
         self.clsCount, self.clsOff) = h
        self._parse()

    def _parse(self):
        d = self.data
        # keys
        self.keys = []
        p = self.keyOff
        for _ in range(self.keyCount):
            ln, p = read_varint(d, p)
            self.keys.append(d[p:p+ln].decode('utf-8', 'replace')); p += ln
        # values
        self.values = []  # list of dict {keyIndex,type,payload(bytes for type8),raw span}
        p = self.valOff
        for _ in range(self.valCount):
            start = p
            ki, p = read_varint(d, p)
            t = d[p]; p += 1
            v = {'keyIndex': ki, 'type': t, 'start': start, 'strval': None}
            if t == 0: p += 1
            elif t == 1: p += 2
            elif t == 2: p += 4
            elif t == 3: p += 8
            elif t in (4,5): pass
            elif t == 6: p += 4
            elif t == 7: p += 8
            elif t == 8:
                ln, p2 = read_varint(d, p)
                v['dataLenStart'] = p
                v['dataStart'] = p2
                v['dataLen'] = ln
                v['payload'] = bytes(d[p2:p2+ln])
                try: v['strval'] = v['payload'].decode('utf-8')
                except: v['strval'] = None
                p = p2 + ln
            elif t == 9: pass
            elif t == 10: p += 4
            else:
                raise ValueError(f"unknown value type {t} at {start}")
            v['end'] = p
            self.values.append(v)

    def find_string_values(self, needle):
        return [(i,v) for i,v in enumerate(self.values)
                if v['type']==8 and v['strval'] is not None and needle in v['strval']]

    def dump_strings(self, minlen=1):
        for i,v in enumerate(self.values):
            if v['type']==8 and v['strval'] is not None and len(v['strval'])>=minlen:
                key = self.keys[v['keyIndex']] if v['keyIndex']<len(self.keys) else '?'
                print(f"[{i}] key={key!r} : {v['strval']!r}")

if __name__ == '__main__':
    path = sys.argv[1]
    data = open(path,'rb').read()
    nib = Nib(data)
    print(f"objects={nib.objCount} keys={nib.keyCount} values={nib.valCount} classes={nib.clsCount}")
    if len(sys.argv)>2 and sys.argv[2]=='strings':
        nib.dump_strings(minlen=int(sys.argv[3]) if len(sys.argv)>3 else 1)
