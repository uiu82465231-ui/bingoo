"""Draw two original pixel kits. Run after paint_expedition.py from the project root.
No source photos, borrowed sheets or external services. Pixel coords include a boot margin.
"""
from pathlib import Path
from PIL import Image, ImageDraw
from math import sin,cos,pi
from random import Random

def new(n=80,height=None):
    global im,d
    im=Image.new('RGBA',(n,height or n))
    d=ImageDraw.Draw(im)

def box(x,y,w,h,c,r=0):
    d.rounded_rectangle((x,y,x+w-1,y+h-1),r,c)

def oval(x,y,w,h,c):
    d.ellipse((x-w,y-h,x+w,y+h),c)

def line(c,*points,w=1):
    d.line(points,c,w)

def shape(c,*points):
    d.polygon(points,c)

def star(x,y,col):
    line(col,x-2,y,x+2,y)
    line(col,x,y-3,x,y+3)
    box(x,y,1,1,white)

def face(x,y,sx,view,blink):
    # Reflective bubble with a crescent rim and a recessed light strip.
    oval(x,y,13,12,ink)
    oval(x,y-1,12,10,steel)
    oval(x,y-3,11,8,white)
    if view in (0,1,7):
        box(x-8,y-4,17,10,shell,4)
        box(x-6,y+2,13,5,slate,2)
        box(x-3,y+3,7,1,light)
        if view:
            oval(x+int(sx*14),y,2,5,glass)
    else:
        rx=8 if view in (2,6) else 10
        cx=x+round(5*sx)
        oval(cx,y+1,rx+1,9,ink)
        oval(cx,y,rx,7,glass)
        oval(cx-1,y-3,rx-2,4,sea)
        line(light,cx-rx+2,y-3,cx-3,y-6,cx+2,y-6)
        box(cx-rx+3,y-5,3,2,white)
        oval(cx,y+3,rx-2,3,ink)
        for side in ([0] if rx==8 else [-3,3]):
            box(cx+side+round(sx*3)-1,y+1,2,1 if blink else 4,light,1)
    for s in [-1,1]:
        if sx*s>.4: continue
        a=x+round(s*(12-abs(sx)*3))
        box(a-3,y-3,7,10,ink,3)
        box(a-2,y-2,5,7,steel,2)
        box(a-1,y-1,3,4,gold,1)
        if rich:
            shape(ink,a-3,y-2,a+s*4,y-16,a+4,y-1)
            line(gold,a,y-3,a+s*3,y-12,w=2)
    if not rich:
        a=x-round(9*sx)-5
        line(ink,a,y-8,a-3,y-15,w=2)
        oval(a-3,y-15,2,2,ink)
        oval(a-3,y-15,1,1,gold)
    else:
        box(x-5,y-12,11,3,orange,1)
        star(x,y-11,gold)

def pilot(view,action,i):
    new()
    a=view*pi/4
    x,z=sin(a),-cos(a)
    walking=action=='walk'
    phase=i*pi/6
    pace=(16-16*min(i,12-i)/3) if walking else 0
    bob=round(-2*sin(phase)**2) if walking else (-1 if action=='idle' and i in [2,3,4] else 0)
    # Action poses share the deck pivot and helmet. Travel is camera relative.
    stroke=sin(i*pi/3)
    crouch={'dash':6, 'mine':i, 'shoot':2-i, 'hit':3-i, 'mount':-3,
            'down':17+i, 'revive':(3-i)*5, 'swim':6+round(stroke*2)}.get(action,0)
    y=41+bob+crouch
    back=view in [0,1,7]
    for v,u,s in sorted((66+round(s*(-4*x+pace*z)*.588)-round(5*max(0,-s*sin(phase)) if walking else 0),
                          40+round(s*(4*z+pace*x)),s) for s in [-1,1]):
        if action=='swim': continue
        if action=='dash':
            u-=round(x*(10+s*6))
            v-=round(3+s*3+z*4)
        if action=='climb': v-=round((1+s*stroke)*5)
        if action=='mount':
            u+=s*8
            v-=9
        if action in ('down','revive'): u+=round(s*crouch*.68)
        k=40+round(s*4*z)
        line(ink,k,y+10,u,v-3,w=9)
        line(slate,k,y+11,u,v-3,w=6)
        box(u-5,v-6,11,9,ink,2)
        box(u-4,v-5,8,5,steel,2)
        box(u-3+round(x*2),v-3,7,3,shell,1)
        box(u-2,v-5,5,1,gold)
    if action=='swim':
        for j in [-1,1]:
            line(light,40+12*j,y+12,40+22*j,y+10,40+28*j,y+6)
            line(sea,40+9*j,y+15,40+18*j,y+13,w=2)
    if action=='dash':
        for j in range(3):
            tail=40-round(x*(19+i*2))
            line(gold if j==1 else light,tail,y+j*4,tail-round(x*10),y+j*4-round(z*9))
    # Flight pack and asymmetric wind scarf.
    dx=40-round(9*x)
    box(dx-9,y-4,18,17,ink,4)
    box(dx-7,y-2,14,13,steel,3)
    tip=40-round(18*x+10*z)
    ty=y+10+round(2*sin(i*pi/3))
    shape(ink,35,y-4,tip-5,ty,tip+1,ty,tip+3,ty+3,46,y-2)
    shape(orange,36,y-3,tip-2,ty-1,tip+2,ty,45,y-2)
    box(30,y-4,20,20,ink,5)
    box(32,y,16,13,steel,3)
    box(33,y,14,9,shell,3)
    box(35,y+4,10,4,slate,1)
    box(37,y+5,3,2,light)
    box(32,y+11,16,3,ink)
    box(38,y+11,4,2,gold)
    for s in [-1,1]:
        u=40+round(10*z*s-pace*x*s*.44)
        v=y+7+round((-x*s*8-z*s*pace*.45)*.54)
        if action=='swim':
            u=40+s*round(19+stroke*6)
            v+=round(s*stroke*9)
        if action=='climb':
            u=40+s*12
            v-=round(14-s*stroke*10)
        if rich and action in ('mine','shoot','aim'):
            u=40+round(x*9+s*6)
            v=y+round(z*4)+(i*2-5 if action=='mine' else 0)
        if action=='dash': u-=round(x*14)
        if action=='hit': u+=s*7
        line(ink,40+round(7*z*s),y,u,v,w=9)
        line(shell,40+round(7*z*s),y,u,v,w=5)
        box(u-4,v-1,9,8,ink,3)
        box(u-2,v,5,5,slate,2)
        box(u-2,v,5,2,gold)
    if back:
        box(dx-7,y-2,14,14,ink,3)
        box(dx-5,y,10,10,slate,2)
        box(dx-3,y+3,6,2,light)
    box(28,y-6,24,10,ink,4)
    box(29,y-5,22,8,orange,4)
    box(32,y,14,2,gold)
    face(40,y-10 if rich else y-9,x,view,action=='idle' and i==5)
    if action=='swim':
        line(light,22,62,30,63,45,64,57,62,w=2)
        for j in [-1,1]: oval(40+j*21,60+i%2,1,1,white)
    if action=='aim':
        u=40+round(11*x)
        box(u-4,y+round(z*4)-2,9,8,ink,3)
        box(u-2,y+round(z*4),5,4,gold,2)
    return im

def moth(job,i,view=4):
    new(64)
    y=30+[0,1,0,-1][i]
    sx=sin(view*pi/4)
    if job==3:
        oval(32,y,25+i,25+i,sea)
        oval(32,y,24+i,24+i,glass)
        for j in range(4): star(32+round(25*cos(j*pi/2+i)),y+round(25*sin(j*pi/2+i)),light)
    for s in [-1,1]:
        tip=y-18+[0,5,11,4][i]*(1 if job==1 else .35)
        u=32+s*(26 if rich else 23)-round(sx*4)
        if job==4: tip+=18
        shape(ink,32,y,u,tip-4,u-s*3,y,32+s*12,y+7)
        shape(light,32+s*7,y-1,u-s*2,tip+1,u-s*5,y-1,32+s*12,y+5)
        line(sea,32+s*11,y+2,u-s*5,tip+6,w=2)
        if rich:
            oval(32+s*14,y+8,5,4,ink)
            oval(32+s*14,y+8,3,2,gold)
    oval(32,y,14,13,ink)
    oval(32,y-1,12,11,white)
    lens=32+round(sx*6)
    signal=[light,light,gold,white,orange,'#ff656d','#afff92'][job]
    if view in [0,1,7]:
        box(lens-8,y-5,16,12,steel,5)
        box(lens-5,y-2,10,5,ink,2)
        box(lens-3,y,6,1,signal)
    else:
        box(lens-11,y-5,23,13,glass,6)
        for u in ([lens+round(sx*6)] if view in (2,6) else [lens-6,lens+4]):
            box(u,y-2,3,2 if job in (4,5) else 5,signal,1)
    if job==6:
        box(29,y+18,7,3,signal)
        box(31,y+16,3,7,signal)
    star(32,y-10,gold)
    oval(32,y+14,4,4,ink)
    oval(32,y+14,2,2,light)
    if job==2:
        for j in range(i+1): box(23+j*5,y+22,4,3,gold)
    return im

def device(kind):
    new(64)
    if kind=='pad':
        for y,w,h,c in [(49,30,12,ink),(47,28,11,steel),(46,25,10,slate),(46,21,8,light),(46,18,6,sea),(46,12,4,glass)]:
            oval(32,y,w,h,c)
        for u in [8,50]: box(u,44,6,3,white,1)
        star(32,46,light)
        return
    # Shortening the silhouette keeps the ramp mouth and player in view.
    for y,w,h,c in [(54,28,8,ink),(52,26,7,slate),(50,23,6,steel)]:
        oval(32,y,w,h,c)
    if kind=='clone':
        for w,h,c in [(18,23,ink),(16,21,steel),(13,19,glass),(11,16,sea)]:
            oval(32,32,w,h,c)
        line(light,23,35,23,25,27,20,32,18,w=2)
        box(26,30,13,5,white)
        box(30,26,5,13,white)
        box(16,47,33,8,slate,3)
        box(23,49,18,2,light)
        return
    top=24 if kind=='cargo' else 15
    box(7,top,50,54-top,ink,5)
    box(9,top+2,46,49-top,slate,4)
    box(10,top+2,44,9,steel,3)
    box(13,top+2,34,2,shell,1)
    box(10,top+10,43,3,ink)
    if kind=='cargo':
        for u in [16,41]:
            box(u,top,7,30,ink,1)
            box(u+1,top+2,5,24,steel,1)
            box(u+1,top+3,4,6,gold)
        box(25,34,14,10,ink,2)
        box(27,36,10,4,light,1)
        box(28,36,8,1,white)
        for u in [10,48]: box(u,45,5,3,orange)
    else:
        for u in [12,23,34]:
            box(u,26,10,21,ink,2)
            box(u+2,28,6,16,sea,1)
            for j in range(3): box(u+2,30+j*5,6,3,light)
        for j in range(3): box(46,31+j*5,5,2,gold)
        box(13,19,11,3,ink)
    if rich:
        for u in [11,49]:
            for y in range(top+4,50,7): box(u,y,2,2,white)
        line(gold,14,50,44,50)

def canopy(seed):
    new(144)
    rng=Random(seed)
    for s in [1,-1]:
        shape(ink,68,56,81,74,81,119,72+34*s,139,63,132)
        line(bark,72,64,72+s*5,121,72+s*27,135,w=7)
        line(slate,72+s*5,87,72+s*8,117,72+s*18,128,w=2)
        line(ink,70,105,72+25*s,81,72+37*s,47,w=9)
        line(bark,70,104,72+25*s,81,72+37*s,48,w=5)
    for x in range(19,126,12):
        y=rng.randrange(81,118)
        line(ink,x,50,x,y)
        line(leaf[1],x+1,53,x+1,y-4)
        oval(x,y,1,2,leaf[3])
        if rich: star(x,y,gold)
    for cx,cy,r in [(38,68,30),(102,65,33),(69,66,35),(42,43,27),(94,38,30),(65,28,32)]:
        for k,(off,tint) in enumerate([(0,ink),(-2,leaf[0]),(-7,leaf[1]),(-10,leaf[2])]):
            oval(cx,cy+off,r-k*3,int(r*.61)-k*2,tint)
        for j in range(30 if rich else 12):
            x=cx+rng.randint(-r+8,r-8)
            y=cy+rng.randint(-15,4)
            t=rng.choice(leaf)
            if rich:
                shape(t,x-4,y,x,y-3,x+6,y-4,x+2,y,x-2,y+1)
            else: line(t,x,y,x+4,y-1)
        star(cx-10,cy-12,gold if rich else leaf[3])
        if rich:
            for j in [0,8,13]: oval(cx+j,cy+9,2,2,orange)

def fern(seed):
    new(48)
    rng=Random(seed)
    for i in range(10 if rich else 6):
        x=rng.randrange(5,42) if rich else rng.randrange(2,46)
        y=rng.randrange(8,30)
        shape(ink,23,45,x-4,y+10,x,y,x+5,y+11,26,45)
        shape(leaf[2],24,42,x-2,y+10,x,y+3,x+3,y+10)
        line(leaf[3],x,y+5,24,40)
    for u in [16,23,30]:
        y=rng.randrange(6,22) if rich else rng.randrange(4,22)
        line(leaf[2],u,y,24,44,w=2)
        oval(u,y,3,4,orange if rich else sea)
        oval(u-1,y-1,1,2,gold if rich else light)

def palette(detailed):
    global rich,ink,slate,steel,shell,white,orange,gold,sea,light,glass,bark,leaf
    rich=detailed
    out=Path('assets/sprites/studies')/('B' if rich else 'A')
    out.mkdir(parents=True,exist_ok=True)
    ink,slate,steel,shell,white,orange,gold,sea,light,glass,bark, *leaf=(
        '#1d1534 #4c3659 #987082 #ffe2bd #fff9de #ec603b #ffc755 #386398 #80fffd #282346 #543053 #382554 #773f72 #b85679 #ffa068' if rich else
        '#0c192b #274454 #659198 #d9f1dc #fffbe7 #fa6435 #ffce58 #167381 #87ffec #103149 #2c3951 #15354a #1c5059 #2b7671 #7ecfb1').split()
    return out


if __name__=='__main__':
  for rich in [False,True]:
    out=palette(rich)
    for name,n in [('idle',6),('walk',12),('aim',1),('lumen',4)]:
        a,b=(64,3) if name=='lumen' else (80,8)
        sheet=Image.new('RGBA',(n*a,b*a))
        for v in range(b):
            for i in range(n): sheet.paste(moth(v,i) if a==64 else pilot(v,name,i),(a*i,a*v))
        sheet.save(out/(name+'.png'))
    if rich:
        for action,n in [('mine',5),('shoot',3),('swim',6),('climb',6),('hit',2),
                         ('dash',4),('mount',4),('down',2),('revive',4),('flight',4)]:
            a,b=(64,56) if action=='flight' else (80,8)
            sheet=Image.new('RGBA',(n*a,b*a))
            for v in range(b):
                for i in range(n):
                    frame=moth(v//8,i,v%8) if a==64 else pilot(v,action,i)
                    sheet.paste(frame,(a*i,a*v))
            sheet.save(out/(action+'.png'))
    for name in ['pad','cargo','clone','power']:
        device(name)
        im.save(out/(name+'.png'))
    for i in [0,1]:
        canopy(81+i)
        im.save(out/('crown%d.png'%i))
        fern(4+i)
        im.save(out/('fern%d.png'%i))
