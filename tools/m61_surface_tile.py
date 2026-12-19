#!/usr/bin/env python3
"""Bake the original looping M6.1 mineral/botanical field (PNG, no dependencies).

R: crushed mineral grains. G: coarse cloud/mottle. B: fractured slate chips.
A: directional clumps of alpine sedge. This is linear *data*, not RGBA paint.
The shader combines different channels at different world-space scales.
"""
import math
import random
import struct
import zlib
from pathlib import Path

SIZE = 128
SEED = 6104440
OUT = Path(__file__).resolve().parents[1] / "game/visual/surface_tile.png"


def field(n, rng):
    lattice = [rng.random() for _ in range(n*n)]
    def sample(x,y):
        xx, yy = x*n/SIZE, y*n/SIZE
        i,j = math.floor(xx),math.floor(yy)
        a,b = xx-i,yy-j
        a,b=a*a*(3-2*a),b*b*(3-2*b)
        def v(dx,dy):
            return lattice[((j+dy)%n)*n+(i+dx)%n]
        return ((1-a)*v(0,0)+a*v(1,0))*(1-b)+((1-a)*v(0,1)+a*v(1,1))*b
    return sample


def bake():
    rng=random.Random(SEED)
    fields=[field(n,rng) for n in (3,7,15,39,63)]
    n=10
    stones=[(rng.uniform(.12,.88), rng.uniform(.12,.88), rng.uniform(-.23,.23)) for _ in range(n*n)]
    foliage=[0.0]*(SIZE*SIZE)
    # Individual tapering blades in clusters, drawn across wrap boundaries.
    for _ in range(250):
        cx,cy=rng.random()*SIZE,rng.random()*SIZE
        for _ in range(rng.randrange(3,7)):
            x,y=cx+rng.uniform(-3,3),cy+rng.uniform(-2,2)
            dx,dy=rng.uniform(-3.6,1.2),rng.uniform(1.5,5.0)
            strength=rng.uniform(.16,.49)
            for j in range(9):
                t=j/8
                k=round(y+t*dy)%SIZE*SIZE+round(x+dx*t*t)%SIZE
                foliage[k]=max(foliage[k],strength*(1-.65*t))
    buf=bytearray()
    clamp=lambda f: max(0,min(255,round(255*f)))
    for y in range(SIZE):
        buf.append(0)   # PNG scanline filter NONE
        for x in range(SIZE):
            coarse,middle,grain,detail,fine=[f(x,y) for f in fields]
            mottle=.41*coarse+.33*middle+.19*grain+.07*detail
            mineral=.53+.52*(rng.random()-.5)+.45*(fine-.5)+.24*(detail-.5)
            if mineral>.765:
                mineral+=.095  # isolated exposed aggregate
            u,v=x*n/SIZE,y*n/SIZE
            i,j=int(u),int(v)
            candidates=[]
            for a in (-1,0,1):
                for b in (-1,0,1):
                    sx,sy,shade=stones[((j+b)%n)*n+(i+a)%n]
                    hx,hy=(u-i-a-sx),(v-j-b-sy)
                    candidates.append((hx*hx+hy*hy+hx*hy*.33,shade,hx,hy))
            first,second=sorted(candidates)[:2]
            seam=min(1, max(0,(second[0]-first[0])*8))
            slate=.46+first[1]+.23*seam+.15*(detail-.5)+.08*first[3]
            blade=.18+.33*middle+.13*grain+foliage[y*SIZE+x]
            buf.extend(map(clamp,(mineral,mottle,slate,blade)))
    def chunk(name,data):
        return struct.pack('>I',len(data))+name+data+struct.pack('>I',zlib.crc32(name+data))
    return (b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',SIZE,SIZE,8,6,0,0,0))
            +chunk(b'IDAT',zlib.compress(bytes(buf),9))+chunk(b'IEND',b''))


if __name__ == '__main__':
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true',help='verify the existing tile, do not write')
    args=parser.parse_args()
    result=bake()
    if args.check:
        if not OUT.exists() or OUT.read_bytes()!=result:
            raise SystemExit('Surface tile missing or stale.')
        print('GHATLINE_SURFACE_TILE_MATCH')
    else:
        OUT.write_bytes(result)
