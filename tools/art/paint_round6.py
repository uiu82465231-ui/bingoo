"""Rebuild Canopy B actors, soft cave dressing and effects, from project root.
Rows are camera N clockwise. All positions are in the local pixel grid.
"""
from math import pi, sin, cos
from PIL import Image, ImageFilter
import paint_canopy as rig
import paint_guardian_skills as skills
import paint_watershed as wild
from paint_canopy import (out, p, jade, sea, slate, violet, light, gold, mint, white,
                          shell, steel, ruby, orange, rose, gem, plate, box, oval, line, shape, star)

ink = '#0c1021'


def tile():
    # Opaque navy bleed at the silhouette, transparent everywhere else.
    mask = p.im.getchannel('A').filter(ImageFilter.MaxFilter(3))
    frame = Image.new('RGBA', p.im.size, ink)
    frame.putalpha(mask)
    frame.alpha_composite(p.im)
    return frame


def atlas(name, size, count, draw, rows=8):
    w, h = size
    sheet = Image.new('RGBA', (count*w, rows*h))
    for d in range(rows):
        for i in range(count):
            p.new(w, h)
            draw(d, i)
            assert p.im.size == size and p.im.getbbox()
            sheet.paste(tile(), (i*w, d*h))
    sheet.save(out/(name+'.png'))


def guardians():
    p.ink=rig.ink=wild.ink=skills.ink=ink
    # Idle, spent -> ready, surge -> flare, buckle -> collapse.
    keys = [(84,60,115),(80,61,111),
            (111,46,142),(105,51,140),(95,55,131),(87,59,120),
            (92,46,106),(75,64,71),(72,78,60),(79,69,86),
            (97,55,130),(113,62,144),(131,70,149),(141,79,151)]
    for gid, moves in skills.STANCES.items():
        def body(d, i):
            y, x, arm = keys[i]
            pose = 'idle_01' if i < 6 else 'enraged' if i < 10 else 'defeated'
            rig.guardian(gid, pose, (y,(x,arm),(x,arm)), d)
            if 2 <= i < 6:
                for j in range(5-i):
                    star(88+j*19,y-49-(i+j)%2*7,light)
            if i >= 6:
                for s in (-1,1):
                    for j in range(3):
                        u=112+s*(52+j*19)
                        v=61+(j%2)*18-8*(i%4)
                        if i < 10:
                            line(ruby,u,v+22,u+s*6,v+8,u,v-6,w=7)
                            line(gold,u,v+19,u+s*6,v+8,u,v-4,w=2)
                        else:
                            gem(u,v+52,4,14,s*5,slate,steel,gold)
        atlas('turn_'+gid,(224,224),len(keys),body)
        for key, poses in moves.items():
            def windup(d, i):
                rig.guardian(gid,'telegraph' if i<3 else 'attack',poses[i],d)
                skills.sigil(key,i,poses[i])
            atlas('skill_'+key,(224,224),5,windup)
    states=['idle','telegraph','attack','shield','defeated']
    atlas('turn_aethron',(160,160),5,lambda d,i: wild.sentinel(states[i],d))


def beetle(d,i):
    dx,dz=sin(d*pi/4),-cos(d*pi/4)
    y=[58,48,62,82][i]
    armor=[violet,rose,shell,steel][i]
    glow=[light,gold,white,slate][i]
    for s in (-1,1):
        for j in range(3):
            x=64+s*(48-5*j)
            v=y-14+j*17
            line(ink,64,y,x,v,x+s*6,110-j*5,w=9)
            line(steel,64,y,x,v,x+s*6,106-j*5,w=4)
            oval(x,v,4,4,armor)
        gem(64+s*19,y+3,18,43-25*(i==3),s*19,slate,armor,glow)
    plate(64,y,34,25,slate,armor)
    for j in [-1,0,1]:
        line(armor,54,y+4+j*9,64,y+8+j*9,74,y+4+j*9,w=3)
    x=64+round(28*dx)
    v=y+round(19*dz)
    plate(x,v,19,16,slate,armor)
    for s in (-1,1):
        if dz>-.5:
            oval(x+8*s,v,4,2 if i==3 else 5,glow)
            line(ink,x+s*13,v+6,x+s*(21 if i==1 else 15),v+15,x+s*8,v+21,w=6)
            line(shell,x+s*13,v+6,x+s*(21 if i==1 else 15),v+15,x+s*8,v+21,w=3)
        else:
            line(armor,x,v+8,x+14*s,v-4,w=3)


def predator(d,i):
    dx,dz=sin(d*pi/4),-cos(d*pi/4)
    x=80+round(dx*37)
    y=72+round(dz*20)
    hue=gold if i else mint
    for s in (-1,1):
        u=80+s*62-round(dx*10)
        shape(ink,80,65,u,31,u-s*9,80,u,110,80,84)
        line(sea,80,74,u-s*8,46,u-s*16,76,u-s*10,94,80,75,w=6)
        for j in range(3):
            gem(80+21*s,74+j*11,12,42,16*s,slate,ruby if i else sea,hue)
    plate(80,76,41,31,slate,sea)
    plate(x,y,30,24,slate,ruby if i else jade)
    if dz>-.5:
        for s in (-1,1): oval(x+13*s,y-4,6,4,hue)
        box(x-22,y+5,45,16 if i else 7,ink,4)
        for j in range(5):
            u=x-19+8*j
            shape(shell,u,y+5,u+6,y+5,u+3,y+(15 if i else 9))
    line(ink,x,y-20,80,17,x+18,20,x+23,31,w=5)
    plate(x+23,31,8,8,orange if i else sea,hue)


def dressing(layer,i):
    # Surface rosettes only. These never introduce traversability changes.
    mid,hi=[(jade,mint),(sea,light),(jade,mint),(sea,violet),(ruby,orange),(slate,gold)][layer]
    for j in (-1,1,0):
        if (i==1 and j==1) or (i==2 and j==-1): continue
        x=64+j*30
        plate(x,109-abs(j)*6,28,8,slate,mid)
        for k in (-1,1):
            u=x+k*9
            y=101-abs(j)*6
            h=33+((i*13+j*19+k*8)%43)
            if layer==0 and i==3:
                line(ink,u,y,u+k*6,y-h//2,u,y-h,w=10)
                line(ruby,u,y,u+k*6,y-h//2,u,y-h,w=6)
                for a in (-1,1):
                    line(rose,u,y-h//2,u+10*a,y-h//2-6,u+11*a,y-h//2-14,w=4)
                    oval(u+11*a,y-h//2-14,2,3,shell)
                oval(u,y-h,4,5,gold)
            elif layer==1:
                gem(u,y,12,h,10*k,slate,mid,hi)
                line(white,u+k*6,y-h+12,u+k*3,y-h+25,w=2)
            elif layer==4:
                box(u-9,y-h//2,18,h//2+7,ink,4)
                box(u-6,y-h//2,11,h//2+4,slate,3)
                plate(u,y-h//2,10,6,ruby,orange)
                for a in range(3): oval(u+k*(a%2)*4,y-h//2-9-a*10,3-a,4-a,gold)
            elif layer==5:
                box(u-9,y-h,19,h,ink,5)
                box(u-6,y-h+3,13,h-5,steel,3)
                for a in range(3): box(u-6,y-h+8+a*6,10-a*2,3,hi if a==i%3 else ink)
                box(u-7,y-7,15,7,mid)
            else:
                tip=u+k*6
                line(mid,u,y,tip,y-h//2,u,y-h,w=5)
                for a in range(4):
                    z=y-a*h//5
                    shape(mid,tip,z,tip+k*14,z-17,tip+k*12,z-5,tip,z+5)
                    line(hi,tip,z,tip+k*11,z-12,w=2)
                if layer==0:
                    plate(u,y-h,7,9,sea,rose)
                    oval(u-2,y-h-2,3,4,shell)
                elif layer==3:
                    plate(u,y-h,12,6,ruby,violet)
                    box(u-8,y-h+3,15,3,light)
                else:
                    gem(u,y-h+7,6,17,k*5,jade,mint,gold)
    for j in range(6):
        x=28+j*15
        plate(x,110+j%2*5,10,5,slate,mid)
        oval(x-1,108+j%2*5,2,1,hi)


def effect(kind,i):
    for j in range(7):
        a=j*2*pi/7+.3
        r=5+i*4+(j%2)*4
        x=32+round(r*sin(a))
        y=32+round(r*cos(a))
        if kind==4:
            y=50-i*8+j%3*4
            q=2+j%3
            p.d.ellipse((x-q,y-q,x+q,y+q),outline=light)
            oval(x-1,y-1,1,1,white)
        elif kind==2:
            line(shell,x,y,x+3,y-4,w=3)
            line(orange,x,y,x+3,y-4)
        elif kind==3:
            shape(mint,x-3,y+4,x-3,y,x+4,y-4,x+2,y+3)
            line(light,x-2,y+3,x+3,y-3)
        else:
            line(gold,x,y,32+round((r-6)*sin(a)),32+round((r-6)*cos(a)),w=3)
            if i<4: star(x,y,white)
    if kind==1 and i<3: oval(32,32,7-i*3,7-i*3,white)


if __name__=='__main__':
    p.ink=rig.ink=wild.ink=skills.ink=ink
    guardians()
    for path in sorted(out.glob('npc_*.png')): rig.npc(path.stem)
    for path in sorted(out.glob('patrol_*.png')): wild.patrol(path.stem[7:])
    for path in sorted(out.glob('fauna_*.png')): rig.wildlife(path.stem[6:])
    for path in sorted(out.glob('wild_creature_*.png')):
        def creature(d,i):
            wild.beast(path.stem[14:],d=d,f=i)
            cell=p.im
            p.new(96)
            p.im.paste(cell,(8,13))
        atlas('turn_'+path.stem[14:],(96,96),4,creature)
    atlas('turn_bug',(128,128),4,beetle)
    atlas('turn_lantern',(160,136),2,predator)
    for layer in range(6):
        atlas('bank_'+str(layer),(128,128),4,lambda d,i: dressing(layer,i),1)
    for kind in range(1,5):
        atlas('burst_'+str(kind),(64,64),6,lambda d,i: effect(kind,i),1)
