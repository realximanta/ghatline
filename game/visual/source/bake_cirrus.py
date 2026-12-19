"""Original GHATLINE wind-sheared cirrus. Bake offline with Python 3 (stdlib only).

Output is an equirectangular coverage mask in the sky's upper hemisphere.
Longitude is periodic at every octave; fade the pole and horizon so there are no
pinches, wrap edges, or painted-on mountains obstructing the actual terrain.
"""
import math
from pathlib import Path
import struct
import zlib

W, H = 512, 256
TARGET = Path(__file__).resolve().parents[1] / "alpine_cirrus.png"


def smooth(value):
    t = min(1.0, max(0.0, value))
    return t*t*(3-2*t)


def grid(x, y, p, seed):
    n = ((x % p)*374761393 + y*668265263 + seed*69069) & 0xffffffff
    n = ((n ^ (n >> 13))*1274126177) & 0xffffffff
    return (n ^ (n >> 16))/4294967295


def noise(x, y, p, seed):
    x *= p
    ix, iy = math.floor(x), math.floor(y)
    xf, yf = smooth(x-ix), smooth(y-iy)
    a = grid(ix,iy,p,seed)*(1-xf) + grid(ix+1,iy,p,seed)*xf
    b = grid(ix,iy+1,p,seed)*(1-xf) + grid(ix+1,iy+1,p,seed)*xf
    return a*(1-yf) + b*yf


def mask(x, altitude):
    edge = smooth((altitude-0.025)/0.13)*smooth((0.94-altitude)/0.24)
    if not edge:
        return 0
    plume = noise(x,altitude*2.4,4,67)
    curl = noise(x,altitude*4.1,5,17)-0.5
    sheared = altitude + curl*0.12 + 0.06*math.sin(math.tau*x*2)
    streak = (0.51*noise(x,sheared*18,6,2)
              + 0.30*noise(x,sheared*51,14,13)
              + 0.19*noise(x,sheared*87,32,22))
    ice = smooth((streak+0.34*plume-0.51)/0.46)
    return round(255*edge*ice*smooth((plume-0.10)/0.63))


def chunk(name, data):
    return (struct.pack(">I",len(data))+name+data
            +struct.pack(">I",zlib.crc32(name+data)&0xffffffff))


rows = bytearray()
for j in range(H):
    rows.append(0)
    for i in range(W):
        # Greyscale + alpha: the built-in shader adds RGB times alpha to its sky.
        rows.extend((255,mask(i/(W-1),1-2*(j+0.5)/H)))
TARGET.write_bytes(b"\x89PNG\r\n\x1a\n"
    +chunk(b"IHDR",struct.pack(">IIBBBBB",W,H,8,4,0,0,0))
    +chunk(b"IDAT",zlib.compress(bytes(rows),9))+chunk(b"IEND",b""))
