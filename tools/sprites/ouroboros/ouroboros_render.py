"""Rendu brut de L'Ouroboros (Blender, Cycles processeur) : matiere, ton et profondeur par pixel, piece par piece.

blender -b --factory-startup --python-exit-code 1 -P ouroboros_render.py -- <dossier brut> <piece> [action,...|all] [direction,...|all] [image,...]
"""
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = Path(__file__).parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE), str(HERE.parent / "cornue"), str(HERE.parent / "athanor")]
import render as kit  # noqa: E402  volumes, noeuds et camera de L'Athanor
from cornue_render import RIGHT, UP, VIEW, crack_texture  # noqa: E402  fissures et axes de La Cornue
from ouroboros_poses import PIECES, TURNS, head, heading  # noqa: E402
from render import OVER, UNIT, Graph, ball, lathe, mesh_object, reshape, shared, tube  # noqa: E402

IRON, BRASS, MAW, MERCURY, CRACK = 1, 2, 3, 4, 5
pi, sin, cos = math.pi, math.sin, math.cos
GIRTH = .60  # rayon d'un segment, pose au sol
IMAGES = {}


def material(kind, part, engraved=False, flat=False):
    mat = bpy.data.materials.new(f"o{kind}_{part}")
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    g = Graph(mat.node_tree)
    m = g.math
    normal = g.add("ShaderNodeNewGeometry").outputs["Normal"]
    depth = g.add("ShaderNodeCameraData").outputs["View Z Depth"]
    dot = lambda v: g.vec("DOT_PRODUCT", normal, tuple(v))
    identity = float(kind)
    if kind == MAW:
        tone = m("ADD", .16, m("MULTIPLY", m("MAXIMUM", dot(UP), 0.0), .22))
    elif kind == MERCURY:
        # Metal liquide : bandes de reflet nettes, qui glissent avec le temps.
        wave = g.add("ShaderNodeTexNoise")
        g.link(g.vec("ADD", g.add("ShaderNodeNewGeometry").outputs["Position"], shared(g, "drift", True)), wave.inputs["Vector"])
        wave.inputs["Scale"].default_value = 1.5 if flat else 2.0
        wave.inputs["Detail"].default_value = 0
        swirl = m("SUBTRACT", wave.outputs[0], .5)
        height = m("SUBTRACT", dot(UP), m("MULTIPLY", dot(RIGHT), .45))
        height = m("ADD", height, m("MULTIPLY", swirl, 2.1 if flat else .9))
        ramp = g.add("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "CONSTANT"
        stops = [(0, .20), (.18, .36), (.34, .52), (.47, .20), (.545, .68), (.68, .52), (.80, .86), (.875, .68)]
        for k, (spot, value) in enumerate(stops):
            stop = ramp.color_ramp.elements[k] if k < 2 else ramp.color_ramp.elements.new(spot)
            stop.position, stop.color = spot, (value, value, value, 1)
        g.link(m("ADD", m("MULTIPLY", height, .42), .27 if flat else .5), ramp.inputs[0])
        tone = m("ADD", ramp.outputs[0], 0.0)
    else:
        light = m("MAXIMUM", dot(Vector((-.52, -.48, .74)).normalized()), 0.0)
        occlusion = g.add("ShaderNodeAmbientOcclusion", samples=6)
        occlusion.inputs["Distance"].default_value = .4
        tone = m("ADD", m("MULTIPLY", light, .72), m("ADD", .13, m("MULTIPLY", dot((0, 0, 1)), .10)))
        tone = m("MULTIPLY", tone, m("ADD", .5, m("MULTIPLY", occlusion.outputs["AO"], .5)))
        split = g.add("ShaderNodeSeparateXYZ")
        g.link(g.add("ShaderNodeTexCoord").outputs["UV"], split.inputs[0])
        if kind == IRON:
            patina = g.add("ShaderNodeTexNoise")
            g.link(g.add("ShaderNodeTexCoord").outputs["Object"], patina.inputs["Vector"])
            patina.inputs["Scale"].default_value = 3.4
            tone = m("ADD", tone, m("MULTIPLY", m("SUBTRACT", patina.outputs[0], .5), .28))
            place = g.add("ShaderNodeCombineXYZ")
            g.link(split.outputs[0], place.inputs[0])
            g.link(m("ADD", .39, m("MULTIPLY", split.outputs[1], .43)), place.inputs[1])
            texture = g.add("ShaderNodeTexImage", image=IMAGES["crack"], interpolation="Closest")
            g.link(place.outputs[0], texture.inputs[0])
            channel = g.add("ShaderNodeSeparateColor")
            g.link(texture.outputs[0], channel.inputs[0])
            crack = m("GREATER_THAN", channel.outputs[1], m("SUBTRACT", 1.001, shared(g, "crack")))
            identity = m("ADD", identity, m("MULTIPLY", crack, float(CRACK - IRON)))
            tone = m("ADD", m("MULTIPLY", tone, m("SUBTRACT", 1.0, crack)), m("MULTIPLY", crack, .70))
        elif engraved:
            glyph = m("LESS_THAN", m("FRACT", m("MULTIPLY", split.outputs[0], 24.0)), .42)
            glyph = m("MULTIPLY", glyph, m("COMPARE", split.outputs[1], .5, .27))
            tone = m("MULTIPLY", tone, m("SUBTRACT", 1.0, m("MULTIPLY", glyph, .55)))
    tone = m("MINIMUM", m("MAXIMUM", tone, 0.0), 1.0)
    out = g.add("ShaderNodeCombineXYZ")
    g.link(m("ADD", m("MULTIPLY", identity, 64.0), float(part)), out.inputs[0])
    g.link(m("FLOOR", m("MULTIPLY", tone, 255.0)), out.inputs[1])
    g.link(depth, out.inputs[2])
    emission = g.add("ShaderNodeEmission")
    g.link(out.outputs[0], emission.inputs[0])
    g.link(emission.outputs[0], g.add("ShaderNodeOutputMaterial").inputs[0])
    return mat


# ---------- volumes, axe +X vers l'avant, angle 0 au sommet ----------
def curve(points, x):
    for (x0, v0), (x1, v1) in zip(points, points[1:]):
        if x <= x1:
            q = (x - x0) / (x1 - x0)
            return v0 + (v1 - v0) * q * q * (3 - 2 * q) if x > x0 else v0
    return points[-1][1]


def plate(name, x0, x1, a0, a1, wide, tall, mat, group, thick=.07, rows=8, local=None):
    """Plaque courbe entre deux abscisses et deux angles ; wide et tall donnent les demi-axes de la section."""
    columns = max(4, int(abs(a1 - a0) / 9))
    verts, faces, uvs = [], [], []

    def point(r, c, inset):
        x, a = x0 + (x1 - x0) * r / rows, math.radians(a0 + (a1 - a0) * c / columns)
        return (x, (wide(x) - inset) * sin(a), (tall(x) - inset) * cos(a)), (a / (2 * pi) + .5, r / rows)

    def quad(corners):
        faces.append(tuple(range(len(verts), len(verts) + 4)))
        for v, u in corners:
            verts.append(v)
            uvs.append(u)

    grid = len(verts)
    for r in range(rows + 1):
        for c in range(columns + 1):
            v, u = point(r, c, 0)
            verts.append(v)
            uvs.append(u)
    n = columns + 1
    faces += [(grid + r * n + c, grid + r * n + c + 1, grid + (r + 1) * n + c + 1, grid + (r + 1) * n + c) for r in range(rows) for c in range(columns)]
    for c in range(columns):
        for r in (0, rows):
            quad([point(r, c, 0), point(r, c + 1, 0), point(r, c + 1, thick), point(r, c, thick)])
    for r in range(rows):
        for c in (0, columns):
            quad([point(r, c, 0), point(r + 1, c, 0), point(r + 1, c, thick), point(r, c, thick)])
    obj = mesh_object(name, verts, faces, mat, group, local)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    layer = bm.loops.layers.uv.new("u")
    for face in bm.faces:
        for loop in face.loops:
            loop[layer].uv = uvs[loop.vert.index]
        centre = face.calc_center_median()
        if face.normal.dot(Vector((0, centre.y, centre.z))) < 0 and face.index < rows * columns:
            face.normal_flip()
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.shade_smooth()
    return obj


def blob(name, group, part, rows=24, sides=28):
    """Volume de mercure dont mould() refait la forme a chaque image."""
    return mesh_object(name, *lathe([(k, 1.0) for k in range(rows + 1)], sides), material(MERCURY, part), group)


def mould(obj, shape, rows=24, sides=28):
    """shape(q, a) -> (x, y, z), q de 0 a 1 le long de l'axe."""
    obj.data.vertices.foreach_set("co", [c for r in range(rows + 1) for s in range(sides) for c in shape(r / rows, 2 * pi * s / sides)])
    obj.data.update()


def cone(length, wide, tip=.012):
    return lathe([(0, wide), (length * .45, wide * .72), (length, tip)], 7)


def toward(point, ahead):
    return Matrix.Translation(point) @ Vector(ahead).to_track_quat("Z", "Y").to_matrix().to_4x4()


# ---------- tete ----------
WIDE = [(-.66, .50), (-.25, .76), (.15, .83), (.55, .72), (.92, .56), (1.18, .40), (1.32, .22)]
TALL = [(-.66, .50), (-.25, .66), (.10, .68), (.50, .54), (.90, .40), (1.18, .28), (1.32, .16)]
SIZE = 1.16  # tete plus grosse que le corps
HINGE = Vector((-.30, 0, -.02))


def build_head():
    wide, tall = lambda x: curve(WIDE, x), lambda x: curve(TALL, x)
    iron = [material(IRON, k) for k in range(1, 9)]
    brass, brow, maw, tooth, fang = material(BRASS, 10), material(BRASS, 11, True), material(MAW, 12), material(BRASS, 13), material(BRASS, 14)
    plate("nuque_g", -.64, -.14, -98, -5, wide, tall, iron[0], "neck_l")
    plate("nuque_d", -.64, -.14, 5, 98, wide, tall, iron[1], "neck_r")
    plate("tempe_g", -.05, .44, -98, -40, wide, tall, iron[2], "side_l")
    plate("tempe_d", -.05, .44, 40, 98, wide, tall, iron[3], "side_r")
    plate("front", -.05, .44, -33, 33, lambda x: wide(x) + .04, lambda x: tall(x) + .04, iron[4], "front")
    plate("museau", .60, 1.32, -98, 98, wide, tall, iron[5], "head", rows=10)
    plate("chanfrein", .60, 1.20, -24, 24, lambda x: wide(x) + .06, lambda x: tall(x) + .07, iron[7], "head")
    plate("bandeau", .46, .60, -99, 99, lambda x: wide(x) + .045, lambda x: tall(x) + .045, brow, "head", rows=3)
    for a in (-64, -40, 40, 64):
        x = .74
        mesh_object("rivet", *ball(.05), brass, "head", Matrix.Translation((x, wide(x) * sin(math.radians(a)), tall(x) * cos(math.radians(a)))))
    # Narines absentes, yeux absents : la tete est aveugle. Cornes de laiton couchees vers l'arriere.
    for side, group in ((-1, "horn_l"), (1, "horn_r")):
        path = [(-.18 - .10 * k - .006 * k * k, side * (.62 + .10 * k - .010 * k * k), .26 + .03 * k + .012 * k * k) for k in range(7)]
        mesh_object("corne", *tube(path, [.19, .19, .17, .145, .11, .065, .015], 9), brass, group)
    # Machoire
    low = lambda x: curve([(-.32, .30), (.2, .36), (.8, .26), (1.2, .16)], x)
    slim = lambda x: wide(x) * .90
    plate("machoire", -.34, 1.20, 90, 270, slim, low, iron[6], "jaw", rows=12)
    plate("mors", .30, .46, 88, 272, lambda x: slim(x) + .035, lambda x: low(x) + .035, brass, "jaw", rows=3)
    sheet = lambda name, z, group, reach: mesh_object(name, [(x, s * (wide(x) * .86 if abs(s) else 0), z(x, s)) for x in np.linspace(-.5, reach, 12) for s in (-1, -.5, 0, .5, 1)],
                                                     [(r * 5 + c, r * 5 + c + 1, r * 5 + c + 6, r * 5 + c + 5) for r in range(11) for c in range(4)], maw, group)
    sheet("palais", lambda x, s: .03 + .16 * (1 - s * s), "head", 1.24)
    sheet("langue", lambda x, s: -.05 - .14 * (1 - s * s), "jaw", 1.14)
    for side in (-1, 1):
        for x, length in ((.26, .22), (.52, .28), (1.18, .28)):
            mesh_object("dent", *cone(length, .095), tooth, "head", toward((x, side * wide(x) * .92, .02), (.05, 0, -1)))
        mesh_object("croc", *cone(.48, .125), fang, "head", toward((.94, side * wide(.94) * .95, .04), (.06, side * .05, -1)))
        for x, length in ((.40, .22), (.70, .27), (1.04, .34)):
            mesh_object("dent_basse", *cone(length, .09), tooth, "jaw", toward((x, side * slim(x) * .90, -.04), (.02, side * .10, 1)))
    blob("chair", "head", 20)
    blob("cou", "collar", 21)
    blob("bouche", "head", 22)
    mesh_object("jet", *tube([(0, 0, j * .1) for j in range(9)], [.1] * 9), material(MERCURY, 23), "jet")
    for k in range(3):
        mesh_object(f"goutte{k}", *ball(.07, 1.7), material(MERCURY, 24 + k), f"drop{k}")
    return {obj.name: obj for obj, _, _ in kit.PARTS}


def place_head(objects, action, i, count, yaw, short):
    p = head(action, i, count)
    t = 2 * pi * p["time"]
    root = Matrix.Rotation(yaw, 4, "Z")
    skull = root @ Matrix.Translation((p["x"], 0, .66 + p["z"])) @ Euler((0, -math.radians(p["pitch"]), 0)).to_matrix().to_4x4() @ Matrix.Scale(SIZE, 4)
    jaw = skull @ Matrix.Translation(HINGE) @ Euler((0, math.radians(p["jaw"]), 0)).to_matrix().to_4x4() @ Matrix.Translation(-HINGE)
    groups, hidden = {"head": skull, "jaw": jaw}, set()
    apart = p["burst"]
    for name, way in (("neck_l", (-.5, -1, .5)), ("neck_r", (-.5, 1, .5)), ("side_l", (0, -1, .3)), ("side_r", (0, 1, .3)), ("front", (0, 0, 1)), ("horn_l", (-.3, -1, .2)), ("horn_r", (-.3, 1, .2))):
        groups[name] = skull @ Matrix.Translation(Vector(way) * apart)
    swell = .035 * sin(t)
    if p["broken"]:
        hidden |= {"neck_r", "side_l", "horn_r"}
        groups["front"] = skull @ Matrix.Translation((-.03, .05, .06)) @ Euler((.16, .05, .12)).to_matrix().to_4x4()
        swell += .05

    def flesh(q, a):
        x = -.60 + 1.72 * q
        size = .92 + swell + .02 * sin(3 * a + t) + .02 * sin(9 * x - t)
        end = min(1, 6 * q + .05, 6 * (1 - q) + .05)
        return x, curve(WIDE, x) * size * end * sin(a), max(.05, curve(TALL, x) * size * end * cos(a))
    mould(objects["chair"], flesh)
    # Cou : du mercure qui rejoint le premier segment, allonge selon le raccourci.
    back = root.inverted() @ skull @ Vector((-.40, 0, .08))
    tail = Vector((-.86 / short, 0, GIRTH))

    def neck(q, a):
        c = back.lerp(tail, q)
        r = (.54 - .05 * q + .015 * sin(3 * a + t)) * math.sqrt(max(.01, 1 - max(0, (q - .72) / .28) ** 2))
        return c.x, c.y + r * sin(a), c.z + r * cos(a)
    mould(objects["cou"], neck)
    groups["collar"] = root
    if p["gulp"] > .05:
        size = p["gulp"]
        mould(objects["bouche"], lambda q, a: (.70 + .42 * size * -cos(pi * q), .46 * size * sin(pi * q) * sin(a), -.20 + .30 * size * sin(pi * q) * cos(a) * (1 + .1 * sin(2 * a + 4 * size))))
        objects["bouche"].hide_render = False
    aim = (skull.to_3x3() @ Vector((1, 0, -.42))).normalized()
    lip = skull @ Vector((1.12, 0, -.16))
    if p["jet"] > .05:
        start = skull @ Vector((.45, 0, -.18))
        reach = .75 + .90 * p["jet"]
        points = [start + aim * reach * j / 8 for j in range(9)]
        reshape(objects["jet"], points, [.14 + p["jet"] * w for w in (.04, .08, .06, .11, .08, .14, .19, .14, -.06)])
    else:
        hidden.add("jet")
    groups["jet"] = Matrix()
    spots = ((.94, -.50, -.34), (.40, .72, -.10), (1.20, .22, -.16))
    for k, spot in enumerate(spots):
        fall = (p["time"] + k / 3) % 1.0
        size = .6 + .5 * fall
        groups[f"drop{k}"] = skull @ Matrix.Translation(spot) @ Matrix.Translation((0, 0, -.05 * fall)) @ Matrix.Diagonal((size, size, size * (1 + .5 * fall), 1))
    settle(groups, hidden, skull)
    objects["bouche"].hide_render = p["gulp"] <= .05
    set_global(crack=1.0 if p["broken"] else 0.0, t=t)
    return lip


# ---------- segment et queue ----------
HOLES = ("plaque1", "plaque4")
PLATES = 6


def build_segment():
    r = lambda x: GIRTH - .055 * (x / .34) ** 2
    IRONS = [material(IRON, k + 1) for k in range(PLATES)]
    for k in range(PLATES):
        a = k * 60
        plate(f"plaque{k}", -.29, .17, a - 28.6, a + 28.6, r, r, IRONS[k], f"plaque{k}")
    plate("cercle", .15, .36, 0, 360, lambda x: GIRTH + .035, lambda x: GIRTH + .035, material(BRASS, 10, True), "hoop", rows=3)
    plate("jonc", -.36, -.27, 0, 360, lambda x: GIRTH - .01, lambda x: GIRTH - .01, material(BRASS, 11), "rim", rows=2)
    blob("chair", "flesh", 20)
    mesh_object("flaque", *puddle_mesh(), material(MERCURY, 21, flat=True), "pool")
    return {obj.name: obj for obj, _, _ in kit.PARTS}


def capsule(length, girth, t, rough, blunt=3.2):
    """Boudin de mercure aux bouts ronds."""
    def shape(q, a):
        x = -cos(pi * q)
        w = max(0, 1 - abs(x) ** blunt) ** .5
        size = girth * w * (1 + rough * (.5 * sin(3 * a + t) + .5 * sin(2 * a - 5 * x - t)))
        return length * x, size * sin(a), size * cos(a)
    return shape


def place_segment(objects, action, i, count, yaw, short):
    t = 2 * pi * i / count
    root = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Translation((0, 0, GIRTH))
    long = root @ Matrix.Diagonal((1 / short, 1, 1, 1))
    names = [f"plaque{k}" for k in range(PLATES)]
    groups, hidden = {name: long for name in names + ["hoop", "rim", "flesh"]}, {"pool"}
    if action == "a_nu":
        hidden |= set(names) | {"hoop", "rim"}
        mould(objects["chair"], capsule(.60, .57, t, .07))
    elif action == "eclate":
        q = i / (count - 1)
        fly = (0.03, .22, .48, .74, .95)
        for k, name in enumerate(names + ["hoop", "rim"]):
            if i >= len(fly):
                hidden.add(name)
                continue
            a = math.radians(k * 60) if k < PLATES else 0
            out = Vector(((-.5, .3, .5, -.3, .4, -.4)[k % 6], sin(a), cos(a) * .6 + .35)) if k < PLATES else Vector((1.0 if name == "hoop" else -1.0, 0, .1))
            size = (1, 1, .92, .70, .42)[i]
            drop = Vector((0, 0, -1.5 * fly[i] ** 2 * .55))
            groups[name] = long @ Matrix.Translation(out * fly[i] + drop) @ Euler((fly[i] * (1.6, -1.2, 1.4)[k % 3], fly[i] * (-1.1, 1.5)[k % 2], 0)).to_matrix().to_4x4() @ Matrix.Scale(size, 4)
        flat = (0, .02, .18, .42, .68, .86, 1, 1)[i]
        shape = capsule(.60 + .10 * flat, .55 + .22 * flat, t, .06)
        groups["flesh"] = Matrix.Translation((0, 0, GIRTH * (1 - flat) + .03)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Diagonal((1, 1, max(.05, 1 - flat), 1))
        mould(objects["chair"], shape)
        if flat > .8:
            hidden.add("flesh")
        if flat > .1:
            hidden.discard("pool")
            mould_puddle(objects["flaque"], (0, 0, .40, .68, .86, .96, 1.0, 1.0)[i], 0 if i == 7 else t)
        groups["pool"] = Matrix()
    else:
        mould(objects["chair"], capsule(.50, .515 + .012 * sin(t), t, .03, 5))
        if action == "fissure":
            hidden |= set(HOLES)
            groups["plaque0"] = long @ Matrix.Translation((.02, .02, .03)) @ Euler((.10, 0, .06)).to_matrix().to_4x4()
            mould(objects["chair"], capsule(.50, .545 + .015 * sin(t), t, .05, 5))
    settle(groups, hidden, long)
    set_global(crack=1.0 if action in ("fissure", "eclate") else 0.0, t=0 if action == "eclate" and i == count - 1 else t)


RINGS = [(.36, -.08, .60, .56), (-.18, -.58, .52, .42), (-.67, -1.00, .38, .28), (-1.08, -1.34, .24, .16)]


def build_tail():
    for k, (x1, x0, r1, r0) in enumerate(RINGS):
        r = lambda x, x0=x0, x1=x1, r0=r0, r1=r1: r0 + (r1 - r0) * (x - x0) / (x1 - x0)
        for s, (a0, a1) in enumerate(((-88, 28), (32, 148), (152, 268))):
            plate(f"anneau{k}_{s}", x0, x1 - .10, a0, a1, r, r, material(IRON, k * 3 + s + 1), f"ring{k}_{s}", rows=4)
        plate(f"cercle{k}", x1 - (.21 if not k else .10), x1, 0, 360, lambda x, r1=r1: r1 + .035, lambda x, r1=r1: r1 + .035, material(BRASS, 14 + k, not k), f"band{k}", rows=3)
    mesh_object("dard", *lathe([(0, .13), (.05, .17), (.12, .12), (.42, .012)], 8), material(BRASS, 18), "sting", Euler((0, -pi / 2, 0)).to_matrix().to_4x4())
    blob("chair", "flesh", 20)
    return {obj.name: obj for obj, _, _ in kit.PARTS}


def place_tail(objects, action, i, count, yaw, short):
    t = 2 * pi * i / count
    long = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Translation((0, 0, GIRTH)) @ Matrix.Diagonal((1 / short, 1, 1, 1))
    sway = lambda x: .055 * sin(t + 1.5 * x) * min(0, x) ** 2
    drop = lambda x: -.17 * min(0, x + .1) ** 2
    groups, hidden = {"flesh": long}, set()
    for k, (x1, x0, *_r) in enumerate(RINGS):
        at = long @ Matrix.Translation((0, sway((x0 + x1) / 2), drop((x0 + x1) / 2)))
        for name in [f"ring{k}_{s}" for s in range(3)] + [f"band{k}"]:
            groups[name] = at
    groups["sting"] = long @ Matrix.Translation((-1.34, sway(-1.4), drop(-1.4)))
    bare = action == "a_nu"
    if bare:
        hidden |= set(groups) - {"flesh"}
    if action == "fissure":
        hidden |= {"ring0_0", "ring1_1", "ring3_0", "band2"}
    scale = 1.06 if bare else .97 if action == "fissure" else .90
    rough = .06 if bare else .025
    nose = .58 if bare else .50
    end = -1.72 if bare else -1.40

    def flesh(q, a):
        x = nose + (end - nose) * q
        r = curve([(-1.75, .02), (-1.40, .13), (-1.0, .27), (-.5, .43), (0, .55), (.3, .57)], x) * scale
        r *= math.sqrt(max(0, 1 - max(0, (x - nose + .30) / .30) ** 3)) * (1 + rough * (sin(3 * a + t) + .8 * sin(6 * x + t)))
        return x, r * sin(a) + sway(x), r * cos(a) + drop(x)
    mould(objects["chair"], flesh)
    settle(groups, hidden, long)
    set_global(crack=1.0 if action == "fissure" else 0.0, t=t)


# ---------- noyau et flaque ----------
def build_core():
    blob("coeur", "core", 20)
    plate("orbite", -.045, .045, 0, 250, lambda x: 1.02, lambda x: 1.02, material(BRASS, 10, True), "orbit", rows=2)
    for k in range(3):
        mesh_object(f"perle{k}", *ball(.15), material(MERCURY, 21 + k), f"pearl{k}")
    return {obj.name: obj for obj, _, _ in kit.PARTS}


def place_core(objects, action, i, count, yaw, short):
    t = 2 * pi * i / count
    beat = 1 + .06 * sin(t)

    def shape(q, a):
        z, w = -cos(pi * q), sin(pi * q)
        swell = .74 * beat * (1 + .05 * sin(3 * a + t) * w + .045 * sin(4 * z - t) + .03 * sin(2 * a - 3 * z - t))
        return w * sin(a) * swell, w * cos(a) * swell, z * swell
    mould(objects["coeur"], shape)
    centre = Matrix.Translation((0, 0, .92 + .04 * sin(t)))
    groups = {"core": centre, "orbit": centre @ Euler((.35, .0, 0)).to_matrix().to_4x4() @ Euler((0, pi / 2, 0)).to_matrix().to_4x4() @ Matrix.Rotation(-t / 3 * 0 + .22 * sin(t), 4, "X")}
    for k in range(3):
        a = 2 * pi * k / 3 + t / 3
        groups[f"pearl{k}"] = centre @ Matrix.Translation((1.12 * cos(a), 1.12 * sin(a), .22 * sin(2 * a))) @ Matrix.Scale((1.0, .8, .9)[k], 4)
    settle(groups, set(), centre)
    set_global(crack=0.0, t=t)


POOL_ROWS, POOL_SIDES = 6, 48


def puddle_mesh():
    return lathe([(k, 1.0) for k in range(POOL_ROWS + 1)], POOL_SIDES)


def mould_puddle(obj, size, t):
    """Nappe lobee, bord arrondi ; meme forme a la fin de segment/eclate et dans flaque/boucle."""
    def shape(q, a):
        edge = .98 * size * (1 + .09 * sin(3 * a + .6) + .06 * sin(5 * a + 2) + .018 * sin(4 * a + t))
        r = edge * (1, 1, .97, .90, .72, .4, .001)[round(q * POOL_ROWS)]
        z = (.0, .03, .075, .10, .11, .11, .11)[round(q * POOL_ROWS)] * min(1, .4 + size)
        return r * cos(a), r * sin(a), z
    mould(obj, shape, POOL_ROWS, POOL_SIDES)


def build_pool():
    mesh_object("nappe", *puddle_mesh(), material(MERCURY, 20, flat=True), "pool")
    for k in range(5):
        mesh_object(f"goutte{k}", *ball(.12, .8), material(MERCURY, 21 + k), f"drop{k}")
    return {obj.name: obj for obj, _, _ in kit.PARTS}


def place_pool(objects, action, i, count, yaw, short):
    t = 2 * pi * i / count if action == "boucle" else 0
    size = {"apparition": (.26, .56, .84, 1.06, 1.0), "boucle": (1, 1, 1, 1), "disparition": (.94, .80, .60, .38, .20)}[action][i]
    mould_puddle(objects["nappe"], size, t)
    groups, hidden = {"pool": Matrix()}, set()
    for k in range(5):
        a = 2 * pi * k / 5 + .5
        name = f"drop{k}"
        if action == "apparition" and i < 3:
            reach, high = (.35, .85, 1.15)[i], (.45, .50, .12)[i]
        elif action == "disparition" and i in (1, 2, 3):
            reach, high = (1.0, .92, .80)[i - 1] + .08 * (k % 2), .05
        else:
            hidden.add(name)
            continue
        groups[name] = Matrix.Translation((reach * cos(a), reach * sin(a), high)) @ Matrix.Scale((1.0, .85, 1.1)[k % 3], 4)
    settle(groups, hidden, Matrix())
    set_global(crack=0.0, t=t)


def settle(groups, hidden, default):
    for obj, group, local in kit.PARTS:
        obj.hide_render = group in hidden
        obj.matrix_world = groups.get(group, default) @ local


def set_global(crack, t):
    for node in kit.GLOBALS.get("crack", []):
        node.outputs[0].default_value = crack
    for node in kit.GLOBALS["drift"]:
        for socket, value in zip(node.inputs, (.16 * cos(t), .16 * sin(t), .10 * sin(t))):
            socket.default_value = value


MODELS = {"tete": (build_head, place_head), "segment": (build_segment, place_segment), "queue": (build_tail, place_tail), "noyau": (build_core, place_core), "flaque": (build_pool, place_pool)}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] + ["all"] * 3
    out, piece = Path(args[0]), args[1]
    out.mkdir(parents=True, exist_ok=True)
    cell, anchor, actions = PIECES[piece]
    kit.CELL, kit.ANCHOR = cell, anchor
    scene, camera = kit.setup()
    IMAGES["crack"] = crack_texture()
    build, place = MODELS[piece]
    objects = build()
    exr = out / f"tmp_{piece}_{args[2].split(',')[0]}_{args[3].split(',')[0]}.exr"
    scene.render.filepath = str(exr)
    side = cell * OVER
    for action, (count, _fps, _loop, turns) in actions.items():
        if args[2] != "all" and action not in args[2].split(","):
            continue
        for turn in range(turns):
            if args[3] != "all" and TURNS[turn] not in args[3].split(","):
                continue
            for i in range(count):
                if args[4] != "all" and str(i) not in args[4].split(","):
                    continue
                yaw, short = heading(turn)
                if piece == "tete":  # profils tournes de quelques degres vers la camera : la gueule reste visible
                    yaw += math.radians({0: -14, 8: 14}.get(turn, 0))
                lip = place(objects, action, i, count, yaw, short)
                bpy.context.view_layer.update()
                bpy.ops.render.render(write_still=True)
                image = bpy.data.images.load(str(exr))
                image.colorspace_settings.name = "Non-Color"
                data = np.empty(side * side * 4, np.float32)
                image.pixels.foreach_get(data)
                bpy.data.images.remove(image)
                data = data.reshape(side, side, 4)[::-1]
                solid = data[..., 3] > .5
                spot = camera.matrix_world.inverted() @ (lip or Vector())
                np.savez_compressed(out / f"{piece}_{action}_{TURNS[turn]}_{i:02d}.npz", key=np.where(solid, np.rint(data[..., 0]), 0).astype(np.uint16), tone=np.where(solid, data[..., 1], 0).astype(np.uint8),
                                    depth=np.where(solid, data[..., 2], 99).astype(np.float16), front=np.zeros((1, 1), np.uint8), lip=np.array([cell / 2 + spot.x * UNIT, cell / 2 - spot.y * UNIT]))
    exr.unlink(missing_ok=True)


if __name__ == "__main__":
    main()
