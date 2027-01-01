"""Poses de l'Athanor, sans dependance : pose(action, image, nombre) rend tous les parametres du modele."""
from math import sin, cos, pi

# action : (images, images/s, boucle, image de contact ou None, declinee par phase)
ACTIONS = {
    "idle": (6, 7, True, None, True),
    "walk": (8, 10, True, None, True),
    "charge_windup": (8, 11, False, None, True),
    "charge": (4, 14, True, 0, True),
    "charge_recover": (5, 11, False, 0, True),
    "spit_windup": (8, 11, False, None, True),
    "spit": (6, 14, False, 1, True),
    "hit": (3, 14, False, None, True),
    "phase2": (10, 10, False, 5, False),
    "phase3": (10, 10, False, 5, False),
    "death": (12, 10, False, None, False),
    "intro": (14, 10, False, 11, False),
}
# Pieds : avant gauche, avant droit, arriere gauche, arriere droit (x, y ; l'avant est -y).
FEET = [(-1.18, -0.92), (1.18, -0.92), (-1.22, 0.86), (1.22, 0.86)]


def ease(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


def keys(t, *points):
    """Interpolation douce entre couples (temps, valeur)."""
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * ease((t - t0) / (t1 - t0))
    return points[-1][1]


def base(phase):
    return dict(x=0.0, y=0.0, z=0.0, pitch=0.0, roll=0.0, squash=0.0, jaw=0.08, brow=0.0, stack=0.0, stack_side=0.0,
                lid=0.05, fire=0.72, time=0.0, tip=0.0, eyes=1.0, crack2=float(phase >= 2), crack3=float(phase >= 3),
                drip=float(phase >= 3), flow=0.0, broken=phase >= 3, burst=0.0, pool=0.0, warm=1.0,
                feet=[[x, y, 0.0] for x, y in FEET])


def pose(action, i, n, phase=1):
    p = base(phase)
    a = 2 * pi * i / n
    u = i / max(1, n - 1)
    p["time"] = i / n
    p["flow"] = i / n
    shake = (-1) ** i
    if action == "idle":
        p.update(z=-0.035 + 0.035 * sin(a), squash=0.035 * sin(a + 0.4), jaw=0.09 + 0.07 * sin(a), stack=0.05 * sin(a - 0.9),
                 lid=[0.05, 0.1, 0.3, 0.12, 0.05, 0.02][i], fire=0.70 + 0.12 * sin(a), tip=0.12 if i in (2, 3) else 0.0)
    elif action == "walk":
        for k, start in enumerate((0.0, 0.5, 0.5, 0.0)):
            c = (i / n + start) % 1.0
            swing = c >= 0.55
            s = (c - 0.55) / 0.45 if swing else c / 0.55
            p["feet"][k][1] += (0.34 - 0.68 * ease(s)) if swing else (-0.34 + 0.68 * s)
            p["feet"][k][2] = 0.42 * sin(pi * s) if swing else 0.0
        p.update(z=0.05 * cos(2 * a) - 0.02, squash=0.035 * cos(2 * a + 0.5), roll=0.07 * sin(a), pitch=0.035 * sin(2 * a),
                 stack=0.10 * sin(2 * a - 0.8), stack_side=0.10 * sin(a - 0.7), lid=0.12 + 0.12 * cos(2 * a), jaw=0.10 + 0.05 * cos(2 * a))
    elif action == "charge_windup":
        k = keys(u, (0, 0.15), (0.45, 1), (1, 1.12))
        p.update(y=0.50 * k, z=-0.30 * k, pitch=0.27 * k, squash=-0.14 * k, stack=-0.25 * k, fire=0.65 + 0.45 * u,
                 jaw=0.05, lid=0.2 + 0.5 * u, tip=0.2 + 0.7 * u, brow=-0.5 * k)
        if u > 0.5:
            p["x"] = 0.045 * shake
        # La patte avant droite racle le sol deux fois.
        p["feet"][1][1] += [0, -0.25, 0.10, 0.35, -0.20, 0.10, 0.38, 0.2][i]
        p["feet"][1][2] = [0.1, 0.32, 0.0, 0.0, 0.3, 0.0, 0.0, 0.0][i]
    elif action == "charge":
        for k, start in enumerate((0.0, 0.18, 0.5, 0.68)):
            c = (i / n + start) % 1.0
            p["feet"][k][1] += 0.62 * cos(2 * pi * c) + 0.05
            p["feet"][k][2] = max(0.0, 0.5 * sin(2 * pi * c))
        p.update(y=-0.22, z=0.02 + 0.07 * sin(a), pitch=0.26 + 0.05 * sin(a), squash=-0.06, stack=0.55 + 0.08 * sin(a), fire=1.0,
                 jaw=0.40 + 0.08 * sin(a), lid=0.95, tip=1.0, brow=-0.4)
    elif action == "charge_recover":
        k = [1.0, 0.85, 0.55, 0.25, 0.05][i]
        p.update(y=-0.30 * k, z=-0.34 * k, pitch=0.24 * k, squash=-0.20 * k, stack=[-0.6, -0.35, 0.25, 0.1, 0][i], jaw=[0.7, 0.4, 0.2, 0.1, 0.08][i],
                 lid=[1, 0.7, 0.3, 0.1, 0.05][i], fire=0.72 + 0.2 * k, tip=0.3 * k)
        for f in p["feet"]:
            f[0] *= 1 + 0.14 * k
            f[1] += -0.18 * k
    elif action == "spit_windup":
        k = keys(u, (0, 0.12), (0.55, 1), (1, 1.1))
        p.update(y=0.22 * k, z=0.10 * k, pitch=-0.24 * k, squash=0.13 * k, stack=0.22 * k, fire=0.7 + 0.42 * u,
                 jaw=keys(u, (0, 0.02), (0.4, 0.0), (0.8, 0.85), (1, 0.95)), lid=0.0, tip=0.0, brow=0.6 * k)
        if u > 0.55:
            p["x"] = 0.04 * shake
    elif action == "spit":
        k = [0.5, 1.0, 0.8, 0.45, 0.15, 0.0][i]
        p.update(y=-0.34 * k, z=-0.08 * k, pitch=0.24 * k, squash=-0.12 * k, stack=[0.3, -0.45, -0.25, 0.12, 0.05, 0][i], fire=0.75 + 0.4 * k,
                 jaw=[1.0, 1.05, 0.95, 0.6, 0.25, 0.08][i], burst=[0.45, 1.0, 0.75, 0.3, 0, 0][i], lid=[0.3, 1, 0.7, 0.3, 0.1, 0.05][i], tip=0.7 * k, brow=0.5 * k)
    elif action == "hit":
        k = [1.0, 0.6, 0.2][i]
        p.update(y=0.32 * k, pitch=-0.28 * k, roll=0.14 * k, squash=-0.10 * k, stack=-0.35 * k, stack_side=0.25 * k, jaw=0.5 * k, lid=0.9 * k, fire=0.6, tip=0.25 * k)
    elif action in ("phase2", "phase3"):
        grow = keys(u, (0, 0), (0.15, 0.1), (0.6, 1), (1, 1))
        k = keys(u, (0, 0.2), (0.35, 1), (0.5, 1), (0.6, -0.6), (0.85, -0.15), (1, 0))
        p.update(z=-0.22 * max(k, 0) + 0.12 * max(-k, 0), squash=-0.10 * k, pitch=0.14 * k, roll=0.05 * shake * (0.15 < u < 0.8),
                 x=0.05 * shake * (0.15 < u < 0.8), jaw=keys(u, (0, 0.08), (0.45, 0.05), (0.6, 1), (0.8, 0.9), (1, 0.12)),
                 fire=keys(u, (0, 0.7), (0.4, 0.5), (0.6, 1.12), (1, 0.75)), lid=keys(u, (0, 0.05), (0.5, 0.2), (0.6, 1), (1, 0.05)),
                 tip=keys(u, (0, 0), (0.5, 0.1), (0.6, 1), (0.85, 0.5), (1, 0)), brow=keys(u, (0, 0), (0.6, 0.6), (1, 0)))
        if action == "phase2":
            p["crack2"] = grow
        else:
            p.update(crack2=1.0, crack3=grow, drip=keys(u, (0, 0), (0.5, 0.05), (1, 1)), broken=u >= 0.55)
    elif action == "death":
        fall = keys(u, (0, 0), (0.25, 0.12), (0.5, 1), (1, 1))
        bounce = [0, 0, 0, 0, 0, 0, 0.10, 0.03, 0, 0, 0, 0][i]
        p.update(crack2=1.0, crack3=1.0, drip=keys(u, (0, 1), (0.6, 1.1), (1, 1.15)), broken=True,
                 x=0.05 * shake * (u < 0.35), z=-0.62 * fall + bounce, roll=-0.20 * fall, pitch=keys(u, (0, -0.15), (0.3, -0.25), (0.5, 0.20), (1, 0.14)),
                 squash=[0.1, 0.12, 0.08, 0.05, -0.05, -0.22, -0.08, -0.14, -0.12, -0.12, -0.12, -0.12][i],
                 jaw=keys(u, (0, 0.6), (0.3, 1.0), (0.6, 0.75), (1, 0.85)), fire=keys(u, (0, 1.0), (0.3, 1.15), (0.6, 0.7), (1, 0.14)),
                 eyes=keys(u, (0, 1), (0.45, 1), (0.7, 0), (1, 0)), tip=keys(u, (0, 0.8), (0.3, 1), (0.55, 0.2), (0.7, 0), (1, 0)),
                 stack=-0.5 * fall, stack_side=0.35 * fall, pool=keys(u, (0, 0), (0.4, 0), (1, 1)), brow=0.3)
        for k, f in enumerate(p["feet"]):
            f[0] *= 1 + (0.24 if k != 1 else 0.10) * fall
            f[1] *= 1 + 0.18 * fall
    elif action == "intro":
        up = keys(u, (0, 0), (0.38, 0), (0.7, 1.12), (0.8, 1), (1, 1))
        roar = keys(u, (0, 0), (0.72, 0), (0.85, 1), (0.92, 0.9), (1, 0.05))
        p.update(z=-0.60 * (1 - up), jaw=0.02 + 0.95 * roar, fire=keys(u, (0, 0.08), (0.12, 0.10), (0.4, 0.6), (0.8, 0.8), (0.86, 1.15), (1, 0.72)),
                 eyes=keys(u, (0, 0), (0.25, 0), (0.33, 1), (1, 1)), lid=keys(u, (0, 0), (0.2, 0), (0.3, 0.5), (0.4, 0.05), (0.8, 0.1), (0.86, 1), (1, 0.05)),
                 tip=roar, pitch=-0.16 * roar, squash=0.10 * (up - 1 if up > 1 else 0) + 0.08 * roar, stack=0.2 * roar,
                 x=0.03 * shake * (0.12 < u < 0.4), brow=0.5 * roar)
        fold = 1 - ease((u - 0.3) / 0.3)
        for k, f in enumerate(p["feet"]):
            f[0] *= 1 - 0.20 * fold
            f[1] *= 1 - 0.20 * fold
            f[2] = 0.22 * sin(pi * min(1, max(0, (u - 0.28 - 0.05 * k) / 0.2)))
    return p


if __name__ == "__main__":
    for name, (count, *_rest) in ACTIONS.items():
        for index in range(count):
            assert len(pose(name, index, count)["feet"]) == 4
    print("poses ok", sum(v[0] * (3 if v[4] else 1) for v in ACTIONS.values()), "images par direction")
