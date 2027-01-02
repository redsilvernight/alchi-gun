"""Portail (arche + tourbillon anime + halo), dessine a la resolution des heros (1 px d'art = 2 px monde).
Usage : python tools/sprites/portal/gen_portal.py"""
import math, random
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parents[3] / "assets" / "tiles" / "portal"
W, H, FRAMES = 96, 124, 8
CX, SPRING = 47.5, 46          # centre et naissance de l'arc
R_IN, R_OUT = 27.0, 41.0       # intrados / extrados
FLOOR = 112                    # haut de la marche

def rgb(s):
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

OUTLINE = rgb("1c1612")
STONE = [rgb(c) for c in ("352c2a", "4b403a", "64564a", "7f7060", "9c8c74")]
BRASS = [rgb(c) for c in ("4a3418", "7a5a26", "b08a3a", "e0bc62", "f6dc93")]
SWIRLS = {
    "teal": [rgb(c) for c in ("0b3b42", "11625f", "1d9385", "45c9b0", "9cf0da", "eafff6")],
    "violet": [rgb(c) for c in ("231048", "3d1d78", "6430a8", "9250d6", "c893f2", "f6e4ff")],
}

def inside(x, y, r, bottom=FLOOR):
    if y > bottom:
        return False
    return math.hypot(x - CX, y - SPRING) <= r if y < SPRING else abs(x - CX) <= r

def block(x, y):
    """Indice de pierre et position locale dans le bloc, pour le relief."""
    side = 0 if x < CX else 1
    if y < SPRING:
        a = math.degrees(math.atan2(SPRING - y, x - CX))
        seg = int(a // 20)
        return (seg, (a % 20) / 20.0, (math.hypot(x - CX, y - SPRING) - R_IN) / (R_OUT - R_IN))
    row = int((y - SPRING) // 13)
    return (20 + row * 2 + side, ((y - SPRING) % 13) / 13.0, (abs(x - CX) - R_IN) / (R_OUT - R_IN))

def arch():
    img = Image.new("RGBA", (W, H))
    px = img.load()
    rnd = random.Random(7)
    tone = {i: rnd.choice((1, 2, 2, 3)) for i in range(60)}
    mask = lambda x, y: inside(x, y, R_OUT) and not inside(x, y, R_IN)
    for y in range(H):
        for x in range(W):
            if not mask(x, y):
                continue
            i, u, v = block(x, y)
            shade = tone[i]
            j, _, _ = block(x + 1, y + 1)
            k, _, _ = block(x - 1, y - 1)
            if j != i:
                shade = 0                          # joint
            elif k != i:
                shade = min(shade + 1, 4)          # arete eclairee
            elif rnd.random() < 0.06:
                shade = max(shade - 1, 0)          # grain
            color = STONE[shade]
            if v < 0.2:                            # lisere de laiton sur l'intrados
                color = BRASS[1 if (y + x) % 9 == 0 else 2 if x < CX else 1]
            px[x, y] = color
    # Impostes et socles : saillies de pierre a bord de laiton.
    for x0, x1 in ((3, 22), (73, 92)):
        for top, bottom in ((SPRING - 3, SPRING + 4), (FLOOR - 13, FLOOR)):
            for y in range(top, bottom + 1):
                for x in range(x0, x1 + 1):
                    px[x, y] = BRASS[3] if y == top + 1 else BRASS[1] if y == top + 2 else STONE[3 if y == top else 2 if y < bottom - 1 else 1]
    # Clef de voute : laiton avec un petit cercle de transmutation.
    for y in range(1, 19):
        half = 10 - (y - 1) // 5
        for x in range(int(CX - half + 0.5), int(CX + half + 0.5) + 1):
            edge = x - (CX - half + 0.5) < 1 or y < 3
            px[x, y] = BRASS[4] if edge else BRASS[1] if CX + half + 0.5 - x < 2 or y > 16 else BRASS[2]
    for y in range(3, 17):
        for x in range(40, 56):
            d = math.hypot(x - CX, y - 9.5)
            if 4.2 <= d < 5.4 or d < 1.2:
                px[x, y] = BRASS[0]
    # Marche au sol.
    for y in range(FLOOR + 1, H - 1):
        inset = 0 if y > FLOOR + 5 else 3
        for x in range(2 + inset, 94 - inset):
            top = y <= FLOOR + 5
            shade = 3 if top else 1
            if y in (FLOOR + 1, FLOOR + 6):
                shade += 1
            if (x + (0 if top else 9)) % 19 == 0:
                shade = 0
            px[x, y] = STONE[shade]
    for x in range(30, 66):                        # seuil grave
        if x % 6 < 4:
            px[x, FLOOR + 3] = BRASS[2]
    # Rivets de laiton sur les piedroits.
    for x in (13, 82):
        for y in (60, 73, 86):
            px[x, y] = BRASS[4]; px[x + 1, y] = BRASS[2]; px[x, y + 1] = BRASS[2]; px[x + 1, y + 1] = BRASS[0]
    return outline(img)

def outline(img):
    src = img.copy().load()
    px = img.load()
    for y in range(H):
        for x in range(W):
            if src[x, y][3] == 0 and any(0 <= x + a < W and 0 <= y + b < H and src[x + a, y + b][3]
                                         for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = OUTLINE
    return img

def swirl(ramp):
    sheet = Image.new("RGBA", (W * FRAMES, H))
    px = sheet.load()
    rnd = random.Random(3)
    sparks = [(rnd.uniform(-23, 23), rnd.uniform(0, 88), rnd.randrange(FRAMES)) for _ in range(26)]
    for f in range(FRAMES):
        t = f / FRAMES * math.tau
        for y in range(H):
            for x in range(W):
                if not inside(x, y, R_IN + 1):
                    continue
                dx, dy = x - CX, (y - 66) * 0.6
                d, a = math.hypot(dx, dy), math.atan2(dy, dx)
                v = math.sin(3 * a + d * 0.32 - t) + 0.6 * math.sin(2 * a - d * 0.17 - t * 2 + 1.7)
                level = 1 + (v > -0.5) + (v > 0.6) + (v > 1.25)
                if d < 7 + math.sin(t) * 1.5:
                    level = 4 if d > 3 else 5
                if not inside(x, y, R_IN - 3, FLOOR - 2):
                    level = 0 if (x + y) % 2 else 1     # ombre tramee sous l'arc
                px[x + f * W, y] = ramp[level]
        for sx, sy, phase in sparks:
            x, y = int(CX + sx), int(108 - (sy + f * 88 / FRAMES) % 88)
            if (f + phase) % FRAMES < 5 and inside(x, y, R_IN - 2):
                px[x + f * W, y] = ramp[5]
    return sheet

def halo():
    """Anneaux concentriques a paliers nets (pas de flou) ; teinte par modulate."""
    w, h = 128, 152
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            d = math.hypot((x - (w - 1) / 2) / (w / 2), (y - (h - 1) / 2) / (h / 2))
            steps = d * 6 + ((x % 2) * 0.5 if y % 2 else 0.25)   # transition tramee
            alpha = (0, 84, 84, 70, 48, 28, 12)
            if d < 1:
                px[x, y] = (255, 255, 255, alpha[min(int(steps) + 1, 6)])
    return img

arch().save(OUT / "portal_arch.png")
for name, ramp in SWIRLS.items():
    swirl(ramp).save(OUT / f"portal_swirl_{name}.png")
halo().save(OUT / "portal_halo.png")
