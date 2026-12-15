"""STARLiT B. Draw the living canopy kit directly on pixel grids.
Coordinates are local to each creature, never to their collision volumes.
Run from the project root. Shared colour and line vocabulary in paint_studies.
"""
from math import sin, cos, pi
from pathlib import Path
from PIL import Image
import paint_studies as p
p.palette(True)
from paint_studies import box, oval, line, star, shape, ink, slate, steel, white, shell, gold, light, glass, sea, orange

out=Path('assets/sprites/studies/B')
rose='#e57687'
ruby='#ab416b'
violet='#c17af3'
mint='#50d6bc'
jade='#256275'

def finish(name):
    p.im.save(out/(name+'.png'))

def gem(x,y,w,h,tilt,dark,mid,hi):
    # Asymmetrical prismatic cuts with a dark socket at the base.
    a=x+tilt
    shape(ink,x-w,y-3,x-w,y-h*.62,a,y-h,x+w,y-h*.65,x+w,y-5,x,y)
    shape(dark,x-w+2,y-5,x-w+2,y-h*.61,a,y-h+4,x+w-2,y-h*.64,x+w-2,y-6,x,y-3)
    shape(mid,x,y-5,x-2,y-h*.54,a,y-h+4,x+w-2,y-h*.64,x+w-4,y-10)
    shape(hi,x-w+2,y-h*.61,a,y-h+4,x-2,y-h*.54)
    line(hi,x-2,y-h*.54,x,y-9)
    line(white,a,y-h+4,x+w-3,y-h*.64)

def plate(x,y,w,h,body,shine):
    oval(x,y,w,h,ink)
    oval(x,y-1,w-2,h-2,body)
    oval(x-1,y-3,w-4,max(1,h-5),shine)
    line(shell,x-w//2,y-h+3,x-1,y-h+2)

def guardian(gid,pose,stance=None,heading=4):
    # Every pose shares (112,176). Both hands wind up before the attack.
    p.new(224)
    warn=pose=='telegraph'
    down=pose=='defeated'
    rage=pose=='enraged'
    hit=pose=='attack'
    body,trim,core={'vespara':('#743064','#cd557d',gold),
                    'kryolith':('#423a85','#658ae7',light),
                    'neravoss':('#214266','#379698','#96fcad')}[gid]
    if warn or rage: core='#fff585'
    if rage: trim='#ff604a'
    y=84+{'idle_02':-4,'telegraph':-13,'attack':15,'enraged':-9,'defeated':50}.get(pose,0)
    if stance: y = stance[0]
    yaw=sin(heading*pi/4)
    rear=heading in (7,0,1)
    look=round(20*yaw)
    face=112+look
    for side in (-1,1):
        def x(n): return 112+round(n*side*(1-.26*abs(yaw)-.08*yaw*side))
        elbow=y+(25 if hit else -7)
        if gid=='vespara':
            for j in range(3):
                tip=x(94-j*14)
                knee=elbow+j*12
                for c,w in [(ink,14),(body,9),(trim,4)]:
                    line(c,x(23),y+12,tip,knee,tip+side*5,165-j*2,w=w)
                plate(tip,knee,8,8,body,core)
            h=5 if warn else 3
            shape(ink,x(12),y-7,x(93),y-64-h,x(78),y-7,x(24),y+19)
            shape(trim,x(24),y-8,x(88),y-57-h,x(74),y-10,x(37),y+6)
            line(core,x(39),y-9,x(80),y-45-h,x(62),y-8,w=2)
            for j in range(3): oval(x(48+j*10),y-12-j*6,3,4,core)
        elif gid=='kryolith':
            for j in range(3):
                gem(x(32+j*19),y+26+j*7,21,64+(2-j)*13,side*(7+j*4),body,trim,core)
            plate(x(29),158,24,17,body,trim)
        else:
            for j in range(3):
                r=98-j*10
                shape(ink,x(20),y,x(r),y-44+j*30,x(r-13),y+16+j*23,x(12),y+45)
                shape(trim,x(28),y,x(r-4),y-38+j*30,x(r-17),y+12+j*23,x(12),y+38)
                line(core,x(39),y+j*11,x(r-9),y-30+j*30,w=2)
            line(ink,x(13),y+9,x(24),y+45,x(63),168,x(85),147,w=10)
            line(core,x(13),y+9,x(24),y+45,x(63),168,x(85),147,w=3)
    if not down:
        for i in range(3):
            plate(112,152-i*19,24+i*6,16,body,trim)
            box(102,148-i*19,20,5,core,2)
    for s in (-1,1):
        u=112+s*(74 if warn else 60 if not hit else 42)
        v=56 if warn else min(149,y+(47 if hit else 33))
        if stance:
            dx,v=stance[1 if s<0 else 2]
            u=112+s*round(dx*(1-.22*abs(yaw)))+round(look*.57)
            v+=round(s*yaw*7)
        line(ink,112+s*22,y+16,u,v,w=26)
        line(body,112+s*22,y+16,u,v,w=19)
        plate(u,v,21,21,body,trim)
        if gid=='kryolith':
            for j in [-1,0,1]:
                gem(u+j*11,v+17,8,33-j*3,4*s,body,trim,core)
        else:
            t=-1 if warn else 1
            shape(ink,u-s*19,v,u+s*22,v-4*t,u+s*18,v+t*28,u-s*9,v+t*44,u+s*1,v+t*19)
            shape(core,u-s*12,v,u+s*19,v,u+s*14,v+t*26,u-s*3,v+t*37,u+s*6,v+t*18)
        if warn and not stance:
            star(u,v-26,white)
            line(gold,u-6,v-31,u-13,v-43,w=3)
            line(gold,u+5,v-31,u+12,v-43,w=3)
    plate(112,y,42,36,body,trim)
    for s in [-1,1]:
        u=112+s*round(27-9*abs(yaw))+look//2
        gem(u,y-5,12,44,s*14,body,trim,core)
    if rear:
        for j in range(3):
            plate(112-look//3,y-12+14*j,30-j*5,12,body,trim)
            line(core,99-look//3,y-13+14*j,112-look//3,y-9+14*j,125-look//3,y-13+14*j,w=3)
    else:
        oval(face,y+6,34-abs(look)//2,19,ink)
    for s in [-1,1]:
        if rear or s*yaw<-.9: continue
        u=face+s*round(17-10*abs(yaw))
        for j in range(2 if gid=='vespara' else 1):
            oval(u+s*j*10,y+6-j*5,6-j*3,2 if down else 9-j*5,core)
            if not down: oval(u+s*j*10,y+4-j*5,2,3,white)
    gem(face,y-3,11,32,look//3,body,core,white)
    if gid=='neravoss':
        tip=112+look+(-34 if look<0 else 34)
        line(ink,112,y-34,112+look,y-61,tip,y-62,tip,y-56,w=5)
        plate(tip,y-51,8,10,sea,core)
    if warn or rage:
        for j in range(4):
            for s in (-1,1):
                line(core,112+s*(33+j*5),y+28+j*4,112+s*(39+j*5),y+20+j*4,w=2)
    if not stance: finish('guardian_'+gid+'_'+pose)

def stone(name,shades):
    p.new(106)
    for u,v,w in [(24,85,20),(73,82,24),(51,90,33)]:
        plate(u,v,w,12,slate,steel)
    for x,y,w,h,t in [(28,84,13,50,-10),(70,78,16,61,13),(49,91,19,84,4),(78,92,10,34,7),(31,97,9,29,-3)]:
        gem(x,y,w,h,t,*shades)
    for x,y in [(18,34),(61,27),(80,65)]: star(x,y,white)
    finish(name)

def plants():
    p.new(80)
    for s in [-1,1]:
        for j in range(3):
            u=40+s*(14+j*8)
            v=25+j*9
            shape(ink,39,74,u,v,u+s*5,v+17,u,v+27)
            shape(jade,41,70,u,v+3,u+s*3,v+17,u,v+23)
            line(mint,40,70,u,v+8)
        for j in (0,1):
            u=40+s*(8+j*13)
            v=10+j*9+(3 if s>0 else 0)
            line(ink,40,74,u,v,w=5)
            line(mint,40,72,u,v,w=2)
            plate(u,v,6,8,sea,light)
            star(u,v-3,white)
    finish('reed')
    p.new(80)
    for x,y,w in [(22,52,20),(58,49,19),(40,62,24)]:
        plate(x,y,w,9,jade,mint)
        shape(jade,x,y,x+6,y-6,x+13,y-5)
    for s in [-1,1]:
        for j in range(2):
            gem(40+8*s*j,52,9,26-5*j,s*(3+j*7),ruby,rose,shell)
    star(40,39,gold)
    finish('lily')
    p.new(56)
    for s in [-1,1]:
        shape(ink,28,32,28+s*24,6,28+s*22,29,28+s*13,36,28+s*18,50,28,42)
        shape(sea,28,31,28+s*22,11,28+s*19,27,28,39)
        line(light,28,36,28+s*17,19,28+s*12,28,w=3)
        oval(28+s*11,39,4,5,rose)
        line(gold,28,26,28+s*7,14)
    plate(28,31,6,10,jade,light)
    finish('butterfly')
    p.new(64)
    for y,w,h,c in [(58,14,4,ink),(56,10,3,steel),(31,3,25,ink),(30,1,25,steel)]:
        oval(32,y,w,h,c)
    box(22,10,21,22,ink,4)
    box(25,11,15,16,ruby,2)
    box(27,12,11,14,gold,2)
    star(32,19,white)
    shape(ink,16,12,32,1,48,12)
    line(rose,23,9,32,3,41,9,w=2)
    finish('lantern')

def npc(name):
    faction,role=name.split('_')[1:]
    body,trim,eye={'ashen':(ruby,rose,gold),'verdari':(jade,mint,light),
                   'nymari':(sea,'#64adff',light),'kharuun':('#a84b34',orange,gold)}[faction]
    sheet=Image.new('RGBA',(80*4,120*8))
    for v in range(8):
        dx=round(10*sin(v*pi/4))
        for i in range(4):
            p.new(80,120)
            y=42-(i%2)*2
            for s in [-1,1]:
                k=s*[0,1,0,-1][i]
                u=40+s*10+round(dx*.8*k)
                h=110-round(6*max(0,k))
                box(u-7,h-32,15,37,ink,4)
                box(u-5,h-4,11,5,steel,2)
                box(u-5,h-8,11,3,trim)
            shape(ink,19,y+9,61,y+9,72,98,40,105,8,98)
            shape(body,22,y+11,58,y+11,68,95,40,100,12,95)
            line(trim,14,91,40,97,66,91,w=4)
            box(35+dx,y+15,9,38,ink,2)
            for j in range(3): box(38+dx,y+27+j*6,3,3,gold)
            for s in (-1,1):
                u=40+s*20
                plate(u,y+24,10,13,slate,trim)
            plate(40,y,26,25,body,trim)
            if faction=='verdari':
                for s in [-1,1]:gem(40+s*15,y-8,10,24,s*12,jade,mint,shell)
            if faction=='nymari':
                for s in [-1,1]:plate(40+s*24,y+1,9,16,sea,light)
            if faction=='ashen':
                box(16,y-15,48,10,ink,5)
                line(orange,23,y-12,57,y-12,w=2)
            if faction=='kharuun':
                for s in [-1,1]:gem(40+s*16,y-8,8,26,s*6,ruby,gold,shell)
            # Faction insignia, mantle and headgear remain readable from the back.
            if faction=='ashen':
                for s in [-1,1]:
                    shape(ink,40+13*s,y+23,40+34*s,y+15,40+30*s,94,40+12*s,88)
                    line(orange,40+29*s,y+24,40+26*s,84,40+19*s,80,w=4)
                line(gold,18,y-11,30,y-15,53,y-15,w=2)
                box(58,y-22,5,16,ink)
                oval(60,y-22,3,3,rose)
            elif faction=='verdari':
                for s in [-1,1]:
                    for j in [1,2]:
                        gem(40+s*j*11,95-5*j,9,24,7*s,jade,mint,light)
                    line(ink,40+22*s,y,40+31*s,13,w=3)
                    plate(40+31*s,14,4,6,ruby,gold)
            elif faction=='nymari':
                for s in [-1,1]:
                    shape(ink,40+18*s,y+6,40+37*s,17,40+31*s,53,40+18*s,56)
                    line(light,40+23*s,42,40+33*s,27,40+29*s,49,w=3)
                    for j in range(3): oval(40+s*(21-j*3),78+j*5,2,2,light)
                plate(40,20,7,8,sea,light)
            else:
                for s in [-1,1]:
                    box(40+s*24-10,60,20,18,ink,5)
                    box(40+s*24-8,62,16,11,orange,3)
                    line(gold,40+s*19,63,40+s*28,63,w=2)
                box(19,84,42,9,ink)
                box(34,83,12,10,gold,2)
            if v not in [0,1,7]:
                box(22+dx,y-6,36,18,ink,8)
                for s in [-1,1]:box(37+dx+s*7,y-2,5,8,eye,2)
            else:
                box(27+dx,y-4,26,14,slate,4)
                box(34+dx,y+1,12,2,trim)
            if role in ['merchant','smuggler','fisher']:
                box(7,67,25,26,ink,5)
                box(10,69,19,18,steel,3)
                box(16,73,7,5,gold,1)
            elif role in ['engineer','smith','miner','guard']:
                line(ink,17,90,12,52,w=6)
                box(3,49,21,9,slate,2)
                box(4,49,18,3,gold)
            else:
                line(ink,10,103,10,41,w=4)
                plate(10,42,7,9,slate,eye)
            if role in ['elder','scholar','healer','guard']:
                gem(40,33,7,24,0,body,gold,white)
            if role=='healer':
                box(6,36,9,14,slate)
                box(3,39,15,8,slate)
                box(9,36,3,14,mint)
                box(4,41,13,3,mint)
            if role=='fisher':
                line(gold,17,89,8,20,25,14,w=3)
                line(shell,25,14,25,38)
                oval(25,39,3,5,rose)
            if role=='smith':
                box(4,43,23,18,ink,3)
                box(6,46,19,11,rose,2)
                line(gold,9,47,9,55,w=3)
            if role in ['scout','grower','miner','smuggler']: box(14,28,52,6,slate,3)
            # Specialist tools
            if role=='engineer':
                box(6,40,5,14,steel)
                box(15,40,5,14,steel)
            if role=='grower':
                for s in (-1,1): gem(10,45,5,14,5*s,jade,mint,white)
            if role=='scholar':
                box(42,67,24,21,ink,3)
                for j in range(3): box(47,71+4*j,13-2*j,2,light)
            if role=='merchant':
                for j in range(3): oval(13+6*j,86,2,2,gold)
            if role=='guard': box(45,56,7,31,gold,2)
            sheet.paste(p.im,(i*80,v*120))
    sheet.save(out/(name+'.png'))

if __name__=='__main__':
    for gid in ('vespara','kryolith','neravoss'):
        for pose in ('idle_01','idle_02','telegraph','attack','enraged','defeated'):
            guardian(gid,pose)
    for tag,palette in {'cyan':(sea,mint,light),'violet':('#642e98',violet,'#ffc8ff'),
                        'spore':(ruby,orange,gold)}.items():
        stone('vein_'+tag,palette)
    plants()
    for path in sorted(Path('assets/sprites/starlit_4o').glob('npc_*.png')):
        if not path.stem.endswith('_glow'): npc(path.stem)


def workshop(name):
    # Universal six-bolt pedestal. Functional silhouettes are visible above the belt line.
    p.new(128)
    for y,w,h,c in [(100,57,21,ink),(96,55,19,slate),(93,52,17,steel),(91,46,14,glass)]:
        oval(64,y,w,h,c)
    for x in (21,36,53,73,90,105):
        box(x,105-abs(64-x)//5,4,3,gold,1)
    box(21,48,86,49,ink,7)
    box(24,49,80,42,slate,6)
    box(29,54,70,32,glass,3)
    box(31,80,64,3,rose)
    for i in range(4):
        box(36+i*9,89,6,4,light if i<3 else ruby)
    name=name.removeprefix('machine_')
    if name in ('solar_collector','shipyard_terminal','vehicle_workshop'):
        shape(ink,12,63,25,12,108,12,116,63)
        shape(sea,16,60,27,16,105,16,112,60)
        for j in range(5):
            line(light,29+j*18,19,21+j*21,56)
        for j in range(3): line(mint,25,23+j*13,105,23+j*13)
        if name!='solar_collector':
            plate(65,39,23,19,ink,jade)
            if name=='shipyard_terminal':shape(shell,65,22,50,50,65,45,80,50)
            else: plate(64,39,13,13,ink,gold)
    elif name in ('ore_crusher','advanced_assembler','component_fabricator','vertical_item_lift'):
        for x in [23,94]:
            box(x,17,13,62,ink,4)
            box(x+3,19,6,59,steel,2)
            for j in range(5):box(x+3,28+9*j,6,2,gold)
        box(16,12,96,17,ink,5)
        box(21,15,86,7,rose,3)
        for side in [-1,1]:
            u=64+side*(15 if name=='ore_crusher' else 18)
            plate(u,51,17,17,steel,slate)
            for a in range(6):
                oval(u+round(13*cos(a*pi/3)),51+round(13*sin(a*pi/3)),3,3,gold)
            plate(u,51,7,7,ink,light)
        if name=='vertical_item_lift': shape(gold,64,29,47,50,81,50)
        elif name=='advanced_assembler': gem(64,63,12,41,0,ruby,rose,white)
        elif name=='component_fabricator':box(41,25,46,7,shell,2)
    elif name in ('industrial_storage','remote_cargo_depot','cross_layer_cargo_dock'):
        for j in range(1+['industrial_storage','remote_cargo_depot','cross_layer_cargo_dock'].index(name)):
            u=28+(j%2)*20
            v=58-j*24
            box(u,v,54,30,ink,5)
            box(u+3,v+3,48,23,steel,3)
            box(u+4,v+6,45,4,shell)
            for k in (8,39): box(u+k,v,6,28,gold)
            box(u+20,v+11,13,9,glass,2)
            box(u+22,v+13,9,3,light)
    elif name in ('industrial_furnace','ore_smelter','geothermal_generator'):
        for u in ([23,83] if name=='industrial_furnace' else [26,46,80] if name=='geothermal_generator' else [80]):
            box(u,9,19,56,ink,3)
            for j in range(6): box(u+3,13+j*7,13,4,steel)
        plate(62,54,37,29,ruby,slate)
        plate(62,54,27,22,ink,orange)
        for j in range(5):box(44+j*9,36,4,34,ink)
    elif name in ('crystal_resonance_gen','crystal_synthesizer'):
        for x in [40,90]:gem(x,75,17,52,x-64,sea,mint,light)
        gem(65,80,26,72,0,slate,violet,white)
        if name=='crystal_synthesizer':
            for y in (45,55,65):box(30,y,70,3,light,1)
    else:
        fluid={'bio_refinery':mint,'bio_fuel_generator':'#b0ed69','chemical_processor':rose,
               'industrial_battery_bank':light,'emergency_backup_unit':gold}[name]
        for j in range(3):
            u=19+j*31
            h=10+abs(1-j)*9
            box(u,h,29,78-h,ink,8)
            box(u+3,h+3,23,71-h,steel,6)
            box(u+5,h+10,19,58-h,glass,4)
            for k in range(3+j):box(u+7,59-k*8,15,6,fluid,1)
            box(u+8,h+6,12,2,shell)
    finish('machine_'+name)


def wildlife(name):
    sheet=Image.new('RGBA',(320,1280))
    for row in range(16):
        angle=row*pi/4
        dx,dz=sin(angle),-cos(angle)
        alert=row>=8
        hue=orange if alert else light
        for i in range(4):
            p.new()
            y=42-(i%2)*2
            if name=='wetland_moth':
                for s in [-1,1]:
                    u=40+s*(34-i%2*7)-round(dx*4)
                    v=7+[0,8,16,8][i]
                    shape(ink,40,y,u,v,u-3*s,39,40+s*12,60,40,50)
                    shape(sea,40,y,u-4*s,v+6,u-6*s,36,40+s*13,55,40,49)
                    line(hue,40,48,u-7*s,v+12,40+s*17,39,w=3)
                    oval(40+s*13,47,5,5,rose)
                plate(40,y,8,15,slate,mint)
            else:
                for s in [-1,1]:
                    for j in [-1,1]:
                        u=40+j*19+round(s*dx*4)
                        h=64+s*6-round(max(0,j*s*sin(i*pi/2))*6)
                        line(ink,u,y,u+j*5,h,w=9)
                        line(steel,u,y,u+j*5,h-3,w=4)
                plate(40,y,30,22,slate,jade)
                if name=='shard_strider':
                    for j in [-1,1,0]:gem(40+j*15,y+4,11,41-abs(j)*7,8*j,sea,violet,hue)
                else:
                    for j in [-1,1,0]:plate(40+j*15,y-10+abs(j)*6,11,11,jade,mint)
            for s in (-1,1):
                if name=='wetland_moth':
                    line(ink,40,y-4,40+13*s,y-24,w=3)
                    oval(40+13*s,y-24,3,4,hue)
                elif name=='shard_strider':
                    line(hue,40+19*s,43,40+33*s,37,40+32*s,50,w=3)
                else:
                    for j in (1,2): gem(40+10*s*j,41,6,19,7*s,jade,mint,hue)
            u=40+round(dx*(9 if name=='wetland_moth' else 23))
            v=y+round(dz*13)
            if not alert or name!='moss_shellback':
                plate(u,v,12,11,slate,rose if alert else steel)
                if dz>-.5:
                    box(u-9,v-3,19,8,glass,4)
                    for s in [-1,1]:box(u+s*4-1+round(dx*2),v-2,3,5,hue,1)
                else: line(hue,u-6,v-2,u+5,v-2,w=2)
            else: star(40,y,gold)
            sheet.paste(p.im,(80*i,80*row))
    sheet.save(out/('fauna_'+name+'.png'))


if __name__=='__main__':
    for src in sorted(Path('assets/sprites/engineering_4p').glob('machine_*.png')):
        workshop(src.stem)
    for species in ['wetland_moth','shard_strider','moss_shellback']:
        wildlife(species)


def kit():
    # Hand pivot at (9,10) on the established 40 by 16 field rig.
    for i,name in enumerate(['pulse_rifle','plasma_shotgun','arc_blaster','plasma_blade',
                             'crystal_resonance_weapon','tidal_pulse_weapon','venom_pulse_weapon']):
        hue=[gold,rose,light,'#ff936a',violet,'#77cfff','#affc62'][i]
        p.new(40,16)
        box(2,6,17,6,ink,2)
        box(6,9,7,6,ink,2)
        box(7,10,4,4,steel,1)
        box(12,4,13,8,slate,2)
        if i==3:
            shape(ink,11,4,38,1,28,10,11,12)
            shape(hue,12,6,35,3,26,9,12,10)
            box(11,2,3,12,gold)
        elif i in (0,1):
            box(19,4,19,8 if i else 6,ink,2)
            box(20,5,16,2,shell)
            if i:box(20,9,16,2,steel)
            box(12,2,7,2,hue,1)
        else:
            for j in range(3):
                u=20+6*j
                if i==4:gem(u,14,4,13,3,sea,hue,white)
                else:
                    oval(u,7,4,3+(i+j)%3,ink)
                    oval(u,7,2,1+(i+j)%3,hue)
            box(36,4,2,7,steel)
        box(4,6,6,2,rose)
        box(13,6,5,3,hue)
        finish('hand_'+name)
        p.new(40,16)
        box(13,6,5,2,hue)
        finish('hand_'+name+'_glow')
    for i,name in enumerate(['mining_tool','reinforced_mining_tool','plasma_extractor','cutting_tool',
                             'energy_cutter','basic_harvester','advanced_bio_harvester','underwater_mining_tool']):
        p.new(40,16)
        line(ink,2,11,31,5,w=5)
        line(steel,3,11,30,4,w=3)
        line(gold,6,11,13,9,w=2)
        if i<3:
            shape(ink,19,1,30,1,37,14,28,7,22,8)
            shape([light,gold,violet][i],21,2,29,2,34,10,28,5,23,6)
        elif i<5:
            shape(ink,18,3,38,1,30,10,18,10)
            line(rose if i==3 else light,22,8,36,2,w=3)
        else:
            plate(28,7,9,6,slate,[mint,light,violet][i-5])
            box(26,5,5,4,glass,2)
        finish('hand_'+name)
    for key,shades in [('ore_cyan',(sea,mint,light)),('ore_violet',(slate,violet,'#ffc8ff')),('ore_spore',(ruby,orange,gold))]:
        p.new(48)
        gem(14,41,9,23,-6,*shades)
        gem(28,44,13,40,5,*shades)
        star(14,11,white)
        finish('icon_'+key)
    p.new(48)
    box(10,7,28,37,ink,5)
    box(17,4,14,4,steel,1)
    for i in range(3):box(14,12+i*10,20,7,light,1)
    finish('icon_battery')
    p.new(48)
    plate(24,39,17,6,slate,steel)
    box(20,17,9,22,ink,2)
    gem(24,29,12,25,0,sea,light,white)
    star(24,16,gold)
    finish('icon_beacon')


if __name__=='__main__':
    kit()
