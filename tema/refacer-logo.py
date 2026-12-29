#!/usr/bin/python3
# refacer-logo.py — rehace el logo dorado desde el oficial de Butterbian.
#
#   python3 refacer-logo.py logo-oficial.png logo.png
#
# El logo oficial viene espejado (flop) y con ~1100 colores de antialias en el
# borde (blancos, cremas, rosados). Recorear con magick -opaque -fuzz 0 solo
# cambia los 3 colores exactos y esos bordes quedan raros: en la pantalla se ven
# como puntos blancos. Aqui se mapea por luminancia: cada pixel opaco va a una
# mezcla entre el dorado #d4a24c (lum 28) y el oscuro #222b2b (lum 255).
# El transparante (alpha 0) se queda transparante.

import struct, zlib, sys

def png_read_rgba(path):
    d = open(path, 'rb').read()
    assert d[:8] == b'\x89PNG\r\n\x1a\n', 'no es PNG'
    pos = 8
    idat = b''
    w = h = bitd = colort = 0
    while pos < len(d):
        ln = struct.unpack('>I', d[pos:pos+4])[0]
        typ = d[pos+4:pos+8]
        data = d[pos+8:pos+8+ln]
        if typ == b'IHDR':
            w, h, bitd, colort = struct.unpack('>IIBB', data[:10])
        elif typ == b'IDAT':
            idat += data
        pos += 12 + ln
    assert bitd == 8 and colort == 6, 'se espera RGBA 8-bit, llego bitd=%s colort=%s' % (bitd, colort)
    raw = zlib.decompress(idat)
    stride = w * 4
    out = bytearray(stride * h)
    prev = bytearray(stride)
    p = 0
    for y in range(h):
        ft = raw[p]; p += 1
        row = bytearray(raw[p:p+stride]); p += stride
        if ft == 1:
            for i in range(4, stride): row[i] = (row[i] + row[i-4]) & 255
        elif ft == 2:
            for i in range(stride): row[i] = (row[i] + prev[i]) & 255
        elif ft == 3:
            for i in range(stride):
                left = row[i-4] if i >= 4 else 0
                row[i] = (row[i] + ((left + prev[i]) >> 1)) & 255
        elif ft == 4:
            for i in range(stride):
                a = row[i-4] if i >= 4 else 0
                b = prev[i]; c = prev[i-4] if i >= 4 else 0
                pa = abs(b-c); pb = abs(a-c); pc = abs(a+b-2*c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[i] = (row[i] + pr) & 255
        out[y*stride:(y+1)*stride] = row
        prev = row
    return w, h, out

def png_write_rgba(path, w, h, data):
    def chunk(typ, data):
        return struct.pack('>I', len(data)) + typ + data + struct.pack('>I', zlib.crc32(typ + data) & 0xffffffff)
    ihdr = struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)
    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw += data[y*stride:(y+1)*stride]
    comp = zlib.compress(bytes(raw), 6)
    body = (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + chunk(b'IDAT', comp) + chunk(b'IEND', b''))
    open(path, 'wb').write(body)

def main():
    if len(sys.argv) < 3:
        print('uso: python3 refacer-logo.py logo-oficial.png logo.png')
        sys.exit(1)
    src, dst = sys.argv[1], sys.argv[2]
    w, h, px = png_read_rgba(src)
    DOR = (0xd4, 0xa2, 0x4c)   # champan
    OSC = (0x22, 0x2b, 0x2b)   # carbon oscuro
    out = bytearray()
    for y in range(h):
        rowe = (y+1) * w * 4
        for x in range(w):
            i = rowe - (x+1) * 4    # flop: el oficial viene espejado
            r, g, b, a = px[i], px[i+1], px[i+2], px[i+3]
            if a == 0:
                out += bytearray((0, 0, 0, 0))
            else:
                lum = (299*r + 587*g + 114*b) / 1000.0
                t = (lum - 28.0) / 227.0
                if t < 0: t = 0.0
                if t > 1: t = 1.0
                out += bytearray((
                    round(DOR[0] + t * (OSC[0] - DOR[0])),
                    round(DOR[1] + t * (OSC[1] - DOR[1])),
                    round(DOR[2] + t * (OSC[2] - DOR[2])),
                    a))
    png_write_rgba(dst, w, h, out)
    print('listo: %s (%dx%d, RGBA 8-bit)' % (dst, w, h))

if __name__ == '__main__':
    main()
