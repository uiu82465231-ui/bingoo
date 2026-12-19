"""STARLiT field kit. Editable pixel shapes, authored in local camera space.
Run from the project root with Pillow. Rows N through NW, clockwise.
No sprite is mirrored. The locator and hose follow the suit's left shoulder.
"""
from pathlib import Path
from math import sin,cos,pi
from PIL import Image,ImageDraw
OUT=Path('assets/sprites/expedition')
OUT.mkdir(exist_ok=True)
ink='#101931'; seam='#273755'; slate='#426484'; silver='#86abc2'
shell='#e0e2cc'; ice='#fffae2'; mint='#61ffe0'; sea='#298998'
amber='#ffb64c'; vermilion='#f25f34'; red='#952e42'; lens='#113651'
def canvas(size):
    global im,d
    im=Image.new('RGBA',size)
    d=ImageDraw.Draw(im)
def r(x,y,w,h,c,b=1):
    d.rounded_rectangle((x,y,x+w-1,y+h-1),b,c)
def l(c,*p,w=1): d.line(p,c,w)
def poly(c,*p): d.polygon(p,c)
def disc(x,y,a,b,c): d.ellipse((x-a,y-b,x+a,y+b),c)
def explorer(direction,act,i):
    canvas((80,80))
    a=direction*pi/4
    x,z=sin(a),-cos(a)
    side=1 if x>0 else -1
    back=direction in (7,0,1)
    walk=act=='walk'
    phase=i*pi/6
    pace=(16-16*(i if i<=6 else 12-i)/3) if walk else 0
    bob=round(-2*sin(phase)**2) if walk else ([0,0,-1,-1,-1,0][i] if act=='idle' else 0)
    cx,cy=40,35+bob
    # The support foot travels four source pixels per 0.1008 world metres.
    legs=[]
    for s in [-1,1]:
        lift=round(6*max(0,-s*sin(phase))) if walk else 0
        fx=40+round(s*(5*z+pace*x))
        fy=67+round(s*(-5*x+pace*z)*.588)-lift
        legs.append((fy,fx,s))
    for fy,fx,s in sorted(legs):
        hip=40+round(s*4*z)
        l(ink,hip,51+bob,fx,fy-4,w=10)
        l(slate,hip,52+bob,fx,fy-4,w=6)
        r(fx-5,fy-7,11,8,ink,2)
        r(fx-3,fy-6,7,4,slate,1)
        r(fx-3,fy-6,6,2,silver)
        r(fx-3+round(2*x),fy-3,7,2,shell)
        r(fx-2,fy-2,4,1,amber)
    def pack():
        u=cx-round(10*x)
        r(u-10,cy,20,20,ink,4); r(u-8,cy+1,16,16,slate,3)
        r(u-7,cy+3,14,11,seam,2); r(u-6,cy+4,12,8,vermilion,2)
        l(amber,u-5,cy+5,u+4,cy+5)
        r(u-4,cy+7,8,3,ink); r(u-3,cy+8,5,1,mint)
        for k in (-5,2):r(u+k,cy+14,4,2,silver)
    if not back: pack()
    r(29,cy-1,22,21,ink,6);r(31,cy+2,18,15,silver,4)
    r(33,cy+4,14,10,shell,2);r(34,cy+7,12,4,slate)
    r(36,cy+8,5,2,mint); r(32,cy+15,16,3,seam);r(38,cy+15,5,3,amber)
    for s in [-1,1]:
        u=40+round(10*z*s-pace*x*s*.45)
        v=cy+11+round((-x*s*9-z*s*pace*.45)*.54)
        l(ink,40+round(8*z*s),cy+5,u,v,w=10)
        l(shell,40+round(8*z*s),cy+5,u,v,w=6)
        r(u-5,v-2,10,9,ink,3);r(u-3,v,6,5,slate,2);r(u-3,v,6,2,amber)
    # Long safety pennant, separate from the fixed asymmetric oxygen line.
    tail=round(-x*13-z*7)
    tx=40+tail
    ty=cy+12+round(2*sin(i*pi/3))
    poly(ink,37,cy+1,tx-5,ty+3,tx+2,ty+1,tx+6,ty+4,44,cy+3)
    poly(vermilion,39,cy+2,tx-3,ty+1,tx+2,ty-1,tx+4,ty+1,42,cy+4)
    r(28,cy-2,24,9,ink,3);r(30,cy,20,6,red,2);r(30,cy,20,4,vermilion,1)
    r(34,cy+1,11,1,amber)
    if back: pack()
    # Ceramic dome, optical window and locator.
    y=16+bob
    ax=40+round(14*z-6*x)
    l(ink,ax,y+1,ax,y+19,w=3)
    r(ax-2,y,5,5,ink);r(ax-1,y+1,3,2,amber)
    r(25,y,30,24,ink,10);r(27,y+2,26,20,silver,8)
    r(28,y+2,24,17,shell,7);r(31,y+3,15,5,ice,3)
    stripe=40+round(5*z+3*x)
    r(stripe,y+2,4,7,vermilion);r(stripe,y+2,1,5,amber)
    if not back:
        w=[0,0,16,22,26,22,16,0][direction]
        u=40+round(9*x)-w//2
        r(u,y+6,w,16,ink,6);r(u+2,y+8,w-4,12,lens,5)
        r(u+3,y+8,w-7,5,sea,3);l(mint,u+5,y+9,u+w-6,y+9)
        r(u+5,y+9,4,2,ice)
        r(u+3,y+14,w-6,5,seam,2)
        for e in ([0] if direction in [2,6] else [-1,1]):
            r(u+w//2+e*4+round(2*x)-1,y+13,3,1 if act=='idle' and i==5 else 5,mint)
    else:
        r(32,y+11,16,8,slate,3);r(34,y+12,12,5,seam)
        r(36,y+14,7,1,mint)
        if direction!=0:
            u=49 if direction==1 else 25
            r(u,y+8,6,10,ink,2);r(u+2,y+9,2,6,sea)
    for s in [-1,1]:
        if s*x>.5: continue
        u=40+round(s*(14 if direction in (0,4) else 11))
        r(u-4,y+10,9,10,ink,3);r(u-2,y+12,5,6,slate,2)
        r(u-1,y+13,3,3,amber if (u-40)*z>0 else mint)
    if act=='aim':
        u=40+round(11*x);v=42+round(z*4)
        r(u-4,v-3,9,8,ink,3);r(u-2,v-2,5,4,amber)
    return im
for action,n in [('idle',6),('walk',12),('aim',1)]:
    sheet=Image.new('RGBA',(80*n,640))
    for i in range(8):
        for j in range(n):
            sheet.paste(explorer(i,action,j),(j*80,i*80))
    sheet.save(OUT/(action+'.png'))
# Lumen carries two sail-shaped ears and an amber work indicator.
sheet=Image.new('RGBA',(256,192))
for job in range(3):
    for i in range(4):
        canvas((64,64))
        y=30+[0,1,0,-1][i]
        for s in [-1,1]:
            x=32+24*s
            h=y-20+([0,5,9,4][i] if job==1 else 0)
            poly(ink,32,y,x,h,x-3*s,y,32+13*s,y+8)
            poly(amber if job==2 else mint,32+8*s,y,x-2*s,h+6,x-5*s,y-2,32+13*s,y+5)
        disc(32,y,16,14,ink);disc(32,y-1,14,11,shell)
        r(20,y-5,24,13,lens,6)
        for x in [25,36]:r(x,y-2,4,5,mint)
        r(29,y-11,6,4,amber)
        disc(32,y+16,5,5,ink);disc(32,y+16,3,3,mint if job!=2 else amber)
        if job==2:
            for j in range(i+1):r(23+j*5,y+23,4,3,amber)
        sheet.paste(im,(i*64,job*64))
sheet.save(OUT/'lumen.png')
canvas((16,16))
poly(mint,8,0,10,6,15,8,10,10,8,15,6,10,0,8,6,6)
disc(8,8,2,2,ice)
im.save(OUT/'glint.png')
