"""Assemble la planche des 52 ingredients et la comparaison des familles en gris.
Usage : bash tools/capture/mixture_sheet.sh <dossier temporaire> <sortie.png>"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

FAMILIES = {  # numero de TypeAlchimie : nom, teinte du titre, ingredient montre en gris
    0: ("Feu", (255, 136, 31), "Huile Enflammée"), 1: ("Glace", (111, 211, 242), "Éclat Cryogène"),
    2: ("Poison", (164, 214, 44), "Bile de Vitriol"), 3: ("Électrique", (255, 228, 92), "Arc Voltaïque"),
    5: ("Explosif", (255, 170, 90), "Poudre Instable"), 4: ("Soin", (232, 102, 143), "Sève de Vie"),
    6: ("Rebond", (79, 220, 200), "Bille Rebondissante"), 7: ("Attraction", (160, 92, 240), "Noyau Gravitationnel"),
}
READING = {
    0: "langues dentelées qui montent et vacillent", 1: "cristaux anguleux qui poussent, se figent et se brisent",
    2: "bulles et flaques qui gonflent, crèvent et coulent", 3: "segments brisés qui sautent par à-coups",
    5: "onde sèche, débris qui retombent, fumée", 4: "fleurs, feuilles et gouttes qui montent, anneau qui se referme sur le tireur",
    6: "anneaux nets, ressorts, bille qui s'écrase puis s'étire", 7: "spirale et éclats de sol aspirés vers un trou noir",
}
LAYOUT = [[0, 1, 2, 3], [5, 4, (6, 7), "gris"]]
CELL_W, CELL_H, COLUMNS, WIDE_RADIUS = 220, 188, 4, 130
NAME_H, TITLE_H, GAP = 26, 64, 28
BLOCK_W = CELL_W * COLUMNS
INK, PALE, DARK = (232, 226, 236), (170, 162, 180), (24, 20, 30)
FONT = "C:/Windows/Fonts/segoeuib.ttf"
big, small, tiny = (ImageFont.truetype(FONT, size) for size in (30, 18, 13))


def main():
    folder, out = Path(sys.argv[1]), sys.argv[2]
    strips, names = {}, {}
    for kind in FAMILIES:
        strips[kind] = Image.open(folder / f"{kind}.png").convert("RGB")
        names[kind] = [line.split("|") for line in (folder / f"{kind}.txt").read_text("utf-8").splitlines()]
    total = sum(map(len, names.values()))
    assert total == 52, total
    row_h = CELL_H + NAME_H
    # La derniere colonne du second rang porte les huit familles en gris.
    heights = [TITLE_H + 9 * row_h, TITLE_H + 8 * row_h]
    sheet = Image.new("RGB", (GAP + 4 * (BLOCK_W + GAP), 70 + sum(heights) + 3 * GAP), DARK)
    pen = ImageDraw.Draw(sheet)
    pen.text((GAP, 18), f"Effets de mixture : 8 familles, {total} ingrédients", INK, big)
    pen.text((GAP + 760, 30), "1 bloc = 2 px ; « 1/2 » : grande zone montrée à moitié de cette taille", PALE, small)

    def title(x, y, text, color, heads):
        pen.rectangle((x, y, x + BLOCK_W, y + 36), color)
        pen.text((x + 10, y - 3), text, DARK, big)
        for k, head in enumerate(heads):
            pen.text((x + k * CELL_W + 8, y + 40), head, PALE, small)

    def row(x, y, kind, index, gray=False):
        name, radius = names[kind][index]
        label = f"{FAMILIES[kind][0]} : {name}" if gray else name
        pen.text((x + 6, y), label, INK, small)
        cells = strips[kind].crop((0, index * CELL_H, BLOCK_W, (index + 1) * CELL_H))
        sheet.paste(cells.convert("L").convert("RGB") if gray else cells, (x, y + NAME_H))
        for k in range(1, COLUMNS):
            pen.line((x + k * CELL_W, y + NAME_H, x + k * CELL_W, y + NAME_H + CELL_H), DARK, 2)
        base = y + NAME_H + CELL_H - 20
        if int(radius) > WIDE_RADIUS:
            for k in (1, 2):
                pen.text((x + k * CELL_W + 6, base), "1/2", INK, tiny)
        elif int(radius) == 0:
            pen.text((x + 2 * CELL_W + 6, base), "après le choc" if kind == 6 else "sans zone", INK, tiny)
        if kind in (4, 6):
            pen.text((x + 3 * CELL_W + 6, base), "sur le tireur" if kind == 4 else "sans statut", INK, tiny)

    heads = ["Tir", "Impact", "Zone", "Statut"]
    y = 70 + GAP // 2
    for line, height in zip(LAYOUT, heights):
        for column, kinds in enumerate(line):
            x, top = GAP + column * (BLOCK_W + GAP), y
            if kinds == "gris":
                title(x, top, "Les 8 familles sans la couleur", (150, 150, 150), heads)
                for k, (kind, data) in enumerate(FAMILIES.items()):
                    index = [entry[0] for entry in names[kind]].index(data[2])
                    row(x, top + TITLE_H + k * row_h, kind, index, True)
                continue
            for kind in kinds if isinstance(kinds, tuple) else (kinds,):
                title(x, top, FAMILIES[kind][0], FAMILIES[kind][1], heads)
                for index in range(len(names[kind])):
                    row(x, top + TITLE_H + index * row_h, kind, index)
                top += TITLE_H + len(names[kind]) * row_h + GAP
            if isinstance(kinds, tuple):
                pen.text((x + 10, top + 10), "Reconnaître une famille par sa forme et son mouvement", INK, small)
                for k, (kind, reading) in enumerate(READING.items()):
                    pen.rectangle((x + 10, top + 52 + k * 40, x + 26, top + 68 + k * 40), FAMILIES[kind][1])
                    pen.text((x + 38, top + 46 + k * 40), f"{FAMILIES[kind][0]} : {reading}", PALE, small)
        y += height + GAP
    sheet.save(out, optimize=True)
    print(sheet.size, Path(out).stat().st_size)


main()
