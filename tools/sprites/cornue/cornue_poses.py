"""Poses de La Cornue, sans dependance : pose(action, image, phase) rend tous les parametres du modele."""
from math import cos, pi, sin

# action : (images, images/s, boucle, phases) ; phase 1 verre intact, 2 verre fissure, 3 eclats autour du noyau.
ACTIONS = {
    "idle": (8, 8, True, (1, 2, 3)),
    "walk": (8, 10, True, (1, 2, 3)),
    "spray_windup": (6, 12, False, (1, 2)),
    "spray": (10, 10, False, (1, 2)),
    "spray_recover": (4, 12, False, (1, 2)),
    "slam_windup": (7, 12, False, (1, 2)),
    "slam": (6, 14, False, (1, 2)),
    "lob_windup": (6, 12, False, (1, 2)),
    "lob": (6, 14, False, (1, 2)),
    "hit": (3, 14, False, (1, 2, 3)),
    "phase2": (10, 10, False, (2,)),
    "phase3": (12, 10, False, (3,)),
    "burst_windup": (6, 12, False, (3,)),
    "burst": (6, 14, False, (3,)),
    "regroup": (8, 12, False, (3,)),
    "death": (14, 10, False, (3,)),
    "intro": (14, 10, False, (1,)),
}
# Image a partir de laquelle le verre n'existe plus dans la rupture finale.
BREAK = 6
# Balayage du col par image, en degres, sens horaire a l'ecran (comme les angles Godot).
SWEEP = [-55, -52, -42, -28, -10, 10, 28, 42, 52, 55]
FEET = [(-1.0, -0.80), (1.0, -0.80), (-1.0, 0.76), (1.0, 0.76)]
REST = (-30, 8, 78, 128)  # inclinaison du col depuis la verticale, de la base au bec


def ease(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


def keys(t, *points):
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * ease((t - t0) / (t1 - t0))
    return points[-1][1]


def blend(a, b, k):
    return tuple(u + (v - u) * k for u, v in zip(a, b))


def variants():
    """(nom publie, action, phase, images, images/s, boucle)"""
    for action, (count, fps, loop, phases) in ACTIONS.items():
        for phase in phases:
            yield action + (f"_p{phase}" if len(phases) > 1 and phase > 1 else ""), action, phase, count, fps, loop


def base(phase):
    return dict(x=0.0, y=0.0, z=0.0, pitch=0.0, roll=0.0, squash=0.0, neck=REST, yaw=0.0, length=1.0, gulp=0.0, gulp_at=0.0, fill=0.0,
                jet=0.0, drop=0.5, slosh=(0.0, 0.0), crack=float(phase >= 2), crack3=0.0, broken=phase >= 3, spread=1.0, spin=0.0, core=1.0,
                fallen=0.0, collapse=0.0, pool=0.0, time=0.0, feet=[[x, y, 0.0] for x, y in FEET])


def pose(action, i, phase=1):
    n = ACTIONS[action][0]
    p = base(phase)
    a, u, shake = 2 * pi * i / n, i / max(1, n - 1), (-1) ** i
    p["time"] = i / n
    if phase >= 3 and ACTIONS[action][2]:
        p["spin"] = 90.0 * i / n  # quatre groupes identiques : un quart de tour boucle
    if action == "idle":
        p.update(z=0.035 * sin(a), roll=0.035 * sin(a), slosh=(0.16 * sin(a - 1.0), 0.06 * cos(a)), yaw=7 * sin(a - 0.6), drop=0.5 - 0.5 * cos(a),
                 neck=(REST[0] + 4 * sin(a), REST[1] + 5 * sin(a - 0.7), REST[2] + 6 * sin(a - 1.3), REST[3] + 7 * sin(a - 1.9)))
    elif action == "walk":
        for k, start in enumerate((0.0, 0.5, 0.75, 0.25)):
            c = (i / n + start) % 1.0
            swing = c >= 0.62
            s = (c - 0.62) / 0.38 if swing else c / 0.62
            p["feet"][k][1] += (0.30 - 0.60 * ease(s)) if swing else (-0.30 + 0.60 * s)
            p["feet"][k][2] = 0.36 * sin(pi * s) if swing else 0.0
        p.update(z=0.045 * cos(2 * a), roll=0.09 * sin(a), pitch=0.04 * sin(2 * a), slosh=(0.24 * sin(a - 0.9), 0.10 * sin(2 * a - 0.8)), yaw=-9 * sin(a - 0.5),
                 neck=(REST[0] - 5 * cos(2 * a), REST[1] + 6 * cos(2 * a - 0.8), REST[2] + 8 * cos(2 * a - 1.4), REST[3] + 8 * cos(2 * a - 2.0)))
    elif action == "spray_windup":  # le col recule, puis une boule de vitriol le remonte
        k = keys(u, (0, 0.2), (0.6, 1), (1, 1))
        p.update(y=0.16 * k, z=-0.10 * k, pitch=-0.12 * k, squash=-0.07 * k, neck=blend(REST, (-52, -30, 52, 112), k), yaw=SWEEP[0] * 0.8 * k,
                 gulp=keys(u, (0, 0.5), (0.4, 1), (1, 1.15)), gulp_at=[0.05, 0.2, 0.38, 0.55, 0.74, 0.9][i], fill=[0.1, 0.28, 0.46, 0.64, 0.84, 1.0][i],
                 slosh=(0, -0.22 * k), x=0.03 * shake * (u > 0.5), drop=0.3)
    elif action == "spray":
        side = SWEEP[i] / 55
        p.update(y=-0.08, z=-0.04, pitch=0.10, roll=-0.09 * side, yaw=SWEEP[i], neck=(-12, 34 + 3 * shake, 88, 104), fill=1.0, gulp=0.4,
                 gulp_at=(0.35 * i) % 1.0, jet=[0.7, 1, 0.9, 1, 0.9, 1, 0.9, 1, 0.85, 0.5][i], slosh=(0.25 * cos(pi * i / 9), 0.12), drop=0.0)
    elif action == "spray_recover":
        k = [0.75, 0.4, 0.12, 0.0][i]
        p.update(yaw=SWEEP[-1] * k, neck=blend(REST, (-12, 34, 88, 120), k), fill=k, slosh=(-0.25 * k, 0.1 * k), roll=-0.09 * k, drop=1 - k)
    elif action == "slam_windup":  # le col se dresse et se cabre en arriere
        k = keys(u, (0, 0.15), (0.65, 1), (1, 1.08))
        p.update(y=0.24 * k, z=0.08 * k, pitch=-0.20 * k, squash=0.05 * k, neck=blend(REST, (-50, -34, 6, 74), k), length=1 + 0.10 * k,
                 slosh=(0, -0.30 * k), x=0.035 * shake * (u > 0.55), drop=0.2)
        p["feet"][0][2] = p["feet"][1][2] = 0.10 * keys(u, (0, 0), (0.6, 1), (1, 1))
    elif action == "slam":
        k = [0.55, 1.0, 1.0, 0.75, 0.35, 0.05][i]
        down = (26, 78, 136, 158)
        p.update(y=-0.34 * k, z=-0.42 * k, pitch=0.32 * k, squash=[0.1, -0.12, -0.08, -0.03, 0.02, 0][i], neck=blend(REST, down, k), length=1 + 0.29 * k,
                 slosh=(0, [0.1, 0.22, 0.16, -0.2, -0.1, 0.05][i]), drop=0.0)
    elif action == "lob_windup":  # la panse se tasse et tremble
        k = keys(u, (0, 0.2), (0.6, 1), (1, 1.1))
        p.update(z=-0.24 * k, squash=-0.16 * k, x=0.06 * shake * k, roll=0.05 * shake * k, neck=blend(REST, (-34, -8, 22, 40), k), length=1 - 0.10 * k,
                 slosh=(0.28 * shake * k, 0.1 * shake), gulp=0.7 * k, gulp_at=0.05 + 0.25 * u, fill=0.12 + 0.2 * u, drop=0.0)
    elif action == "lob":
        k = [0.6, 1.0, 0.8, 0.45, 0.15, 0.0][i]
        p.update(z=0.20 * k, squash=[0.10, 0.14, 0.05, -0.06, -0.02, 0][i], neck=blend(REST, (-34, -14, 26, 44), k), length=1 + 0.04 * k, fill=[0.7, 1, 0.7, 0.3, 0, 0][i],
                 gulp=[1.1, 0.8, 0.3, 0, 0, 0][i], gulp_at=[0.55, 0.92, 0.9, 0, 0, 0][i], jet=[0, 0.9, 0.6, 0.2, 0, 0][i], slosh=(0, [0, 0.2, -0.25, 0.2, -0.1, 0][i]), drop=0.3)
    elif action == "hit":
        k = [1.0, 0.6, 0.2][i]
        p.update(y=0.24 * k, pitch=-0.20 * k, roll=0.12 * k, squash=-0.08 * k, neck=blend(REST, (10, 48, 100, 150), k), yaw=20 * k, slosh=(0.3 * k, -0.35 * k), spread=1 + 0.18 * k)
    elif action == "phase2":  # le verre gemit, se fend d'un coup, le col fouette
        k = keys(u, (0, 0.1), (0.4, 1), (0.5, 1), (0.6, -0.7), (0.85, -0.15), (1, 0))
        p.update(crack=keys(u, (0, 0), (0.3, 0.15), (0.45, 0.35), (0.6, 1), (1, 1)), x=0.05 * shake * (0.1 < u < 0.8), z=-0.16 * k, squash=-0.09 * k,
                 roll=0.07 * shake * (0.3 < u < 0.8), neck=blend(REST, (-50, -44, 10, 70) if k > 0 else (0, 40, 96, 120), abs(k)), yaw=[0, -6, 8, -12, 14, -18, 34, -26, 12, 0][i],
                 slosh=(0.32 * shake * abs(k), 0.1), gulp=0.8 * max(k, 0), gulp_at=0.2)
    elif action == "phase3":
        k = keys(u, (0, 0.2), (0.4, 1), (0.5, 1.1), (0.6, -0.6), (0.8, -0.2), (1, 0))
        p.update(crack3=keys(u, (0, 0.1), (0.45, 1), (1, 1)), broken=i >= BREAK, x=0.06 * shake * (u < 0.6), z=-0.20 * k, squash=-0.10 * k if i < BREAK else 0,
                 neck=blend(REST, (-46, -34, 20, 84), max(k, 0)) if k > 0 else blend(REST, (-4, -8, 20, 60), -k), roll=0.06 * shake * (u < 0.55),
                 slosh=(0.35 * shake * (u < 0.55), 0), spread=keys(i, (BREAK - 1, 0), (BREAK, 0.45), (BREAK + 1, 1.7), (BREAK + 2, 1.9), (11, 1.0)),
                 core=[1, 1, 1, 1, 1, 1, 1.22, 1.30, 0.86, 1.08, 0.97, 1][i], spin=keys(i, (BREAK, -50), (11, 0)))
    elif action == "burst_windup":  # les eclats se serrent sur le noyau, pointes dehors
        k = keys(u, (0, 0.25), (0.6, 1), (1, 1.1))
        p.update(spread=1 - 0.62 * k, spin=-40 * k, core=1 - 0.20 * k, x=0.045 * shake * (u > 0.4), z=-0.18 * k, neck=blend(REST, (-20, -10, 50, 120), k), length=1 - 0.15 * k)
    elif action == "burst":
        p.update(spread=[1.2, 2.5, 3.6, 9, 9, 9][i], spin=[-20, 0, 8, 0, 0, 0][i], core=[1.15, 1.28, 1.1, 0.9, 1.05, 1.0][i], z=[0, 0.16, 0.1, -0.08, 0.02, 0][i],
                 neck=blend(REST, (-10, -6, 10, 60), [0.6, 1, 0.8, 0.4, 0.1, 0][i]))
    elif action == "regroup":
        p.update(spread=[3.7, 3.1, 2.4, 1.7, 1.15, 0.8, 0.92, 1.0][i], spin=[-70, -58, -45, -31, -18, -8, -3, 0][i], core=[1, 1, 1.02, 1.05, 1.08, 0.88, 1.05, 1][i],
                 neck=blend(REST, (-36, -20, 40, 100), keys(u, (0, 0.2), (0.6, 1), (1, 0))), z=-0.08 * sin(pi * u))
    elif action == "death":  # le noyau se vide, les eclats tombent, puis le cadre de laiton s'effondre
        fall = keys(u, (0, 0), (0.45, 0.08), (0.68, 1), (1, 1))
        drain = keys(u, (0, 0), (0.12, 0.05), (0.62, 0.92), (0.75, 1), (1, 1))
        p.update(core=1.0 - 0.92 * drain + 0.06 * shake * (u < 0.3), pool=keys(u, (0, 0), (0.12, 0), (0.75, 1), (1, 1.08)), fallen=keys(u, (0.05, 0), (0.42, 1), (1, 1)),
                 spin=10 * u, z=-0.86 * fall + (0.09 if i == 10 else 0), roll=0.26 * fall, pitch=0.10 * fall, x=0.05 * shake * (u < 0.45),
                 neck=blend(REST, (14, 70, 140, 165), keys(u, (0, 0), (0.5, 0.75), (1, 1))), collapse=keys(u, (0.4, 0), (0.7, 1), (1, 1)), drop=0.0)
        for k, f in enumerate(p["feet"]):
            f[0] *= 1 + (0.42 if k != 1 else 0.20) * fall
            f[1] *= 1 + 0.34 * fall
    elif action == "intro":  # vide et affaissee, elle se remplit (niveau pilote par le code), puis se dresse
        up = keys(u, (0, 0), (0.45, 0.04), (0.72, 1.12), (0.82, 0.97), (1, 1))
        wake = keys(u, (0, 0), (0.42, 0.10), (0.75, 1.0), (1, 1))
        flourish = keys(u, (0, 0), (0.66, 0), (0.80, 1), (0.88, 1), (1, 0))
        p.update(z=-0.66 * (1 - up), x=0.025 * shake * (0.1 < u < 0.45), neck=blend(blend((30, 96, 142, 160), REST, wake), (-34, -30, 0, 50), flourish),
                 length=0.92 + 0.08 * wake, slosh=(0.2 * sin(i * 1.3) * (0.1 < u), 0.12 * sin(i * 0.9)), drop=wake * (1 - flourish),
                 gulp=flourish, gulp_at=0.3 + 0.6 * flourish, fill=0.9 * flourish, jet=0.55 * (flourish > 0.95))
        fold = 1 - ease((u - 0.42) / 0.28)
        for k, f in enumerate(p["feet"]):
            f[0] *= 1 + 0.22 * fold
            f[1] *= 1 + 0.16 * fold
            f[2] = 0.18 * sin(pi * min(1, max(0, (u - 0.40 - 0.05 * k) / 0.2)))
    return p


if __name__ == "__main__":
    for _name, act, ph, count, *_ in variants():
        assert all(len(pose(act, index, ph)["feet"]) == 4 for index in range(count))
    assert len(SWEEP) == ACTIONS["spray"][0]
    print("poses ok", sum(v[3] for v in variants()), "images par direction")
