"""Paint a fir branch card (RGBA, alpha-cut needles) with PIL. python tools/make_branch_texture.py <out.png>"""
import sys, math, random
from PIL import Image, ImageDraw, ImageFilter
random.seed(7)
S = 1024
img = Image.new('RGBA', (S, S), (20, 38, 24, 0))
d = ImageDraw.Draw(img)
def col(dark=0.0):
    g = random.uniform(0.55, 1.0) * (1 - dark)
    return (int(28 * g + 8), int(62 * g + 14), int(36 * g + 10), 255)
def needles(x0, y0, ang, length, density, nlen, width):
    steps = int(length / density)
    for i in range(steps):
        t = i / steps
        x = x0 + math.cos(ang) * length * t; y = y0 + math.sin(ang) * length * t
        l = nlen * (1 - t * 0.55)
        for side in (-1, 1):
            a = ang + side * random.uniform(0.7, 1.1) - 0.25 * (1 if math.sin(ang) < 0 else -1) * 0
            ex = x + math.cos(a) * l; ey = y + math.sin(a) * l
            d.line((x, y, ex, ey), fill=col(t * 0.3), width=width)
        if random.random() < 0.5:
            a = ang + random.uniform(-0.3, 0.3)
            d.line((x, y, x + math.cos(a) * l * 0.8, y + math.sin(a) * l * 0.8), fill=col(0.2), width=width)
# main stem from bottom center to top center (card UV: v=1 at trunk, v=0 at tip)
cx = S / 2
stem_len = S * 0.92
d.line((cx, S - 10, cx, S - stem_len), fill=(60, 45, 30, 255), width=7)
needles(cx, S - 10, -math.pi / 2, stem_len, 5, 34, 3)
# side twigs
for i in range(22):
    t = 0.06 + i / 22 * 0.86
    y = S - 10 - stem_len * t
    for side in (-1, 1):
        ang = -math.pi / 2 + side * random.uniform(0.75, 1.05)
        length = S * 0.42 * (1 - t) ** 0.7 * random.uniform(0.8, 1.05)
        d.line((cx, y, cx + math.cos(ang) * length, y + math.sin(ang) * length), fill=(55, 42, 28, 255), width=3)
        needles(cx, y, ang, length, 6, 26 * (1 - t * 0.5), 2)
img = img.filter(ImageFilter.SMOOTH)
# bleed colour into transparent texels so mipmaps don't fringe white/black
rgb = img.convert('RGB').filter(ImageFilter.MaxFilter(9))
out = Image.merge('RGBA', (*rgb.split(), img.split()[3]))
out.save(sys.argv[1])
print('ok')
