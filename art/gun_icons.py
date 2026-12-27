"""Draw the twelve side-profile loadout icons with Pillow and NumPy."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui" / "icons"
S = 4
INK = "#111722"

DARK = "#35404c"
STEEL = "#65717d"
SLATE = "#86929b"
LIGHT = "#c1ccd0"
BRASS = "#b69865"
WRAP = "#afa286"
# Lit plane, base tone, shadow plane
HONEY = "#cc925f", "#ad6637", "#723f25"
CHERRY = "#c47f5b", "#984632", "#602d26"
ASH = "#d4b679", "#b58950", "#785139"
WALNUT = "#af7951", "#794431", "#4c2a21"


def start():
    global icon, pen
    icon = Image.new("RGBA", (256*S, 96*S))
    pen = ImageDraw.Draw(icon)


def line(color, width, *points):
    pen.line([round(v*S) for v in points], color, round(width*S*.62), joint="curve")


def poly(color, *points, edge=2):
    pen.polygon([round(v*S) for v in points], color)
    if edge:
        line(INK, edge*.8, *points, *points[:2])


def box(color, x, y, r, b, edge=2, radius=1):
    pen.rounded_rectangle((x*S, y*S, r*S, b*S), radius*S, color, INK, round(edge*S*.53))


def dot(color, x, y, radius, edge=1.5):
    pen.ellipse(((x-radius)*S, (y-radius)*S, (x+radius)*S, (y+radius)*S),
                color, INK, round(edge*S*.55))


def screw(x, y, radius=1.9):
    dot(STEEL, x,y, radius, 1)
    line(INK, 1.2, x-radius*.55,y+.6, x+radius*.55,y-.6)


def save(name):
    # A low relief pass catches the key light along the machined edges.
    pixels = np.asarray(icon, dtype=np.float32).copy()
    rgb = pixels[..., :3]
    wood = (rgb[..., 0] - rgb[..., 2]) > 32
    alpha = icon.getchannel("A")
    height = Image.blend(alpha, icon.convert("L"), .58)
    y, x = np.indices(wood.shape, dtype=np.float32) / S
    noise = np.random.default_rng(1943).standard_normal(x.shape, dtype=np.float32)
    grain = y + .072*x + 1.2*np.sin(.085*x + y*.15) + .5*np.cos(x*.18 - y*.21)
    grain = np.sin(3.4*grain) + .57*np.cos(1.5*grain)
    sheen = np.cos(x*.09 + .05*y) + .52*np.sin(.27*x + .08*y)
    light = np.where(wood, grain*11 + noise*16 + sheen*10, noise*16 + sheen*14)
    for radius, power in ((.54, 1.15), (2.4, 1.8)):
        relief = np.asarray(height.filter(ImageFilter.GaussianBlur(radius*S)), dtype=np.float32)
        dy, dx = np.gradient(relief)
        light += (dy + .35*dx)*S*power
    rgb += np.where(wood, light*.78, light)[..., None]
    im = Image.fromarray(np.clip(pixels, 0, 255).astype("uint8"))
    base = Image.new("RGBA", im.size)
    base.paste("#040910", (0, S), alpha.filter(ImageFilter.GaussianBlur(S)))
    base.paste("#e0e9f2", (0, 0), alpha.filter(ImageFilter.MaxFilter(9)).point(lambda v: v*.42))
    base.paste("#18202b", (0, 0), alpha.filter(ImageFilter.MaxFilter(5)))
    base.alpha_composite(im)
    h = 92 if name == "p08" else (84 if name in ("sten","mp40","stg","mg34") else 76)
    sprite = Image.new("RGBA", (256, 96))
    sprite.paste(base.resize((256, h), Image.Resampling.LANCZOS), (0, (96-h)//2))
    sprite.save(OUT / f"gun_{name}.png")


def tube(x, y, r, h=10, color=STEEL):
    box(color, x, y, r, y+h, 2, 2)
    line(SLATE if color == DARK else LIGHT, 2, x+2, y+2, r-2, y+2)
    if h >= 9:
        line(DARK, 2, x+2, y+h-3, r-2, y+h-3)
    line(SLATE, 1, x+2, y+h-1, r-2, y+h-1)
    for a in (x+4, r-6):
        line(INK, 1, a,y+1, a,y+h-1)
        line(SLATE, 1, a+1,y+1, a+1,y+h-1)


def post(x, y):
    poly(DARK, x-5,y+1, x-2,y-4, x+1,y-4, x+3,y+1, edge=1)
    line(SLATE, 2, x,y-6, x,y-2)
    box(STEEL, x-3,y, x+3,y+8, 1)
    line(SLATE, 1, x-2,y+2, x-2,y+5)


def trigger(x, y):
    path = (x,y, x+3,y+10, x+7,y+12, x+19,y+12, x+23,y+9, x+23,y)
    line(INK, 5, *path)
    line(SLATE, 2, *path)
    line(INK, 4, x+9,y, x+8,y+5, x+11,y+8)


def stock(wood, x=6, y=40, length=69, drop=32, heel=DARK):
    hi, base, low = wood
    a = x+length
    poly(base, x,y, a-31,y-3, a-26,y-2, a-17,y+1, a-10,y, a+3,y-6, a+14,y-6,
         a+14,y+12, a+5,y+13, a-1,y+18, a-6,y+18, a-12,y+14,
         a-17,y+13, a-22,y+14, x+4,y+drop, edge=2)
    poly(low, x+5,y+drop-2, x+4,y+drop-9, a-25,y+11, a-10,y+10, a-6,y+14,
         a+3,y+8, a+8,y+10, a-5,y+18, a-10,y+13, a-22,y+13, edge=0)
    line(hi, 3, x+5,y+3, a-30,y, a-17,y+4, a-7,y+3, a+3,y-3)
    poly(heel, x,y, x+4,y-1, x+7,y+drop-1, x+3,y+drop+1)
    line(LIGHT, 1.5, x+1,y+2, x+4,y+drop-3)
    for dy in (6,drop-7):
        dot(DARK, x+2+dy*.09, y+dy, 1, 0)
    line(low, 1.6, x+9,y+drop-5, a-24,y+12, a-11,y+12)
    line(hi, .9, x+7,y+7, a-28,y+4, a-16,y+7)


def wrap(x, y, base=WRAP):
    poly(base, x,y, x+16,y-1, x+20,y+20, x+4,y+25)
    line("#806947", 2, x+6,y+1, x+10,y+22, x+14,y+20, x+11,y+1)


def bolt(x, y):
    tube(x, y, x+51, 12, SLATE)
    box(DARK, x+11,y+1, x+37,y+10, 1)
    line(LIGHT, 2, x+14,y+3, x+34,y+3)
    line(INK, 6, x+5,y+6, x+1,y+18)
    line(SLATE, 2, x+5,y+6, x+1,y+18)
    dot(STEEL, x+1,y+18, 3.6, 1)
    dot(LIGHT, x,y+16, 1.5, 0)
    screw(x+43,y+6)


def scope(x, y, length, large):
    end = x+length
    h = 10 if large else 7
    for mount in (x+18, end-28):
        box(DARK, mount-3,y, mount+5,35)
    tube(x+7,y-5, end-14,10,DARK)
    box(STEEL, x,y-h+1, x+16,y+h-1, 2, 3)
    line(LIGHT, 2, x+3,y-h+4, x+12,y-h+4)
    poly(STEEL, end-28,y-5, end-17,y-h, end,y-h, end,y+h, end-17,y+h, end-28,y+5)
    line(LIGHT, 2, end-23,y-4, end-15,y-h+3, end-6,y-h+3)
    line(DARK, 3, end-19,y+4, end-5,y+h-3)
    box("#6fb5bf" if large else BRASS, end-4,y-h, end+2,y+h)
    for a in (x+5, x+9, x+13, end-14, end-11, end-8):
        line(INK, 1.5, a,y-h+2, a,y+h-2)
    mid = (x+end)//2 - 3
    box(SLATE, mid-6,y-11, mid+6,y-5)
    dot(STEEL, mid,y, 5.5)
    dot(LIGHT, mid-1,y-1, 2, 0)


def mauser(name):
    # Same action and barrel bands. Different cheek rests and scope silhouettes.
    long = name == "sniper"
    short = name == "scout"
    wood = WALNUT if long else (ASH if short else HONEY)
    hi, base, low = wood
    start()
    tube(133,36, 250,7,DARK)
    post(236,35)
    trigger(78,51)
    stock(wood, y=43, drop=30)
    poly(base, 71,39, 120,37, 127,32, 166,32, 174,38, 211,39, 210,49,
         125,54, 82,54, 72,57)
    poly(low, 77,51, 208,44, 208,48, 123,53, 78,53, edge=0)
    line(hi, 3, 117,42, 167,40)
    line(low, 2.5, 130,45, 158,44)
    box(DARK, 105,52, 124,58)
    for x in [169, 200]:
        box(STEEL, x,37, x+5,50, 1)
        line(SLATE, 2, x+2,39, x+2,47)
    poly(STEEL, 122,34, 126,28, 148,31, 150,34)
    box(DARK, 125,27, 131,32, 1)
    screw(128,31,1.4)
    bolt(72,31)
    dot(DARK, 31,54,4)
    dot(BRASS, 31,54,1.8,0)
    screw(91,49)
    if long:
        poly("#6e7757", 11,41, 17,34, 48,33, 55,39, 49,54, 14,59)
        line("#aec29a", 3, 16,40, 20,37, 46,36)
        for x in (19,41):
            line("#36483e", 5, x,38, x+3,57 if x == 19 else 54)
        scope(53,20,108,True)
    if short:
        wrap(21,41)
        scope(109,22,58,False)
    save(name)


def lee():
    start()
    tube(170,35,248,7)
    trigger(74,48)
    stock(CHERRY, x=8, y=41, length=59, drop=30, heel=BRASS)
    line(CHERRY[2], 4, 21,55, 40,49)
    box(DARK, 62,27, 76,39, 2, 3)
    line(LIGHT, 2, 65,29, 73,29)
    poly(CHERRY[1], 80,37, 133,29, 190,30, 196,34, 225,34, 226,48, 113,55, 82,53)
    poly(CHERRY[2], 114,48, 223,42, 223,47, 110,53, edge=0)
    line(CHERRY[0], 3, 120,36, 137,32, 185,33)
    line(INK, 2, 123,41, 222,39)
    poly(STEEL, 96,51, 128,50, 124,66, 110,74, 99,74)
    line(SLATE, 3, 102,55, 104,69, 110,69, 119,64)
    line(DARK, 3, 112,54, 113,64)
    bolt(69,33)
    box(DARK, 60,32, 68,56)
    box(BRASS, 62,37, 66,50, 0)
    box(DARK, 174,29, 180,51)
    box(STEEL, 217,32, 231,49, 1, 2)
    post(226,32)
    line(LIGHT, 1.5, 219,34, 229,34)
    screw(225,44,2.5)
    screw(177,45)
    screw(89,50)
    save("lee")


def mosin():
    start()
    tube(135,35,251,6,DARK)
    post(239,34)
    stock(ASH, y=44, length=80, drop=26)
    line(INK, 5, 23,56, 39,51)
    trigger(84,50)
    poly(STEEL, 105,48, 136,48, 133,56, 112,70, 106,69)
    line(SLATE, 3, 111,55, 112,64, 127,55)
    poly(ASH[1], 82,38, 137,36, 143,32, 168,32, 179,37, 188,37,
         187,46, 129,51, 83,53)
    line(ASH[2], 4, 124,48, 184,44)
    line(ASH[0], 3, 136,39, 170,37)
    line(WALNUT[2], 3, 139,44, 164,42)
    for x in (155,179):
        box(DARK, x,31 if x == 155 else 35, x+4,47, 1)
    poly(DARK, 125,34, 132,28, 154,31, 151,35)
    screw(133,32)
    screw(91,48)
    tube(77,31,128,11,SLATE)
    box(DARK, 98,33, 119,39)
    line(INK, 6, 94,35, 84,28)
    dot(STEEL, 84,28,3.8)
    dot(LIGHT, 83,27,1.2,0)
    save("mosin")


def g43():
    start()
    tube(127,35,250,8,DARK)
    post(229,35)
    stock(WALNUT, x=7, y=37, length=62, drop=35)
    wrap(20,36)
    trigger(67,48)
    poly(STEEL, 91,47, 120,47, 126,71, 97,76)
    for x in (98,106,114):
        line(DARK, 4, x,52, x+4,70)
        line(SLATE, 2, x-2,54, x+1,69)
    line(INK, 3, 98,74, 125,69)
    poly(SLATE, 59,39, 73,30, 127,30, 130,53, 65,53)
    line(STEEL, 5, 64,49, 128,49)
    box(DARK, 75,33, 108,43, 1, 2)
    line(LIGHT, 2, 80,35, 102,35)
    screw(68,44,2.7)
    screw(114,39)
    box(STEEL, 78,25, 116,31)
    poly(WALNUT[1], 121,30, 188,30, 199,35, 197,45, 127,53, 120,50)
    line(WALNUT[0], 3, 125,33, 187,33)
    line(WALNUT[2], 4, 131,48, 191,42)
    line(INK, 3, 140,41, 168,39)
    box(DARK, 181,29, 190,48)
    poly(DARK, 114,31, 123,22, 142,28, 143,32)
    save("g43")


def shotgun():
    start()
    tube(87,30,249,13,DARK)
    tube(107,42,224,12)
    box(DARK, 207,30, 216,54)
    line(SLATE, 2, 210,32, 210,50)
    dot(BRASS, 240,29,2.2)
    trigger(75,52)
    stock(HONEY, y=38, length=64, drop=36)
    line(HONEY[2], 3, 21,54, 40,48)
    poly(DARK, 65,37, 61,29, 68,27, 79,34)
    poly(STEEL, 62,38, 76,29, 119,29, 119,57, 69,57)
    line(SLATE, 3, 68,38, 78,32, 113,32)
    box(DARK, 82,36, 112,48, 1, 3)
    line(BRASS, 4, 88,42, 105,42)
    screw(73,46,2.6)
    screw(110,53)
    box(HONEY[1], 130,40, 192,62, 2.5, 6)
    line(HONEY[2], 4, 133,57, 188,57)
    for x in range(139,189,8):
        line(HONEY[2], 4, x,44, x,58)
    line(HONEY[0], 2, 135,44, 186,44)
    save("m1897")


def grip(x, y, color):
    poly(DARK, x,y, x+21,y, x+20,y+6, x+16,y+9, x+11,y+27, x+11,y+33,
         x-7,y+30, x-8,y+28, x,y+6)
    poly(color, x+3,y+5, x+16,y+5, x+9,y+30, x-5,y+27, edge=1)
    line(SLATE if color == DARK else HONEY[1], 1.7, x+4,y+6, x-2,y+25)
    for j in range(4):
        line(INK, 1, x+4-j,y+11+4*j, x+12-j,y+13+4*j)
    screw(x+6,y+18,1.7)


def mp40():
    start()
    # Folding strut, long magazine and stepped muzzle.
    line(INK, 9, 11,53, 85,37)
    line(SLATE, 4, 11,53, 85,37)
    poly(STEEL, 6,35, 10,36, 16,47, 16,58, 13,69, 10,69)
    line(LIGHT, 1.4, 8,39, 12,63)
    screw(12,53)
    grip(83,44,WALNUT[1])
    trigger(101,44)
    tube(148,29,249,7)
    tube(183,28,194,9)
    post(235,28)
    box(DARK, 201,35, 224,39)
    poly(DARK, 148,43, 166,43, 169,88, 151,89)
    line(SLATE, 4, 154,47, 156,84)
    line(STEEL, 2, 162,51, 164,84)
    tube(72,23,169,18)
    box(DARK, 97,27, 135,34)
    dot(LIGHT, 102,30,3)
    poly("#795548", 75,38, 154,38, 149,47, 114,49, 83,47)
    line("#ae7860", 2, 84,41, 138,41)
    box(SLATE, 143,24, 170,50, 2, 3)
    line(STEEL, 4, 146,45, 167,45)
    screw(162,38,3)
    screw(149,31)
    screw(132,44)
    box(STEEL, 85,18, 96,24)
    dot(STEEL, 81,38,6)
    screw(81,38,2.8)
    save("mp40")


def sten():
    start()
    # The open, triangular stock and the wide sleeve read at 74 px.
    path = (83,45, 44,45, 27,36, 10,36, 10,76, 87,53)
    line(INK, 10, *path)
    line(SLATE, 5, *path)
    box(STEEL, 6,32, 15,79, 2, 3)
    trigger(99,55)
    box(DARK, 82,43, 127,58, 2, 4)
    tube(72,32,174,18,SLATE)
    line(STEEL, 4, 88,44, 161,44)
    box(INK, 92,37, 119,44)
    box(STEEL, 80,24, 91,33)
    dot(SLATE, 99,38,5)
    poly(STEEL, 121,32, 147,32, 144,67, 124,67)
    box(SLATE, 123,35, 145,52, 2, 2)
    line(LIGHT, 2, 126,39, 142,39)
    line(DARK, 4, 125,60, 143,60)
    tube(161,26,249,30,DARK)
    poly(STEEL, 173,30, 242,30, 242,39, 173,39, edge=0)
    for x in range(184,240,13):
        line(DARK, 4, x,30, x-6,43)
    line(SLATE, 2, 174,30, 242,30)
    box(SLATE, 161,25, 171,57)
    box(SLATE, 239,25, 248,57)
    line(SLATE, 2, 175,50, 234,50)
    poly(DARK, 177,27, 181,17, 186,17, 189,27)
    save("sten")


def stg():
    start()
    grip(83,46, WALNUT[1])
    trigger(100,47)
    # Curved magazine is the main recognition cue.
    poly(STEEL, 119,46, 146,44, 149,57, 156,68, 168,78, 145,90, 131,77, 123,62)
    for x in (124,132,140):
        line(DARK, 3, x,48, x+4,62, x+12,75, x+20,84-(x-124)*.5)
    line(SLATE, 2, 124,55, 129,69, 141,82)
    line(INK, 3, 143,87, 165,76)
    tube(184,32,248,8)
    tube(177,24,224,8, DARK)
    post(222,26)
    box(DARK, 239,30,248,42)
    poly(HONEY[1], 6,23, 49,24, 78,31, 78,48, 58,46, 8,62)
    poly(HONEY[2], 10,54, 56,41, 74,42, 74,47, 57,45, 9,60, edge=0)
    line(HONEY[0], 3, 13,27, 48,27, 66,32)
    line(HONEY[2], 3, 22,43, 42,39, 55,39)
    box(DARK, 6,22,14,63)
    box(STEEL, 69,24,155,50, 2, 3)
    tube(73,21,153,10,SLATE)
    box(DARK, 102,32,142,40)
    dot(SLATE, 108,36,4)
    screw(81,40,3)
    screw(96,37,1.6)
    line(SLATE, 2, 91,44,137,44)
    box(SLATE, 79,14,91,21)
    poly(STEEL, 130,23,139,15,157,15,162,23)
    poly(DARK, 149,22,200,22,201,40,192,46,149,46)
    line(STEEL, 4, 152,26, 197,26)
    for x in (157,169,181):
        box(SLATE, x,32,x+7,40,0,2)
    save("stg")


def mg34():
    start()
    grip(71,43,DARK)
    trigger(88,45)
    # Deployed bipod and cooling jacket retain daylight between them.
    for end in (164,232):
        line(INK, 6, 199,43, end,78)
        line(SLATE, 2.5, 199,43, end,78)
        box(DARK, end-5,77, end+5,81)
    tube(111,29,238,14)
    for x in range(130,228,10):
        box(INK, x,33,x+6,39,0,3)
    post(222,28)
    box(DARK, 195,28,202,47)
    screw(199,43,2.5)
    poly(STEEL, 231,32,240,32,246,29,250,29,250,43,246,43,240,40,231,40)
    line(LIGHT, 2, 235,34,242,34,247,31)
    poly(HONEY[1], 6,21, 14,22, 33,31, 54,31, 53,44, 35,44, 11,57, 6,56)
    line(HONEY[0], 3, 13,25, 34,34, 47,34)
    line(HONEY[2], 4, 11,51, 34,40, 47,40)
    box(STEEL, 6,21,12,57)
    tube(42,26,121,20)
    box(DARK, 57,21,117,48, 2, 4)
    line(SLATE, 3, 61,25, 112,25)
    box(STEEL, 73,16,89,23)
    box(SLATE, 65,31,98,39)
    screw(86,35,2.6)
    screw(63,42)
    dot(DARK, 118,49,17,2)
    dot("#889079", 118,49,13,2)
    dot("#4a564e", 118,49,9,2)
    dot(BRASS, 118,49,3)
    for x,y in ((107,49),(129,49),(118,38),(118,60)):
        dot(STEEL, x,y,1.4,1)
    save("mg34")


def luger():
    start()
    poly(STEEL, 124,23, 148,23, 157,25, 209,25, 209,33, 157,33, 148,35, 124,35)
    line(LIGHT, 2, 148,25, 157,27, 206,27)
    line(DARK, 1.5, 152,33, 208,31)
    poly(DARK, 199,25,203,20,205,20,207,25)
    box(STEEL, 206,24,211,34)
    line(INK, 6, 112,42,137,43,135,54,128,60,108,60)
    line(SLATE, 2, 113,42,137,43,135,54,128,60,108,60)
    line(INK, 5, 118,43,117,49,121,54)
    poly(STEEL, 62,22, 139,22, 139,41, 119,43, 110,48, 86,87,
         51,80, 75,47, 76,40, 59,35)
    poly(WALNUT[1], 82,43, 108,43, 84,82, 58,76)
    line(WALNUT[0], 2, 84,46, 64,74)
    for i in range(5):
        line(WALNUT[2], 1.4, 84+4*i,48, 66+4*i,75)
    for i in range(8):
        line(WALNUT[2], 1.1, 85-2*i,47+3*i, 96-2*i,54+3*i)
    screw(78,72,2.8)
    poly(DARK, 53,76,87,82,84,88,50,81)
    box(DARK, 53,19,126,35, 2, 3)
    line(SLATE, 4, 58,23,123,23)
    box(STEEL, 92,17,115,22)
    dot(DARK, 79,23,9)
    dot(SLATE, 79,23,6.5)
    screw(79,23,3.7)
    screw(61,26,2.1)
    screw(96,29)
    box(STEEL, 123,24, 138,33, 1)
    line(DARK, 3, 77,39,99,36)
    line(LIGHT, 2, 98,37,135,37)
    save("p08")


if __name__ == "__main__":
    for variant in ("kar98k", "scout", "sniper"):
        mauser(variant)
    lee()
    mosin()
    g43()
    shotgun()
    mp40()
    sten()
    stg()
    mg34()
    luger()
