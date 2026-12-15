"""Draw five poses per move from the Canopy B rig. Use the original (112,176) pivot."""
from math import cos, sin, tau
from PIL import Image
import paint_canopy as rig
from paint_studies import line, oval, shape, star, ink, white, gold
from paint_canopy import gem, mint, violet, rose, ruby, jade, sea

# Head height, left wrist (distance from centre, height), right wrist.
# Anticipation, gathering, ready, release, follow-through. The feet stay rooted.
STANCES = {
    'vespara': {
        'claw_rush': [(87,(65,93),(64,100)),(94,(78,83),(78,83)),(102,(84,68),(84,68)),
                      (83,(64,130),(64,130)),(92,(46,146),(46,146))],
        'spore_bloom': [(90,(56,89),(56,89)),(82,(60,67),(60,67)),(79,(69,54),(69,54)),
                        (81,(82,95),(82,95)),(87,(83,119),(83,119))],
        'sweeping_claw': [(86,(58,58),(72,95)),(87,(51,51),(81,116)),(91,(42,49),(83,132)),
                          (89,(77,130),(37,106)),(85,(81,145),(56,83))]},
    'kryolith': {
        'crystal_quake': [(87,(63,80),(63,80)),(85,(69,55),(69,55)),(78,(71,33),(71,33)),
                          (106,(60,158),(60,158)),(98,(74,146),(74,146))],
        'crystal_eruption': [(99,(76,121),(76,121)),(93,(70,95),(70,95)),(87,(65,70),(65,70)),
                             (78,(80,43),(80,43)),(82,(83,68),(83,68))],
        'resonance_beam': [(95,(67,112),(67,112)),(86,(56,129),(56,129)),(77,(32,139),(32,139)),
                           (78,(48,139),(48,139)),(83,(63,138),(63,138))]},
    'neravoss': {
        'tidal_charge': [(88,(68,105),(68,105)),(93,(78,80),(78,80)),(97,(84,60),(84,60)),
                         (89,(37,135),(37,135)),(79,(49,122),(49,122))],
        'pressure_pulse': [(86,(54,98),(54,98)),(79,(63,84),(63,84)),(76,(76,73),(76,73)),
                           (84,(84,100),(84,100)),(90,(80,131),(80,131))],
        'current_surge': [(91,(52,68),(52,68)),(91,(73,93),(73,93)),(87,(83,100),(83,100)),
                          (84,(66,118),(66,118)),(78,(35,138),(35,138))]}
}

def arc(x,y,r,start,end,color,width=3):
    points=[]
    for i in range(17):
        a=tau*(start+(end-start)*i/16)
        points.extend((round(x+r*cos(a)),round(y+r*sin(a))))
    line(color,*points,w=width)

def sigil(key,i,stance):
    glow=[rose,gold,white,white,gold][i]
    for sign in [-1,1]:
        dx,y=stance[1 if sign<0 else 2]
        x=112+sign*dx
        if key=='claw_rush':
            for j in range(3):
                u=x+sign*(8*j-9)
                t=-1 if i<3 else 1
                shape(ink,u-6,y,u+6,y,u+sign*5,y+t*(29+j*5))
                line(glow,u,y,u+sign*4,y+t*(23+j*5),w=3)
        if key=='spore_bloom':
            for j in range(5):
                a=j*tau/5+i*.28
                u,v=x+round(15*cos(a)),y+round(15*sin(a))
                oval(u,v,9,9,ink)
                oval(u,v,7,7,ruby)
                oval(u,v-1,4,4,glow)
            oval(x,y,8,8,ink)
            oval(x,y,5,5,mint)
            for j in range(3):
                star(x+sign*(j*11-14),y-27-i*3-j*4,white)
        if key=='crystal_quake':
            for j in [0,1,2]:
                yy=y+(j*8-10)
                line(ink,x-19,yy,x,yy+8,x+19,yy,w=7)
                line(glow,x-17,yy,x,yy+8,x+17,yy,w=3)
            if i>=3:
                for j in range(3):
                    line(gold,x,169,x+(j-1)*21,173+j*3,w=2)
        if key=='crystal_eruption':
            gem(x,y+9,13,[27,39,59,40,52][i],sign*6,rig.jade,violet,glow)
            for j in range(2):
                gem(x+sign*(15-24*j),y+39,7,18,j*5,ink,violet,glow)
        if key=='tidal_charge':
            for j in range(3):
                u=x+sign*(j*5-7)
                line(sea,u,y+11,u+sign*12,y-4,u+sign*16,y-24-j*8,w=5)
                line(white,u,y+9,u+sign*11,y-5,w=2)
        if key=='current_surge':
            for j in range(2):
                arc(x,y,12+9*j,sign*i*.1,sign*(i*.1+.68),[white,mint][j],4)
            line(mint,x,y+12,112+sign*24,150,112,147,w=4)
    if key=='sweeping_claw':
        r=[61,71,84,85,90][i]
        for j,col in [(0,gold),(7,white),(15,rose)]:
            arc(112,83,r+j,.42-i*.09,.62-i*.09,col,4)
    if key=='resonance_beam':
        r=[9,15,22,25,17][i]
        for dr,c in [(5,ink),(1,violet),(-4,white)]:
            w=r+dr
            shape(c,112,139-w,112+w,139,112,139+w,112-w,139)
        line(white,112-r-12,139,112+r+12,139,w=3)
    if key=='pressure_pulse':
        for j in range(2):
            r=[39,50,63,82,95][i]+7*j
            for k in range(6):
                arc(112,106,r,k/6+.01+i*.025,(k+1)/6-.02+i*.025,[mint,white][j],3)

if __name__=='__main__':
    for guardian,skills in STANCES.items():
        for skill,poses in skills.items():
            sheet=Image.new('RGBA',(224*len(poses),224))
            for i,stance in enumerate(poses):
                rig.guardian(guardian,'telegraph' if i<3 else 'attack',stance)
                sigil(skill,i,stance)
                frame=rig.p.im
                l,t,r,b=frame.getbbox()
                assert l>0 and t>0 and r<224 and b<224,(skill,i,frame.getbbox())
                sheet.paste(frame,(i*224,0))
            sheet.save(rig.out/('skill_'+skill+'.png'))
