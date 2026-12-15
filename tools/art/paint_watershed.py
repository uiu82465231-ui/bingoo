"""Original Canopy B pixel art. Run from the project root with Pillow.
Companion portraits and movement use the same drawing at different headings.
All local anchors and canvases match the sprites they replace.
"""
import json
from pathlib import Path
from math import sin, cos, pi
from PIL import Image
import paint_studies as p
from paint_canopy import (plate, gem, finish, box, oval, line, shape, star,
                          ink, slate, steel, white, shell, gold, light, glass,
                          sea, orange, rose, ruby, violet, mint, jade, out)
from paint_dock import case, socket, foot, chest, pet, coil

def station(name):
    foot()
    if name in ('feeding_station','companion_rest_pad'):
        pet()
        if name == 'feeding_station':
            for i in range(5):
                plate(28+i*9,56-(i%2)*5,8,8,ruby,orange)
            case(23,57,50,19,rose)
        else:
            for n in range(2):
                x,y=36+n*16,35-n*13
                line(light,x,y,x+9,y,x,y+10,x+9,y+10,w=3)
    elif name in ('creature_habitat','advanced_incubator','breeding_habitat'):
        pair = name=='breeding_habitat'
        plate(48,48,41,37,jade,sea)
        oval(48,49,35,29,glass)
        if name == 'creature_habitat':
            for s in [-1,1]:
                line(mint,47,58,48+21*s,38,48+21*s,30,w=3)
                plate(48+16*s,39,10,7,jade,mint)
            plate(48,56,9,8,rose,gold)
        else:
            for x in ([34,62] if pair else [48]):
                plate(x,48,13 if pair else 18,19 if pair else 23,rose if pair else sea,shell)
                star(x+3,48,gold if pair else mint)
            for y in [35,42,49]:
                box(9,y,5,4,light)
        case(12,66,72,21)
        box(31,72,34,5,glass,2)
        box(32,73,32,2,mint)
    elif name in ('creature_medical_station','emergency_supply_locker'):
        chest(False)
        if name=='creature_medical_station':
            for x in [15,65]:
                case(x,7,16,30)
                box(x+5,14,6,14,mint)
        box(32,32,32,32,ink,5)
        c=mint if name=='creature_medical_station' else rose
        box(44,36,8,24,c)
        box(36,44,24,8,c)
    elif name=='underground_power_relay':
        coil(True)
        for i in range(3):
            box(66,13+i*6,14+i*3,3,gold)
    elif name=='air_purifier':
        case(14,11,68,64,jade)
        for x in [28,67]:
            socket(x,42,18,glass)
            for s in [-1,1]:
                line(mint,x,42,x+s*9,42+s*5,x+s*9,43,w=3)
                line(light,x,42,x-s*5,42+s*9,w=3)
        for y in [63,67]: box(26,y,44,2,ink)
    elif name=='portable_light_beacon':
        case(39,30,18,47)
        case(19,63,58,20)
        socket(48,32,26,light)
        oval(47,30,13,13,white)
        for x in [12,78]: star(x,30,gold)
    else:
        for x in [12,67]:
            case(x,16,17,65)
            for i in range(5): line(gold,x+4,27+i*9,x+12,31+i*9,w=3)
        case(4,7,88,20,ruby)
        if name=='reinforced_support':
            for x in [22,72]: line(ink,x,52,48,20,w=10)
        elif name=='mining_elevator':
            for y in [36,58]: line(mint,34,y+9,48,y,61,y+9,w=4)
        else:
            box(27,27,42,49,glass)
            line(orange,48,27,48,76,w=2)
            for x in (41,54): box(x,44,3,14,gold)
    finish('dock_'+('habitat_' if name in habitats else '')+name)

habitats='feeding_station companion_rest_pad creature_habitat breeding_habitat advanced_incubator creature_medical_station'.split()

def beast(species,role='',tier=0,d=4,f=0):
    """Eight headings with near and far foot pairs out of phase."""
    dx,dz=sin(d*pi/4),-cos(d*pi/4)
    y=44-(f%2)*2
    hue={'combat':rose,'worker':gold,'exploration':mint}.get(role,light)
    color={'magma_shellback':orange,'hollow_grazer':gold,'obsidian_crawler':steel,
           'pale_shellback':shell,'spore_mite':rose,'blind_stalker':violet,
           'root_weaver':mint,'moss_shellback':mint,'defense_drone':gold}.get(species,violet)
    for s in [-1,1]:
        if 'stalker' in species or 'glowfin' in species:
            shape(ink,40,y,40+s*36,y-21,40+s*29,y+10,40,y+12)
            line(color,40+s*18,y,40+s*31,y-12,40+s*28,y+4,w=4)
        elif species=='subterranean_jelly':
            for n in [1,2]:
                x=40+10*s*n
                line(hue,x,40,x+s*4,56,x-s*2,67,x+s*4,74,w=3)
        elif species=='defense_drone':
            plate(40+26*s,y-7,11,17,slate,steel)
            box(36+26*s,y-10,8,8,hue)
        else:
            for j in ([-1,0,1] if 'crawler' in species or 'weaver' in species else [-1,1]):
                x=40+19*s+j*6
                h=64+j*6-round(max(0,j*s*sin(f*pi/2))*7)
                line(ink,x,y,x+6*s,y+8,x+4*s,h,w=8)
                line(steel,x,y,x+6*s,y+8,x+4*s,h-3,w=3)
    plate(40,y,26,21,slate,jade if color==mint else steel)
    if 'stalker' in species:
        line(ink,42,y,40,15,55,10,63,18,w=5)
        plate(63,19,8,8,color,hue)
    elif 'shellback' in species or species in ['subterranean_jelly','spore_mite']:
        for j in [-1,1,0]:
            plate(40+j*15,y-10+abs(j)*6,12,16,slate,color)
            star(40+j*15,y-12+abs(j)*6,hue)
    elif species=='hollow_grazer':
        for s in (-1,1):
            line(ink,40+s*13,34,40+s*26,24,40+s*23,6,w=7)
            line(color,40+s*13,34,40+s*26,24,40+s*23,6,w=3)
            line(color,40+s*26,24,40+s*34,13,w=3)
    elif species=='root_weaver':
        for j in [-1,1,0]:
            line(mint,40+j*8,y,40+j*16,25,40+j*13,12,w=4)
            plate(40+j*13,16,7,9,jade,gold)
    elif species not in ['defense_drone','cave_glowfin']:
        for j in [-1,1,0]:
            gem(40+j*14,y,10,39-abs(j)*9,j*8,slate,color,hue)
    if role:
        for s in [-1,1]:
            x=40+s*23
            if role=='combat': gem(x,49,9,28+9*tier,s*6,ruby,rose,gold)
            elif role=='worker':
                box(x-9,30,18,22,ink,3)
                box(x-7,32,14,18,orange,2)
                for i in range(1+tier): box(x-5,36+i*6,10,3,glass)
            else:
                line(ink,x,37,x+s*6,23-7*tier,w=5)
                plate(x+s*6,23-7*tier,6,7,sea,mint)
        if tier: line(gold,23,44,40,50,57,44,w=3)
    x=40+round(dx*21)
    v=y+round(dz*13)
    plate(x,v,13,11,slate,color)
    box(x-10,v-3,21,9,glass,4)
    if dz>-.5 and species!='blind_stalker':
        for s in [-1,1]: box(x+round(dx*3)+s*5-1,v-1,3,5,hue,1)
    else: line(hue,x-6,v,x+5,v,w=2)

def critters():
    species=json.loads(Path('data/definitions/creatures_4l.json').read_text())['species']
    for key,v in species.items():
        if Path('assets/sprites/underground_4k/creature_'+key+'.png').exists():
            p.new(96)
            beast(key)
            tile=p.im
            p.new(96)
            p.im.paste(tile,(8,13))
            finish('wild_creature_'+key)
        for role,tiers in (v.get('evolution_tree') or {}).items():
            for tier,info in enumerate(tiers):
                sheet=Image.new('RGBA',(320,640))
                for d in range(8):
                    for f in range(4):
                        p.new(80)
                        beast(key,role,tier,d,f)
                        sheet.paste(p.im,(80*f,80*d))
                sheet.save(out/('form_'+info['form_id']+'.png'))

def strata(name,cracked):
    p.new(96)
    color={'soft_sediment':rose,'basalt_wall':steel,'ancient_root_barrier':mint,
           'crystalline_barrier':violet,'reinforced_alien_wall':orange}[name]
    for i in range(4):
        y=11+19*i
        join=[42,58,31,49][i]
        for a,b in ((6,join),(join,90)):
            box(a,y,b-a,22,ink,5)
            box(a+2,y+2,b-a-4,17,slate,4)
            box(a+3,y+2,b-a-6,6,steel,3)
            line(color,a+5,y+3,b-6,y+3,w=2)
    if name=='crystalline_barrier':
        for x in [23,69,48]: gem(x,84,16,71-abs(48-x),round((x-48)*.65),sea,violet,light)
    if name=='ancient_root_barrier':
        for x in [18,40,65]:
            line(ink,x,8,x+14,32,x-5,69,x+6,89,w=12)
            line(jade,x,9,x+14,32,x-5,69,x+6,89,w=7)
            line(mint,x,10,x+14,32,x-5,69,w=2)
    if name=='reinforced_alien_wall':
        for x in [15,62]: case(x,10,19,77)
        socket(48,48,19,gold)
    if cracked:
        for a in [(58,9,38,36,59,53,35,89),(58,53,74,45,87,49),(39,36,21,47,8,40)]:
            line(ink,*a,w=8)
            line(gold,*a,w=2)
    finish('wild_wall_'+name+('_cracked' if cracked else ''))

def sentinel(pose,heading=None):
    p.new(160)
    charge=pose in ('telegraph','attack')
    dead=pose=='defeated'
    y=117 if dead else 74
    hue=steel if dead else gold if charge else mint
    if pose=='shield':
        for r,c in [(77,sea),(74,mint),(71,glass)]:
            p.d.ellipse((80-r,80-r,80+r,80+r),outline=c,width=2)
    for s in [-1,1]:
        x=80+50*s
        h={'telegraph':36,'attack':113,'defeated':133}.get(pose,84)
        line(ink,80,y,x,h,w=20)
        line(steel,80,y,x,h,w=12)
        case(x-19,h-21,38,45,ruby if charge else jade)
        socket(x,h,16,hue)
        if charge:
            star(x,h,white)
            for i in range(3): box(x-12+i*10,h-30,4,8,orange)
        if not dead: gem(80+28*s,y-5,13,56,11*s,slate,rose,hue)
    plate(80,y,38,34,slate,steel)
    yaw=round(20*sin((heading or 0)*pi/4))
    if heading in (7,0,1):
        for j in range(4):
            box(59+yaw//3,y-17+10*j,42,7,ink,3)
            box(64+yaw//3,y-16+10*j,29,2,hue)
    else:
        socket(80+yaw,y,29-abs(yaw)//3,glass)
        gem(80+yaw,y+19,13,38,yaw//4,jade,hue,white)
    if not dead:
        for i in (-1,0,1):
            gem(80+i*15,137-abs(i)*10,8,22,0,jade,sea,hue)
    if heading is None: finish('wild_aethron_'+pose)

def gear():
    for name in habitats+'portable_light_beacon underground_shelter air_purifier reinforced_support mining_elevator emergency_supply_locker underground_power_relay'.split():
        station(name)
    for name in ['descent_shaft','ancient_console','ancient_door']:
        foot()
        if name=='descent_shaft':
            for y,r,c in [(68,42,ink),(65,39,steel),(64,36,gold),(64,32,glass)]: oval(48,y,r,14,c)
            for x in [31,59]: case(x,14,12,60)
            for y in range(22,70,11): box(37,y,27,4,gold,1)
        else:
            case(13,9,70,72,jade)
            if name=='ancient_door':
                box(45,12,6,64,ink)
                socket(48,49,18,gold)
            else:
                box(20,21,56,36,glass,5)
                for i in range(4): box(26,26+6*i,35-4*i,3,mint)
                case(6,59,84,19,steel)
        finish('wild_'+name)
    for wt in ['soft_sediment','basalt_wall','crystalline_barrier','ancient_root_barrier','reinforced_alien_wall']:
        for cracked in [False,True]: strata(wt,cracked)
    for pose in ['idle','telegraph','attack','defeated','shield']: sentinel(pose)
    from paint_recovery import survey_drone
    for phase in range(4):
        survey_drone(phase)


def reef():
    p.new(96,72)
    shape(ink,40,34,6,8,11,37,6,58)
    shape(mint,36,34,10,16,16,34,10,52)
    plate(54,36,32,19,jade,sea)
    for x in (36,45,54): line(light,x,23,x+6,35,x,48,w=2)
    oval(71,33,7,7,ink)
    star(72,32,gold)
    finish('wild_uw_glowfin')
    for tuck in [False,True]:
        p.new(128,112)
        if not tuck:
            for x in [30,76]: plate(x,83,13,12,jade,mint)
            plate(100,71,20,16,sea,mint)
            oval(107,70,6,6,ink)
            star(107,70,gold)
        plate(57,67,48,29,slate,sea)
        for j in (1,-1,0):
            plate(57+25*j,46+8*abs(j),20,25,jade,mint)
            gem(57+25*j,55+8*abs(j),8,21,0,sea,light,white)
        finish('wild_uw_shellback'+('_tuck' if tuck else ''))
    for warn in [False,True]:
        p.new(160,136)
        c=rose if warn else mint
        shape(ink,63,63,12,21,22,65,7,97)
        line(c,17,31,34,62,13,92,w=5)
        plate(86,67,53,32,slate,sea)
        line(ink,85,44,97,14,128,10,137,24,w=6)
        plate(139,28,11,10,orange if warn else sea,c)
        for i in [0,1,2]: line(c,55+10*i,51,68+10*i,77,w=4)
        oval(112,58,10,8,ink)
        star(113,58,c)
        if warn:
            shape(ink,100,77,150,65,142,94,110,89)
            for x in [114,125,136]: shape(shell,x,75,x+8,73,x+5,84)
            for x in [43,64,85]: gem(x,46,11,32,-13,ruby,rose,gold)
        finish('wild_uw_lantern_stalker_'+('warn' if warn else 'calm'))
    p.new(192,128)
    for s in [-1,1]:
        shape(ink,96,34,96+s*90,9,96+s*74,54,96,109)
        shape(sea,96,42,96+s*81,15,96+s*70,49,96,99)
        for j in range(3):
            line(mint,96+s*(30+15*j),36-j*4,96+s*(24+15*j),69-j*9,w=3)
    plate(96,66,30,48,jade,steel)
    for x in (80,111): star(x,82,light)
    finish('wild_uw_abyss_manta')
    for name in ['aqua_crystal','deepwater_fiber','luminescent_pearl','pressure_shell','ancient_alloy']:
        p.new(112)
        plate(56,87,47,13,slate,jade)
        if name=='aqua_crystal':
            for j in [1,-1,0]: gem(56+j*20,87,16,77-22*abs(j),16*j,sea,mint,light)
        elif name=='deepwater_fiber':
            for j in range(-2,3):
                x=56+j*14
                y=15+j*j*6
                for w,c in [(13,ink),(8,jade),(3,mint)]:
                    line(c,x,85,x-8,57,x+3,38,x,y,w=w)
        elif name=='ancient_alloy':
            for j in (0,1,2): case(22+j*6,55-15*j,58,26,orange)
        else:
            for j in range(-2,3):
                gem(56+j*8,90,13,57-4*j*j,12*j,slate,violet,shell)
            if name=='luminescent_pearl':
                plate(56,50,26,26,sea,shell)
                star(68,44,white)
        finish('wild_uw_'+name)
    p.new(160,192)
    plate(80,161,70,21,slate,steel)
    for j in [-1,1,0]: gem(80+36*j,166,23,157-53*abs(j),10*j,slate,jade,mint)
    socket(80,99,28,glass)
    star(80,99,gold)
    finish('wild_uw_ancient_signal')


def items():
    # Distinct silhouettes for recipe rows, including consumables and the tool tier.
    for path in sorted(Path('assets/sprites/resources_4j').glob('icon_*.png')):
        name=path.stem[5:]
        p.new(48)
        words=set(name.split('_'))
        if words & {'tool','harvester','extractor','cutter','upgrade'}:
            line(ink,10,41,33,13,w=10)
            line(steel,10,40,33,13,w=5)
            c=gold if words & {'advanced','reinforced','deep'} else mint
            if 'harvester' in words:
                plate(30,16,13,13,jade,c)
                oval(33,12,9,9,ink)
            else:
                line(ink,10,13,28,12,38,23,39,33,w=9)
                line(c,10,12,28,11,38,23,39,33,w=4)
            if 'energy' in words or 'plasma' in words: star(17,29,light)
            if 'upgrade' in words: line(gold,28,40,35,33,42,40,w=3)
        elif words & {'fiber','filament','weave','tissue','wood','timber'}:
            c={'alien_wood':rose,'treated_timber':orange,'root_fiber':gold,'bio_filament':mint,
               'fiber_weave':violet,'luminous_tissue':light}[name]
            for x in [8,16,24]:
                line(ink,x,34,x+14,11,w=10)
                line(c,x,34,x+14,11,w=6)
                line(white,x,31,x+6,21)
            line(slate,12,16,34,30,w=6)
            line(shell,12,16,34,30,w=2)
        elif words & {'filter','cell','module','lamp','canister','circuit','tech'}:
            case(8,6,32,38,jade if 'filter' in words else steel)
            c=orange if words & {'thermal','advanced','enhanced'} else light
            if 'filter' in words:
                for i in range(3): box(14,15+i*6,20,3,c)
            elif words & {'circuit','tech'}:
                line(gold,14,14,23,14,23,30,34,30,w=3)
                star(30,17,c)
            elif 'lamp' in words: socket(24,23,14,gold)
            else:
                box(18,14,13,17,c,4)
                box(20,16,3,9,white)
        elif words & {'alloy','plate','shell'}:
            c={'refined_alloy':shell,'void_alloy':violet,'obsidian_alloy':steel,
               'chitin_plate':orange,'shed_shell':mint}[name]
            for i in (2,1,0):
                y=6+i*8
                shape(ink,4,y+8,25,y,44,y+7,43,y+14,22,y+19,4,y+14)
                shape(c,6,y+8,25,y+2,42,y+7,22,y+14)
        elif words & {'dust','sap','resin','cluster'}:
            c=[mint,orange,rose,light,violet][['lumina_sap','spore_dust','mycelium_cluster','cave_crystal_dust','abyssal_resin'].index(name)]
            for x,y in [(12,31),(35,30),(20,17),(25,35)]:
                plate(x,y,9,9,jade,c)
                star(x-1,y-2,white)
        else:
            c=gold if words & {'relic','thermal','ancient'} else violet if words & {'deep','alien','dense'} else mint
            if 'core' in words:
                socket(24,24,20,glass)
                if name=='basalt_core': c=rose
                if name=='relic_core': c=shell
            gem(24,41,14,33,0,sea,c,white)
            if 'prism' in words: gem(12,40,7,21,-5,slate,c,white)
            if 'fragment' in words: star(40,33,gold)
        if name=='proto_tech_fragment': gem(28,36,10,25,3,ruby,rose,gold)
        if name=='plasma_extractor': socket(30,16,12,violet)
        if name=='bio_fuel_cell': line(mint,12,31,24,21,34,31,w=4)
        finish('icon_'+name)


def expedition_icons():
    # Inventory plates use shape first and palette second.
    for pack in ['icons_4v','sandbox_4s','guardians_4r','starlit_night']:
        for path in sorted((Path('assets/sprites')/pack).glob('*.png')):
            if not path.name.startswith(('item_','icon_')): continue
            key=path.stem.split('_',1)[1]
            if key=='ore_spore': continue
            p.new(48)
            c=gold
            if key in ['pulse_rifle','arc_blaster','plasma_shotgun','plasma_blade',
                       'crystal_resonance_weapon','tidal_pulse_weapon','venom_pulse_weapon']:
                c=dict(arc_blaster=light,plasma_shotgun=rose,plasma_blade=orange,
                       crystal_resonance_weapon=violet,tidal_pulse_weapon=sea,venom_pulse_weapon=mint).get(key,gold)
                line(ink,9,39,35,12,w=12)
                line(steel,9,39,35,12,w=7)
                line(c,17,28,40,5,w=6)
                line(white,23,22,39,6,w=2)
                if key=='plasma_blade': line(gold,6,23,24,41,w=4)
                elif key=='plasma_shotgun': line(rose,22,34,43,13,w=5)
                elif key=='arc_blaster': socket(24,24,12,c)
                else: line(ink,20,30,25,40,w=7)
            elif key.startswith('mod_'):
                stat=key[4:]
                socket(24,24,21,glass)
                if stat=='shield': shape(light,14,16,34,16,32,28,24,35,16,28)
                if stat=='mobility':
                    for y in [14,23]: line(gold,15,y+8,24,y,33,y+8,w=3)
                if stat=='env': plate(24,24,10,10,jade,mint)
                if stat=='damage': line(rose,16,31,33,14,29,22,20,24,w=4)
                if stat=='efficiency': shape(gold,26,11,15,26,23,26,21,36,33,20,26,20)
                if stat=='mining':
                    line(steel,16,33,29,18,w=4)
                    line(white,15,17,28,17,34,27,w=3)
            elif key in ['brood_shard','abyssal_shard','titan_shard','resonant_crystal','aqua_crystal','titan_heart_fragment']:
                c={'brood_shard':rose,'abyssal_shard':light,'titan_shard':violet,'resonant_crystal':mint,
                   'aqua_crystal':sea,'titan_heart_fragment':orange}[key]
                for i in [-1,1,0]: gem(24+9*i,41,8,37-abs(i)*14,i*6,slate,c,white)
                if 'shard' in key: star(32,15,gold)
            elif key in ['egg_ember','egg_shard','venom_gland','fruit_forest','luminescent_pearl','wetland_pollen']:
                c=dict(egg_ember=orange,egg_shard=violet,venom_gland=mint,fruit_forest=rose,
                       luminescent_pearl=white,wetland_pollen=gold)[key]
                plate(24,25,16,20 if 'egg' in key else 15,slate,c)
                if 'egg' in key:
                    for x,y in [(16,29),(25,34),(28,21)]: oval(x,y,3,3,ink)
                elif key=='fruit_forest': plate(32,8,10,5,jade,mint)
                else: star(15,16,gold)
            elif key in ['mineral_drink','restorative_broth','water_clean','guardian_energy_capsule','exploration_beacon']:
                c=dict(water_clean=light,mineral_drink=violet,restorative_broth=rose,
                       guardian_energy_capsule=gold,exploration_beacon=mint)[key]
                case(10,11,28,33,steel)
                box(15,6,18,9,ink,2)
                box(17,7,14,4,c)
                box(15,18,18,15,glass,3)
                for y in [20,24,28]: box(17,y,14,2,c)
                if key=='guardian_energy_capsule': socket(24,23,14,gold)
                if key=='exploration_beacon': star(24,4,mint)
            elif key in ['pressure_membrane','leviathan_scale','pressure_shell','reinforced_mineral_plate',
                         'ancient_alloy','sovereign_carapace','abyssal_resonance_tissue','resonant_bio_tissue','deepwater_fiber']:
                c=dict(pressure_membrane=mint,leviathan_scale=sea,pressure_shell=violet,reinforced_mineral_plate=steel,
                       ancient_alloy=gold,sovereign_carapace=rose,abyssal_resonance_tissue=light,
                       resonant_bio_tissue=orange,deepwater_fiber=jade)[key]
                for x in [10,23,36]: gem(x,41,9,36-abs(23-x),0,slate,c,shell)
                if 'tissue' in key or 'fiber' in key: line(white,6,28,24,33,42,28,w=2)
            else:
                case(4,12,40,31,steel)
                box(6,17,36,4,gold)
                if key=='trail_ration': plate(24,27,14,9,ruby,orange)
                elif key=='companion_feed_pack':
                    for x in [14,24,34]: plate(x,21,5,5,sea,mint)
                    plate(24,31,9,6,jade,mint)
                elif key=='guardian_trophy_display': gem(24,35,12,32,0,ruby,gold,white)
                elif key=='equipment_rack':
                    for x in [10,20,30]: box(x,6,6,30,orange,2)
                elif key=='repair_terminal':
                    box(20,10,8,26,mint)
                    box(10,20,28,7,mint)
                elif key=='survey_part': socket(24,24,14,sea)
                elif key=='abyssal_supply_pack': box(15,23,18,9,light,2)
                else: socket(24,27,12,orange)
            finish('icon_'+key)


def ember():
    # Match the seven existing action clocks. Keep a single baseline at y=74.
    actions={'idle':4,'follow':6,'work':4,'skill':4,'hit':2,'critical':2,'recovery':3}
    for action,n in actions.items():
        sheet=Image.new('RGBA',(80*n,640))
        for d in range(8):
            dx,dz=sin(d*pi/4),-cos(d*pi/4)
            for f in range(n):
                p.new()
                y=45-(f%2)*2
                if action=='critical': y=57
                if action=='recovery': y=57-f*6
                if action=='work': y+=4*(f%2)
                for s in (-1,1):
                    for k in [-1,1]:
                        x=40+s*18+k*5
                        lift=round(max(0,s*k*sin(f*pi/3))*8) if action=='follow' else 0
                        line(ink,x,y,x+s*5,70-lift,w=9)
                        line(ruby,x,y,x+s*5,68-lift,w=4)
                plate(40,y,28,19,ruby,orange)
                for s in [-1,1]:
                    u=40+s*14
                    gem(u,y+3,11,26+(f%2)*3,s*6,ruby,orange,gold)
                if action=='skill':
                    for s in [-1,1]: gem(40+s*19,36,7,22+f*3,s*10,rose,gold,white)
                if action in ('hit','recovery','work'):
                    for s in [-1,1]: star(40+s*26,12+f*4,white if action=='hit' else gold)
                u=40+round(dx*19)
                v=y+round(dz*8)
                plate(u,v,15,11,ruby,rose if action=='hit' else orange)
                box(u-11,v-4,23,10,glass,4)
                if dz>-.5:
                    for j in [-1,1]:
                        box(u+round(dx*3)+j*5-2,v,4,1 if action=='critical' else 4,gold)
                else: box(u-6,v,12,2,orange)
                sheet.paste(p.im,(80*f,80*d))
        sheet.save(out/('ember_'+action+'.png'))


def patrol(kind):
    # Rows follow camera heading. Row group two is only used while winding up.
    sheet=Image.new('RGBA',(384,1536))
    for row in range(16):
        dx,dz=sin(row*pi/4),-cos(row*pi/4)
        warning=row>=8
        hue=gold if warning else mint if kind=='ancient_defender' else rose
        for f in range(4):
            p.new(96)
            y=46-2*(f%2)
            heavy=kind in ('crystal_warden','ashen_heavy')
            drone=kind=='security_drone'
            for s in (-1,1):
                if drone:
                    plate(48+s*29,y,15,21,slate,steel)
                    box(43+s*29,y-9,10,15,hue,2)
                    continue
                x=48+s*11
                lift=7*max(0,round(s*sin(f*pi/2)))
                box(x-7,59-lift,15,30,ink,4)
                box(x-5,73-lift,11,9,steel,2)
                u=48+s*(31 if heavy else 23)
                v=y-10 if warning else y+6
                plate(u,v,13,18,slate,steel)
                if kind=='crystal_warden': gem(u,v+9,9,37,s*4,sea,violet,hue)
                elif kind=='ancient_defender': socket(u,v,12,hue)
                else: line(hue,u-8,v,u+7,v,w=3)
            plate(48,y+7,25 if heavy else 19,22,slate,ruby if 'ashen' in kind else jade)
            x=48+round(dx*9)
            v=y-13+round(dz*5)
            if kind=='ashen_scout':
                shape(ink,x-19,v+2,x-11,v-22,x+16,v-13,x+19,v+2)
            plate(x,v,21,17,slate,steel)
            box(x-16,v-5,33,12,glass,4)
            if dz>-.5:
                box(x+round(dx*7)-8,v,16,4,hue,1)
                if kind=='ashen_marksman': socket(x+6,v,9,rose)
            else: box(x-4,v-3,8,6,steel)
            if drone:
                for s in (-1,1):
                    line(ink,48+29*s,36,48+38*s,15,w=5)
                    oval(48+38*s,15,4,4,hue)
                    line(light,48+29*s,69,48+29*s,79-f%2*6,w=3)
            elif kind=='ashen_marksman':
                u=48+round(dx*28)
                line(ink,48,65,u,65+round(dz*21),w=11)
                plate(u,65+round(dz*21),7,6,slate,hue)
            elif kind=='ashen_heavy':
                for s in (-1,1):
                    box(37+s*31,40,22,32,ink,5)
                    for j in range(3): line(orange,41+s*31,46+j*8,54+s*31,51+j*8,w=4)
            elif kind=='ashen_scout':
                line(rose,x-13,v+9,x+10,v+13,x-round(dx*37),59,w=5)
            elif kind=='crystal_warden':
                for j in [-1,1,0]: gem(x+j*12,v-9,7,19,j*5,sea,violet,light)
            else:
                for s in (-1,1):
                    line(gold,x+14*s,v-9,x+25*s,v-13,x+23*s,v-24,w=4)
                gem(x,v-6,6,17,0,jade,mint,white)
            if warning:
                for j in [-1,0,1]: box(46+j*8,5,4,8,gold,1)
            sheet.paste(p.im,(96*f,96*row))
    sheet.save(out/('patrol_'+kind+'.png'))


if __name__=='__main__':
    gear()
    critters()
    reef()
    items()
    expedition_icons()
    ember()
    for kind in ('ashen_scout','ashen_marksman','ashen_heavy','ancient_defender','security_drone','crystal_warden'):
        patrol(kind)
