# Genereert het app-icoon (licht, donker, tinted). Gebruik: python3 scripts/make_app_icon.py Sources/FocusApp/Assets.xcassets/AppIcon.appiconset
from PIL import Image, ImageDraw
import math, sys
S=1024; SS=4; N=S*SS
out=sys.argv[1]
def icon(variant):
    if variant=='light':
        # Monochroom: witte ring op een donkergrijs-naar-zwart vlak (zelfde inkt als de app).
        top=(0x3A,0x3A,0x3C); bot=(0x0B,0x0B,0x0C); fg=(255,255,255,255); track=(255,255,255,60)
    elif variant=='dark':
        top=(0x1C,0x1C,0x1E); bot=(0x00,0x00,0x00); fg=(0xF2,0xF2,0xF7,255); track=(0xF2,0xF2,0xF7,50)
    else: # tinted: grayscale on black
        top=(0,0,0); bot=(0,0,0); fg=(255,255,255,255); track=(255,255,255,70)
    img=Image.new('RGBA',(N,N))
    d=ImageDraw.Draw(img)
    for y in range(N):
        t=y/(N-1); c=tuple(int(top[i]*(1-t)+bot[i]*t) for i in range(3))
        d.line([(0,y),(N,y)],fill=c+(255,))
    layer=Image.new('RGBA',(N,N),(0,0,0,0)); ld=ImageDraw.Draw(layer)
    cx=cy=N/2; r=N*0.30; w=N*0.085
    box=[cx-r,cy-r,cx+r,cy+r]
    ld.ellipse(box,outline=track,width=int(w))
    # voortgangsboog 3/4, start bovenaan
    start=-90; end=start+270
    ld.arc(box,start,end,fill=fg,width=int(w))
    # ronde uiteinden
    for ang in (start,end):
        a=math.radians(ang); rr=r-w/2
        px=cx+rr*math.cos(a); py=cy+rr*math.sin(a)
        ld.ellipse([px-w/2,py-w/2,px+w/2,py+w/2],fill=fg)
    img=Image.alpha_composite(img,layer)
    return img.resize((S,S),Image.LANCZOS).convert('RGB')
for v in ['light','dark','tinted']:
    im=icon(v)
    if v=='tinted': im=im.convert('L').convert('RGB')
    im.save(f'{out}/AppIcon-1024{"" if v=="light" else "-"+v}.png')
