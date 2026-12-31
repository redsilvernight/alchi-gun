"""Planche d'essai : preview.py <brut> <sortie.png> <zoom> <colonnes> <niveau> <motif...>"""
import sys
from pathlib import Path

from PIL import Image

from cornue_pixels import CELL, load, pour

zoom, columns, amount = int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5])
files = [f for pattern in sys.argv[6:] for f in sorted(Path(sys.argv[1]).glob(pattern + ".npz"))]
sheet = Image.new("RGBA", (columns * CELL * zoom, -(-len(files) // columns) * CELL * zoom), (96, 90, 82, 255))
for k, f in enumerate(files):
    body, mask, *_ = load(f)
    cell = Image.fromarray(body)
    cell.alpha_composite(Image.fromarray(pour(mask, amount)))
    sheet.alpha_composite(cell.resize((CELL * zoom,) * 2, 0), (k % columns * CELL * zoom, k // columns * CELL * zoom))
sheet.save(sys.argv[2])
