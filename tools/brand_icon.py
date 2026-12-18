#!/usr/bin/env python3
"""Original bookee icon, shared by launcher, web preview and SideStore.
Pure Python rasterizer so the same design can be generated in Linux/macOS CI.
"""
import math
from pathlib import Path
import struct
import zlib

ROOT=Path(__file__).resolve().parents[1]
BACKGROUND=(222,235,228,255)  # pale sage, aligned with the existing theme
PRIMARY=(41,125,112,255)      # bookee accent
INK=(249,252,250,255)
SPINE=(152,197,185,255)

def rounded(x,y,l,t,r,b,rad):
    if not (l<=x<=r and t<=y<=b):
        return False
    cx=max(l+rad,min(x,r-rad));cy=max(t+rad,min(y,b-rad))
    return (x-cx)**2+(y-cy)**2<=rad*rad

def stroke(x,y,a,b,width):
    dx=b[0]-a[0];dy=b[1]-a[1]
    f=max(0.,min(1.,((x-a[0])*dx+(y-a[1])*dy)/(dx*dx+dy*dy)))
    return (x-(a[0]+f*dx))**2+(y-(a[1]+f*dy))**2<=(width/2)**2

def color(x,y,adaptive):
    # Adaptive icon uses the inner safe area; the system crops the background.
    if adaptive:
        x=(x-.5)/.81+.5;y=(y-.5)/.81+.5
    c=(0,0,0,0) if adaptive else BACKGROUND
    if rounded(x,y,.225,.175,.775,.825,.085):
        c=PRIMARY
    if rounded(x,y,.294,.238,.316,.762,.011):
        c=SPINE
    if rounded(x,y,.382,.319,.675,.363,.022) or rounded(x,y,.382,.444,.633,.488,.022):
        c=INK
    if stroke(x,y,(.423,.62),(.495,.691),.046) or stroke(x,y,(.495,.691),(.664,.544),.046):
        c=INK
    return c

def render(path,size,adaptive=False):
    # 2x2 supersampling, alpha-aware edges for adaptive foreground.
    raw=bytearray()
    channels=4 if adaptive else 3
    for y in range(size):
        raw.append(0)
        for x in range(size):
            pixels=[color((x+u)/size,(y+v)/size,adaptive) for u,v in ((.25,.25),(.75,.25),(.25,.75),(.75,.75))]
            if adaptive:
                alpha=sum(p[3] for p in pixels)
                rgb=[round(sum(p[k]*p[3] for p in pixels)/alpha) if alpha else 0 for k in range(3)]
                raw.extend(rgb+[round(alpha/4)])
            else:
                raw.extend(round(sum(p[k] for p in pixels)/4) for k in range(3))
    def chunk(kind,data):
        return struct.pack(">I",len(data))+kind+data+struct.pack(">I",zlib.crc32(kind+data)&0xffffffff)
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",size,size,8,6 if channels==4 else 2,0,0,0))
                     +chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))

def apply_android(res):
    for density,size in (("mdpi",48),("hdpi",72),("xhdpi",96),("xxhdpi",144),("xxxhdpi",192)):
        render(res/f"mipmap-{density}/ic_launcher.png",size)
        render(res/f"mipmap-{density}/ic_launcher_round.png",size)
    # Adaptive foreground is a transparent 4x density asset.
    render(res/"drawable-nodpi/bookee_icon_foreground.png",432,adaptive=True)
    colors=res/"values/bookee_icon_colors.xml"
    colors.parent.mkdir(parents=True,exist_ok=True)
    colors.write_text('<resources><color name="bookee_icon_background">#DEEBE4</color></resources>\n')
    folder=res/"mipmap-anydpi-v26"
    folder.mkdir(parents=True,exist_ok=True)
    xml=('<?xml version="1.0" encoding="utf-8"?>\n'
         '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
         '  <background android:drawable="@color/bookee_icon_background"/>\n'
         '  <foreground android:drawable="@drawable/bookee_icon_foreground"/>\n'
         '</adaptive-icon>\n')
    for name in ("ic_launcher","ic_launcher_round"):
        (folder/f"{name}.xml").write_text(xml)

def apply_web(web):
    for name,size in (("Icon-192.png",192),("Icon-512.png",512),("Icon-maskable-192.png",192),("Icon-maskable-512.png",512)):
        render(web/"icons"/name,size)
    render(web/"favicon.png",32)

if __name__=="__main__":
    render(ROOT/"branding/bookee-icon.png",512)
