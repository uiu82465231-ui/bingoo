"""Canopy B dock kit. Run from the project root. 96 px tiles, no resampling."""
import paint_studies as p
out = p.palette(True)
from paint_studies import box, oval, line, shape, star, ink, slate, steel, shell, white, gold, sea, light, glass, orange

mint, teal, rose, brick = '#76f9ca', '#22617a', '#f39385', '#ac4756'


def save(name):
    p.im.save(out / ('dock_' + name + '.png'))


def case(x, y, w, h, tint=steel):
    """Bevel, enamel lip, shadow and two inset fasteners."""
    box(x,y,w,h,ink,5)
    box(x+2,y+2,w-4,h-5,slate,4)
    box(x+2,y+2,w-5,h-10,tint,3)
    box(x+4,y+2,w-9,2,shell,1)
    box(x+2,y+5,2,h-15,rose)
    box(x+5,y+h-10,w-9,2,ink)
    for i in (x+7,x+w-8):
        oval(i,y+7,2,2,ink)
        box(i-1,y+6,2,1,white)


def socket(x,y,r,c):
    for i,col in enumerate([ink,steel,shell,slate,ink,c]):
        oval(x,y,r-i,r-i,col)
    line(white,x-4,y-r+2,x+1,y-r+2)


def foot():
    p.new(96)
    oval(48,87,42,6,'#1d1534a0')
    case(10,69,76,22)
    for x in (16,68):
        box(x,83,12,6,ink,2)
        box(x+1,83,10,2,steel)


def gauge(state):
    # Bar count and symbol remain legible even without colour.
    col = [steel,gold,mint,rose][state]
    box(32,71,32,15,ink,4)
    for i in range(3):
        box(36+i*5,75,3,7,col if i<=state else slate)
    if state == 2:
        line(mint,52,78,55,81,61,75,w=2)
    elif state == 1:
        shape(gold,53,74,60,78,53,82)
    elif state == 3:
        box(55,73,3,6,rose)
        box(55,80,3,3,rose)
    else:
        for x in (53,58):
            box(x,75,3,7,steel)


def chest(ready):
    foot()
    case(6,34,84,48,brick)
    case(5,25,86,26,rose)
    box(10,49,76,4,ink)
    for x in (16,69):
        box(x-2,26,15,54,ink,3)
        box(x,27,11,50,steel,2)
        box(x,28,9,38,gold,2)
        box(x+1,28,6,5,white)
        for y in (38,42,58,62):
            box(x+1,y,9,2,brick)
    case(31,35,34,32)
    box(35,39,26,19,glass,2)
    c = mint if ready else gold
    line(c,39,45,47,42,56,45,56,52,47,55,39,52,39,45,47,48,56,45,w=2)
    box(47,48,2,7,c)
    gauge(2 if ready else 0)


def coil(power):
    foot()
    case(9,16,78,64)
    for x in (19,47):
        box(x-2,10,24,14,ink,4)
        box(x+2,12,16,5,gold,2)
        box(x,19,20,47,ink,5)
        box(x+3,22,14,39,teal,3)
        for y in range(28,57,7):
            box(x+4,y,12,5,light if power else sea)
            box(x+5,y,3,5,white if power else steel)
    case(5,52,85,29,slate)
    for x in (10,65):
        for i in range(3):
            box(x,59+i*4,19,2,ink)
    socket(48,55,17,glass)
    shape(gold,49,44,40,57,47,57,45,66,56,52,49,52,53,44)
    for i in range(4):
        box(74,28+i*5,7,3,mint if power else steel)
    gauge(1 if power else 0)


def pet():
    p.new(96)
    for y,rx,ry,col in [(74,46,17,ink),(72,44,16,slate),(68,45,17,ink),(68,43,15,steel),
                        (67,40,14,shell),(67,37,13,teal),(67,34,12,mint),(67,30,10,glass)]:
        oval(48,y,rx,ry,col)
    for x in (8,77):
        case(x,46,13,31)
        box(x+3,49,7,13,ink,2)
        box(x+4,50,5,9,mint,2)
        star(x+6,48,white)
    for x in (32,44,56):
        box(x,83,8,4,ink)
        box(x,83,7,2,light)
    shape(light,37,62,47,65,58,62,55,68,48,72,40,68)
    oval(48,66,5,4,sea)
    star(48,66,white)


def outpost(kind,state):
    foot()
    hue = {'condenser':light,'material_processor':gold,'bio_reactor':mint,'alloy_furnace':orange}[kind]
    c = hue if state in (1,2) else sea
    case(12,27,72,53)
    if kind == 'condenser':
        for x in (20,70):
            box(x-4,9,10,55,ink,3)
            for y in range(13,53,8):
                box(x-9,y,20,5,ink,2)
                box(x-8,y,16,2,light)
        case(29,14,35,59,sea)
        shape(c,46,22,57,46,55,52,46,58,36,52,35,46)
        star(41,46,white)
    elif kind == 'material_processor':
        case(21,8,54,44)
        for x in range(27,70,10):
            box(x,18,6,28,ink)
            box(x+1,19,2,20,gold)
        case(8,40,80,34)
        for x in (32,62):
            socket(x,54,15,glass)
            for a,b in [(0,7),(7,0),(-7,0),(0,-7)]:
                oval(x+a,54+b,3,3,c)
            oval(x,54,4,4,steel)
    elif kind == 'bio_reactor':
        socket(48,39,31,glass)
        oval(48,40,21,21,teal)
        shape(c,39,54,33,39,43,26,61,23,59,43,51,51)
        line(ink,36,59,52,34,w=2)
        star(36,29,white)
        for i in range(3):
            oval(56+i*3,54-i*5,1,1,light)
    else:
        for x in (18,63):
            case(x,6,16,47,brick)
            box(x+2,13,12,6,ink)
        case(14,29,68,51,brick)
        box(24,39,48,28,ink,4)
        for x in range(29,68,8):
            box(x,43,5,20,c)
            if state==1:
                box(x,52,5,11,gold)
    gauge(state)


def planter(stage):
    foot()
    case(6,49,84,33,teal)
    oval(48,52,40,13,ink)
    oval(48,51,37,10,steel)
    oval(48,51,34,8,glass)
    for x in (27,48,67):
        if stage:
            oval(x,52,4,2,gold)
        if stage>1:
            y = 54-(stage-1)*12
            line(mint,x,53,x,y,w=3)
            for side in (-1,1):
                shape(teal,x,y+7,x+side*11,y-6,x+side*10,y+5,x,y+10)
                line(mint,x,y+8,x+side*10,y-5,w=2)
            if stage==4:
                oval(x,y,7,7,ink)
                oval(x,y,5,5,orange)
                star(x-2,y-3,gold)
    gauge(2 if stage==4 else int(stage>0))


if __name__ == '__main__':
    pet()
    save('pad')
    chest(False)
    save('cargo')
    coil(True)
    save('power')
    gauge(2)
    save('power_full')
    for i,mode in enumerate(('idle','ready')):
        chest(i)
        save('outpost_storage_'+mode)
    for i,mode in enumerate(('idle','active')):
        coil(i)
        save('outpost_power_'+mode)
    for i,mode in enumerate(('idle','active','ready')):
        outpost('condenser',i)
        save('outpost_condenser_'+mode)
    for i,mode in enumerate(('empty','seeded','sprout','growing','ready')):
        planter(i)
        save('outpost_grow_'+mode)
    for kind in ('material_processor','bio_reactor','alloy_furnace'):
        for i,suffix in enumerate(('','_working','_ready','_no_power')):
            outpost(kind,i)
            save(kind+suffix)
