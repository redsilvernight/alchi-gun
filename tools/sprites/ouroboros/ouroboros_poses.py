"""Pieces et poses de L'Ouroboros, sans dependance."""
from math import atan2, cos, hypot, pi, radians, sin

TURNS = [f"{k:02d}" for k in range(16)]  # 00 = est, puis sens horaire a l'ecran par pas de 22,5 degres
# piece : cote de l'image, ancrage au sol, actions {nom: (images, images/s, boucle, directions)}
PIECES = {
    "tete": (160, (80, 100), {
        "idle": (4, 6, True, 16), "ouvre": (6, 12, False, 16), "mord": (5, 14, False, 16),
        "crache": (8, 12, False, 16), "hit": (3, 14, False, 16), "brisee": (4, 6, True, 16),
        "ouvre_p3": (6, 12, False, 16), "mord_p3": (5, 14, False, 16), "crache_p3": (8, 12, False, 16), "hit_p3": (3, 14, False, 16)}),
    "segment": (96, (48, 62), {"idle": (4, 6, True, 16), "fissure": (4, 6, True, 16), "a_nu": (4, 6, True, 16), "eclate": (8, 12, False, 1)}),
    "queue": (160, (80, 90), {"idle": (4, 6, True, 16), "fissure": (4, 6, True, 16), "a_nu": (4, 6, True, 16)}),
    "noyau": (96, (48, 70), {"idle": (6, 8, True, 1)}),
    "flaque": (96, (48, 62), {"apparition": (5, 12, False, 1), "boucle": (4, 6, True, 1), "disparition": (5, 10, False, 1)}),
}
SPACING, NECK = 26, 30  # pixels entre deux segments, puis entre la tete et le premier segment
ELEVATION = radians(33)


def heading(turn):
    """Lacet du modele dont l'axe se projette a l'angle voulu, et raccourci de cet axe a l'ecran."""
    a = radians(22.5 * turn)
    x, y = cos(a), -sin(a) / sin(ELEVATION)
    return atan2(y, x), 1 / hypot(x, y)


def at(values, i):
    return values[min(i, len(values) - 1)]


def head(action, i, count):
    """Avance, hauteur, tangage (degres, positif = nez leve), machoire (degres), gorge (mercure en bouche), jet, bouge (ecart des plaques)."""
    t = 2 * pi * i / count
    p = dict(x=0.0, z=0.0, pitch=12.0, jaw=26.0, gulp=0.0, jet=0.0, burst=0.0, time=i / count, broken=action == "brisee" or action.endswith("_p3"))
    action = action.removesuffix("_p3")
    if action in ("idle", "brisee"):
        p.update(z=.03 * sin(t), jaw=26 + 4 * sin(t), burst=.02 + .02 * sin(t))
    elif action == "ouvre":
        p.update(x=at((-.05, -.14, -.22, -.28, -.25, -.29), i), z=at((.03, .10, .16, .20, .18, .20), i), pitch=at((15, 20, 25, 29, 28, 30), i), jaw=at((30, 40, 52, 62, 60, 64), i))
    elif action == "mord":
        p.update(x=at((.22, .46, .42, .26, .08), i), z=at((.10, -.06, -.05, -.02, 0), i), pitch=at((20, 0, 2, 6, 10), i), jaw=at((54, 3, 5, 12, 20), i))
    elif action == "crache":
        p.update(x=at((-.05, -.13, -.20, -.24, .14, .18, .14, .04), i), z=at((.03, .09, .13, .15, .05, .03, .02, 0), i), pitch=at((15, 19, 23, 25, 9, 7, 9, 12), i),
                 jaw=at((20, 22, 28, 36, 56, 54, 46, 32), i), gulp=at((.25, .5, .8, 1.0, .5, .35, .2, 0), i), jet=at((0, 0, 0, 0, .55, 1.0, .6, 0), i))
    elif action == "hit":
        p.update(x=at((-.24, -.15, -.05), i), z=at((.06, .02, 0), i), pitch=at((26, 20, 15), i), jaw=at((40, 33, 28), i), burst=at((.12, .07, .03), i))
    return p
