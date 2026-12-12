"""Renders the trailer's title cards into _rec/cards (run before make_trailer.py)."""
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import make_trailer as M

C = os.path.join(M.REC, "cards")
os.makedirs(C, exist_ok=True)
cz, li = "Cinzel.ttf", "LilitaOne.ttf"
RED_GLOW, GOLD_GLOW = (140, 10, 20), (255, 150, 30)

for n, t in [("n1", "ON THE LONGEST NIGHT OF THE YEAR"), ("n2", "THE WINTER WITCH STOLE THE SOLSTICE STAR"), ("n3", "AND THE SUN NEVER ROSE")]:
    M.text_card(os.path.join(C, n + ".png"), [(t, cz, 52, M.WHITE + (255,), (0, 0, 0, 0), 0, 8, None)])
for n, t in [("t1", "THEY'RE COMING"), ("t2", "FOR THE VILLAGE")]:
    M.text_card(os.path.join(C, n + ".png"), [(t, li, 150, M.RED + (255,), (30, 0, 4, 255), 6, 6, RED_GLOW)])
for n, t in [("t3", "LIGHT THE BEACONS"), ("t4", "BRING BACK THE DAWN")]:
    M.text_card(os.path.join(C, n + ".png"), [(t, li, 150, M.GOLD + (255,), M.BROWN + (255,), 10, 6, GOLD_GLOW)])
M.text_card(os.path.join(C, "logo.png"), [("MERRY SLING", li, 230, M.GOLD + (255,), M.BROWN + (255,), 22, 4, (255, 140, 20)),
                                          ("THE LONG NIGHT", li, 110, M.ICE + (255,), M.NAVY + (255,), 14, 14, (90, 170, 255))])

# end card: COMING SOON, the studio emblem cut from the logo art, and the studio name
M.text_card(os.path.join(C, "_cs.png"), [("COMING SOON", li, 120, M.WHITE + (255,), M.NAVY + (255,), 8, 8, None)])
cs = Image.open(os.path.join(C, "_cs.png"))
end = Image.new("RGBA", (M.W, M.H), (0, 0, 0, 0))
end = Image.alpha_composite(end, cs.transform(cs.size, Image.AFFINE, (1, 0, 0, 0, 1, 140)))
src = Image.open(os.path.join(M.ASSETS, "studio_logo.png")).convert("RGBA")
cx, cy, r = 968, 465, 345
em = src.crop((cx - r, cy - r, cx + r, cy + r))
mask = Image.new("L", em.size, 0); ImageDraw.Draw(mask).ellipse((4, 4, 2 * r - 4, 2 * r - 4), fill=255)
em.putalpha(mask.filter(ImageFilter.GaussianBlur(2)))
end.alpha_composite(em.resize((230, 230), Image.LANCZOS), ((M.W - 230) // 2, 610))
d = ImageDraw.Draw(end); f = ImageFont.truetype(os.path.join(M.FONT_DIR, cz), 40)
t = "BLIND DRAGON STUDIOS"; x = (M.W - (d.textlength(t, font=f) + 6 * (len(t) - 1))) / 2
for ch in t:
    d.text((x, 860), ch, font=f, fill=(226, 218, 190, 255)); x += d.textlength(ch, font=f) + 6
end.save(os.path.join(C, "end.png"))
print("cards written to", C)
