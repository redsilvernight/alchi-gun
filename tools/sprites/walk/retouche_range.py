"""Retire l'eclat blanc de l'image 0 de l'attaque de range : la zone vient d'une autre image, sans eclat, du meme corps."""
from PIL import Image
from walk import ROOT

base = ROOT / "assets/enemies/range_v2"
#        direction, image donneuse, zone a remplacer (x0, y0, x1, y1), decalage donneuse -> image 0
for label, donor, zone, (dx, dy) in (("south", 4, (28, 38, 37, 49), (0, 3)), ("east", 5, (42, 36, 63, 50), (-1, 0))):
    im = Image.open(base / "attack" / label / "0.png").convert("RGBA")
    other = Image.open(base / "attack" / label / f"{donor}.png").convert("RGBA")
    x0, y0, x1, y1 = zone
    im.paste(other.crop((x0 - dx, y0 - dy, x1 - dx, y1 - dy)), (x0, y0))
    out = base / "attack_v3" / label / "0.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out)
