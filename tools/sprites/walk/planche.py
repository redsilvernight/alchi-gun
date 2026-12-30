"""Planche avant / apres / attaque : python tools/sprites/walk/planche.py <creature> <sortie.png>

Une ligne par direction : ancienne marche, nouvelle marche, attaque (x2).
"""
import json, sys
from PIL import Image, ImageDraw
from walk import LABELS, ROOT

name, out = sys.argv[1:]
d = json.loads((ROOT / f"tools/sprites/walk/creatures/{name}.json").read_text(encoding="utf-8"))
base = ROOT / d["sortie"].rsplit("/", 1)[0]
blocks = [("ancienne marche", base / "walk", 6), ("nouvelle marche", ROOT / d["sortie"], d["images"]), ("attaque", base / "attack", 6)]
w, h = 148, 136
sheet = Image.new("RGB", (w * sum(b[2] for b in blocks), h * 8 + 16), (74, 74, 88))
draw = ImageDraw.Draw(sheet)
for j, label in enumerate(LABELS):
    x = 0
    for title, folder, n in blocks:
        draw.text((x + 4, j * h + 2), f"{title} {label}", fill="white")
        for i in range(n):
            path = folder / label / f"{i}.png"
            if title == "attaque":  # images reellement jouees
                i = d.get("attaque", {}).get(label, range(6))[i]
                path = ROOT / d.get("sources", {}).get(label, "") if i == 0 and label in d.get("sources", {}) else folder / label / f"{i}.png"
                clean = folder.parent / "attack_v3" / label / f"{i}.png"
                path = clean if clean.exists() else path
            im = Image.open(path).convert("RGBA")
            im = im.resize((im.width * 2, im.height * 2), 0)
            sheet.paste(im, (x + (w - im.width) // 2, j * h + 16 + (h - im.height) // 2), im)
            x += w
sheet.save(out)
