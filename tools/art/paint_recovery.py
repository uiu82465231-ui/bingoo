"""Canopy B field equipment. Run with Pillow from the Godot project root."""
from math import cos, sin, pi
from PIL import Image
import paint_studies as canvas
from paint_canopy import (box, oval, plate, line, shape, star, ink, slate, steel,
                          gold, shell, light, glass, white, sea, orange, mint,
                          jade, ruby, out, finish)


def pod(stage, pivot):
    # Same ground registration as the three existing stages. One drawn
    # pixel covers four texture pixels to match Lumen at gameplay scale.
    canvas.new(96, 80)
    plate(48, 58, 32, 11, slate, steel)
    plate(48, 54, 29, 10, jade, mint)
    oval(48, 53, 23, 7, ink)
    oval(48, 53, 18, 5, glass)
    if stage != 'open':
        plate(48, 35, 22, 24, jade, sea)
        oval(48, 35, 19, 21, glass)
        oval(48, 34, 16, 19, jade)
        with Image.open(out / 'lumen.png') as atlas:
            pet = atlas.crop((0, 0, 64, 64)).resize((37, 37), Image.Resampling.NEAREST)
            canvas.im.alpha_composite(pet, (30, 17))
        line(light, 32, 30, 34, 23, 40, 18, 45, 17, w=2)
        star(57, 25, white)
        plate(48, 12, 12, 5, steel, shell)
        box(44, 10, 9, 3, mint)
    for side in (-1, 1):
        x = 48 + side * 25
        tip = x + side * {'closed': -5, 'unlatched': 5, 'open': 15}[stage]
        y = {'closed': 21, 'unlatched': 26, 'open': 48}[stage]
        for color, width in [(ink, 11), (steel, 8), (shell, 5)]:
            line(color, x, 55, tip, y, w=width)
        plate(tip, y, 5, 5, slate, mint if stage != 'closed' else gold)
        plate(x, 55, 7, 7, slate, orange)
        box(x-3, 52, 7, 3, gold)
        box(x-5, 59, 11, 7, ink, 2)
        box(x-4, 60, 9, 3, steel)
    box(36, 58, 25, 10, ink, 3)
    for x in [39, 46, 53]:
        box(x, 61, 5, 4, mint if stage != 'open' else jade)
    frame = Image.new('RGBA', (400, 320))
    frame.alpha_composite(canvas.im.resize((384, 320), Image.Resampling.NEAREST),
                          (pivot[0]-192, pivot[1]-276))
    frame.save(out / ('rescue_' + stage + '.png'))


def beacon():
    canvas.new(64)
    plate(32, 47, 21, 8, slate, gold)
    for side in (-1, 1):
        x = 32 + 18 * side
        line(ink, 32, 37, x, 50, w=8)
        line(steel, 32, 37, x, 50, w=5)
        box(x-5, 48, 11, 6, ink, 2)
        box(x-4, 49, 9, 3, orange)
        for offset in (0, 5):
            line(gold, 32+side*(11+offset), 9, 32+side*(15+offset), 14,
                 32+side*(15+offset), 19, 32+side*(11+offset), 24, w=2)
    box(25, 16, 15, 29, ink, 4)
    box(28, 16, 9, 21, steel)
    plate(32, 16, 10, 11, ruby, orange)
    oval(32, 15, 6, 7, gold)
    star(32, 15, white)
    for y in (26, 31):
        line(gold, 27, y+2, 32, y, 37, y+2, w=2)
    box(19, 36, 27, 16, ink, 3)
    box(21, 38, 23, 11, slate, 2)
    box(21, 38, 23, 4, shell, 1)
    box(28, 39, 9, 9, ink, 2)
    box(30, 41, 5, 5, gold)
    canvas.im.resize((256, 256), Image.Resampling.NEAREST).save(out / 'rescue_beacon.png')


def survey_drone(phase):
    canvas.new(192, 160)
    for x in (35, 157):
        for y in (41, 91):
            line(ink, 96, 68, x, y, w=16)
            line(steel, 96, 68, x, y, w=10)
            line(gold, 96, 65, x, y-3, w=3)
            plate(x, y, 33, 15, slate, shell)
            oval(x, y-3, 28, 10, glass)
            oval(x, y-3, 25, 8, mint)
            oval(x, y-3, 22, 6, ink)
            for blade in range(3):
                angle = (blade * 4 + phase) * pi / 6
                line(light, x, y-3, x+21*cos(angle), y-3+6*sin(angle), w=3)
            plate(x, y-2, 7, 5, orange, gold)
    plate(96, 67, 39, 32, slate, steel)
    plate(96, 59, 32, 23, orange, shell)
    shape(ink, 77, 44, 115, 44, 104, 56, 88, 56)
    line(gold, 87, 48, 105, 48, w=3)
    for x in (64, 120):
        box(x, 60, 9, 21, ink, 3)
        box(x+2, 62, 5, 14, mint)
    plate(96, 78, 22, 21, ink, jade)
    oval(96, 77, 17, 16, glass)
    oval(96, 77, 12, 12, sea)
    oval(96, 77, 8, 9, ink)
    oval(93, 73, 4, 4, white)
    star(104, 82, light)
    finish('wild_drone_hd' if phase == 0 else 'survey_rotor_%d' % phase)


if __name__ == '__main__':
    pod('closed', (197, 282))
    pod('unlatched', (196, 282))
    pod('open', (191, 285))
    beacon()
    for frame in range(4):
        survey_drone(frame)
