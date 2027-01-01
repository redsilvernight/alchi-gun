"""Rendu brut de l'Athanor (Blender, Cycles processeur) : matiere, piece, ton, chaleur et profondeur par pixel.

blender -b --factory-startup --python-exit-code 1 -P render.py -- <dossier brut> <action[:phase],...> [direction,...] [images]
"""
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise

sys.path.insert(0, str(Path(__file__).parent))
from poses import ACTIONS, pose  # noqa: E402

CELL, OVER, UNIT = 192, 4, 33.0  # cadre, surechantillonnage, pixels par unite
ANCHOR = (96, 138)  # pixel du sol sous le centre du corps
ELEVATION = math.radians(33)
DIRECTIONS = ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]
TURN = {label: 45 * k for k, label in enumerate(DIRECTIONS)}
TURN.update({"east": 72, "west": 288})  # profils tournes vers la camera : la gueule reste visible
BRICK, IRON, COPPER, FIRE, CRACK, MELT, PATINA = 1, 2, 3, 4, 5, 7, 8
PROFILE = [(0, .70), (.10, .90), (.30, 1.04), (.55, 1.10), (.85, 1.08), (1.10, .98), (1.32, .80), (1.50, .56), (1.60, .34), (1.62, 0)]
HEIGHT = 1.62
pi = math.pi


def radius(z):
    for (z0, r0), (z1, r1) in zip(PROFILE, PROFILE[1:]):
        if z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return 0.0


# ---------- matieres ----------
class Graph:
    def __init__(self, tree):
        self.tree = tree

    def add(self, kind, **props):
        node = self.tree.nodes.new(kind)
        for key, value in props.items():
            setattr(node, key, value)
        return node

    def link(self, value, socket):
        if hasattr(value, "is_output"):
            self.tree.links.new(value, socket)
        else:
            socket.default_value = value

    def math(self, op, *values, clamp=False):
        node = self.add("ShaderNodeMath", operation=op, use_clamp=clamp)
        for value, socket in zip(values, node.inputs):
            self.link(value, socket)
        return node.outputs[0]

    def vec(self, op, *values):
        node = self.add("ShaderNodeVectorMath", operation=op)
        for value, socket in zip(values, node.inputs):
            self.link(value, socket)
        return node.outputs["Value" if op in ("DOT_PRODUCT", "LENGTH", "DISTANCE") else "Vector"]


GLOBALS = {}


def shared(g, name, vector=False):
    """Valeur commune a toutes les matieres, changee a chaque image."""
    node = g.add("ShaderNodeCombineXYZ" if vector else "ShaderNodeValue")
    GLOBALS.setdefault(name, []).append(node)
    return node.outputs[0]


def material(kind, part, image=None, emissive=None):
    mat = bpy.data.materials.new(f"m{kind}_{part}")
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    g = Graph(tree)
    geo = g.add("ShaderNodeNewGeometry")
    normal, position = geo.outputs["Normal"], geo.outputs["Position"]
    depth = g.add("ShaderNodeCameraData").outputs["View Z Depth"]
    identity = float(kind)
    if emissive:
        coords = g.add("ShaderNodeTexCoord").outputs["Object"]
        wave = g.add("ShaderNodeTexNoise", noise_dimensions="4D")
        g.link(g.vec("ADD", coords, shared(g, "drift", True)), wave.inputs["Vector"])
        g.link(shared(g, "wave"), wave.inputs["W"])
        wave.inputs["Scale"].default_value = 4.5
        wave.inputs["Detail"].default_value = 1.0
        swirl = g.math("MULTIPLY", g.math("SUBTRACT", wave.outputs[0], .5), 1.8)
        if emissive == "hearth":
            z = g.add("ShaderNodeSeparateXYZ")
            g.link(coords, z.inputs[0])
            heat = g.math("SUBTRACT", 1.02, g.math("MULTIPLY", z.outputs[2], .78))
        elif emissive == "eye":
            heat = 0.95
        else:
            facing = g.math("ABSOLUTE", g.vec("DOT_PRODUCT", normal, geo.outputs["Incoming"]))
            heat = g.math("ADD", .30, g.math("MULTIPLY", facing, .72))
            swirl = g.math("MULTIPLY", swirl, .3)
            if emissive == "burst":
                z = g.add("ShaderNodeSeparateXYZ")
                g.link(coords, z.inputs[0])
                heat = g.math("ADD", g.math("MULTIPLY", facing, .45), g.math("ADD", 1.12, g.math("MULTIPLY", z.outputs[1], .48)))
        level = shared(g, {"eye": "eyes", "melt": "melt"}.get(emissive, "fire"))
        tone, warm = g.math("MULTIPLY", g.math("ADD", heat, swirl), level, clamp=True), 0.0
    else:
        light = g.math("MAXIMUM", g.vec("DOT_PRODUCT", normal, Vector((-.52, -.48, .74)).normalized()[:]), 0.0)
        sky = g.vec("DOT_PRODUCT", normal, (0, 0, 1))
        occlusion = g.add("ShaderNodeAmbientOcclusion", samples=6)
        occlusion.inputs["Distance"].default_value = .8
        tone = g.math("ADD", g.math("MULTIPLY", light, .70), g.math("ADD", .13, g.math("MULTIPLY", sky, .10)))
        tone = g.math("MULTIPLY", tone, g.math("ADD", .35, g.math("MULTIPLY", occlusion.outputs["AO"], .65)))
        if image:
            tex = g.add("ShaderNodeTexImage", image=image, interpolation="Closest")
            split = g.add("ShaderNodeSeparateColor")
            g.link(tex.outputs[0], split.inputs[0])
            tone = g.math("MULTIPLY", tone, g.math("MULTIPLY", split.outputs[0], 2.0))
            open2 = g.math("GREATER_THAN", split.outputs[1], g.math("SUBTRACT", 1.001, shared(g, "crack2")))
            open3 = g.math("GREATER_THAN", split.outputs[2], g.math("SUBTRACT", 1.001, shared(g, "crack3")))
            crack = g.math("MAXIMUM", open2, open3)
            identity = g.math("ADD", identity, g.math("MULTIPLY", crack, float(CRACK - kind)))
            hot = g.math("MULTIPLY", shared(g, "fire"), g.math("ADD", .82, g.math("MULTIPLY", open3, .20)))
            tone = g.math("ADD", g.math("MULTIPLY", tone, g.math("SUBTRACT", 1.0, crack)), g.math("MULTIPLY", g.math("MINIMUM", hot, .94), crack))
        elif kind in (IRON, COPPER):
            patina = g.add("ShaderNodeTexNoise")
            g.link(g.add("ShaderNodeTexCoord").outputs["Object"], patina.inputs["Vector"])
            patina.inputs["Scale"].default_value = 3.6
            tone = g.math("ADD", tone, g.math("MULTIPLY", g.math("SUBTRACT", patina.outputs[0], .5), .30))
            if kind == COPPER:
                identity = g.math("ADD", identity, g.math("MULTIPLY", g.math("GREATER_THAN", patina.outputs[0], .60), float(PATINA - COPPER)))
        tone = g.math("MINIMUM", g.math("MAXIMUM", tone, 0.0), 1.0)
        toward = g.vec("SUBTRACT", shared(g, "mouth", True), position)
        near = g.math("SUBTRACT", 1.0, g.math("DIVIDE", g.vec("LENGTH", toward), 1.0), clamp=True)
        facing = g.math("MAXIMUM", g.vec("DOT_PRODUCT", g.vec("NORMALIZE", toward), normal), 0.0)
        warm = g.math("MULTIPLY", g.math("MULTIPLY", near, facing), shared(g, "fire"), clamp=True)
    out = g.add("ShaderNodeCombineXYZ")
    g.link(g.math("ADD", g.math("MULTIPLY", identity, 64.0), float(part)), out.inputs[0])
    g.link(g.math("ADD", g.math("FLOOR", g.math("MULTIPLY", tone, 255.0)), g.math("MULTIPLY", warm, .99)), out.inputs[1])
    g.link(depth, out.inputs[2])
    emission = g.add("ShaderNodeEmission")
    g.link(out.outputs[0], emission.inputs[0])
    g.link(emission.outputs[0], g.add("ShaderNodeOutputMaterial").inputs[0])
    return mat


def body_texture():
    """Briques (rouge), fissures de phase 2 (vert) et de phase 3 (bleu) ; u = angle, v = hauteur."""
    width, height = 1024, 320
    rng = random.Random(7)
    img = np.zeros((height, width, 4), np.float32)
    img[..., 0], img[..., 3] = .5, 1
    rows, columns = 11, 26
    for row in range(rows):
        y0, y1 = row * height // rows, (row + 1) * height // rows
        for column in range(-1, columns + 1):
            x0 = int((column + .5 * (row % 2)) * width / columns)
            x1 = int((column + 1 + .5 * (row % 2)) * width / columns)
            shade = .5 * rng.choice([.80, .92, 1.0, 1.0, 1.08, 1.2])
            xs = np.arange(x0, x1) % width
            img[y0:y1, xs, 0] = shade
            img[y1 - 6:y1, xs, 0] = shade * 1.18
            img[y0:y0 + 6, xs, 0] = .24
            img[y0:y1, xs[:7], 0] = .24

    def crack(channel, start, heading, length, thick, branches=2, birth=0.0):
        x, y = start
        steps = max(4, int(length / 40))
        for step in range(steps):
            turn = heading + rng.choice([-.9, -.6, .6, .9])
            nx, ny = x + 46 * math.cos(turn), y + 38 * math.sin(turn)
            now = birth + (1 - birth) * step / steps
            wide = thick * (1 - .55 * step / steps)
            for q in np.linspace(0, 1, 30):
                cx, cy = x + (nx - x) * q, y + (ny - y) * q
                ys = np.arange(max(0, int(cy - wide)), min(height, int(cy + wide) + 1))
                xs = np.arange(int(cx - wide), int(cx + wide) + 1) % width
                img[np.ix_(ys, xs, [channel])] = np.maximum(img[np.ix_(ys, xs, [channel])], 1 - .95 * now)
            if branches and step in (1, 3):
                crack(channel, (nx, ny), heading + rng.choice([-1.2, 1.2]), length * .5, thick * .75, 0, now)
            x, y = nx, ny

    at = lambda degrees, z: ((degrees % 360) / 360 * width, z / HEIGHT * height)
    for degrees, z, heading, length in [(-8, 1.22, 1.9, 200), (34, 1.12, 1.0, 230), (-62, .95, -2.2, 260), (72, .95, -.9, 240), (112, .5, 1.3, 240), (-112, .45, 1.9, 240), (168, 1.05, 1.5, 220), (212, 1.0, -1.2, 260)]:
        crack(1, at(degrees, z), heading, length, 5.0)
    for degrees, z, heading, length in [(-36, 1.12, 2.0, 260), (8, 1.25, 1.2, 230), (60, .75, .9, 300), (95, 1.1, -1.4, 280), (-85, 1.1, -1.5, 300), (-140, .3, 1.5, 300), (140, .3, 1.8, 300), (185, 1.5, -1.5, 160)]:
        crack(2, at(degrees, z), heading, length, 7.0)
    for degrees, row in [(-62, 6), (64, 4), (150, 7), (-155, 5), (100, 7), (-105, 3)]:  # briques tombees
        x, y = at(degrees, row / rows * HEIGHT)
        xs = np.arange(int(x), int(x) + 40) % width
        img[np.ix_(np.arange(int(y) + 5, int(y) + 29), xs, [2])] = .45
    image = bpy.data.images.new("corps", width, height, float_buffer=True, is_data=True)
    image.pixels.foreach_set(img.ravel())
    image.pack()
    return image


# ---------- volumes ----------
PARTS = []


def mesh_object(name, verts, faces, mat, group, local=None, smooth=True):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)
    if smooth:
        mesh.shade_smooth()
    PARTS.append((obj, group, local or Matrix()))
    return obj


def lathe(profile, sides=32):
    verts = [(r * math.sin(2 * pi * k / sides), -r * math.cos(2 * pi * k / sides), z) for z, r in profile for k in range(sides)]
    faces = [(j * sides + k, j * sides + (k + 1) % sides, (j + 1) * sides + (k + 1) % sides, (j + 1) * sides + k)
             for j in range(len(profile) - 1) for k in range(sides)]
    faces += [tuple(range(sides))[::-1], tuple(range((len(profile) - 1) * sides, len(profile) * sides))]
    return verts, faces


def tube(points, radii, sides=12):
    verts, faces = [], []
    for k, point in enumerate(points):
        ahead = Vector(points[min(k + 1, len(points) - 1)]) - Vector(points[max(k - 1, 0)])
        frame = ahead.to_track_quat("Z", "Y").to_matrix()
        verts += [Vector(point) + frame @ Vector((radii[k] * math.cos(2 * pi * s / sides), radii[k] * math.sin(2 * pi * s / sides), 0)) for s in range(sides)]
    for k in range(len(points) - 1):
        faces += [(k * sides + s, k * sides + (s + 1) % sides, (k + 1) * sides + (s + 1) % sides, (k + 1) * sides + s) for s in range(sides)]
    faces += [tuple(range(sides))[::-1], tuple(range((len(points) - 1) * sides, len(points) * sides))]
    return verts, faces


def ball(r, squash=1.0):
    return lathe([(-r * squash * math.cos(pi * k / 8), max(.001, r * math.sin(pi * k / 8))) for k in range(9)], 14)


def on_body(degrees, z, out=0.0):
    a = math.radians(degrees)
    r = radius(z) + out
    return Vector((r * math.sin(a), -r * math.cos(a), z))


def arc(a0, a1, z_low, z_high, inner, outer, steps=14):
    """Bande courbe collee au corps ; z_low et z_high sont des fonctions de l'angle."""
    verts, faces = [], []
    for k in range(steps + 1):
        a = a0 + (a1 - a0) * k / steps
        low, high = z_low(a), z_high(a)
        verts += [on_body(a, low, inner), on_body(a, low, outer), on_body(a, high, outer), on_body(a, high, inner)]
    for k in range(steps):
        b = k * 4
        faces += [(b + s, b + 4 + s, b + 4 + (s + 1) % 4, b + (s + 1) % 4) for s in range(4)]
    faces += [(3, 2, 1, 0), tuple(steps * 4 + s for s in range(4))]
    return verts, faces


def fang(degrees, z, tip, wide, out):
    left, right = on_body(degrees - wide, z, out), on_body(degrees + wide, z, out)
    back = [v * .88 + Vector((0, 0, v.z * .12)) for v in (left, right)]
    return [left, right, back[1], back[0], on_body(degrees, tip, out - .02)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)]


MOUTH_ANGLE = 43


def build():
    image = body_texture()
    dense = [(HEIGHT * k / 40, max(.001, radius(HEIGHT * k / 40))) for k in range(41)]
    verts, faces = lathe(dense, 72)
    body = mesh_object("corps", verts, faces, material(BRICK, 1, image), "body")
    uv = body.data.uv_layers.new(name="u")
    for poly in body.data.polygons:
        angles = [math.atan2(verts[body.data.loops[l].vertex_index][0], -verts[body.data.loops[l].vertex_index][1]) % (2 * pi) for l in poly.loop_indices]
        wrap = max(angles) - min(angles) > pi
        for l, a in zip(poly.loop_indices, angles):
            uv.data[l].uv = ((a + (2 * pi if wrap and a < pi else 0)) / (2 * pi), verts[body.data.loops[l].vertex_index][2] / HEIGHT)
    # Foyer : cavite creusee dans le corps, tapissee de feu.
    hearth = material(FIRE, 2, emissive="hearth")
    cut = []
    for y in (-1.5, -.15):
        for k in range(20):
            a = 2 * pi * k / 20
            cut.append((.84 * math.copysign(abs(math.cos(a)) ** .7, math.cos(a)), y, .60 + .42 * math.copysign(abs(math.sin(a)) ** .8, math.sin(a))))
    cutter = mesh_object("creux", cut, [(k, (k + 1) % 20, 20 + (k + 1) % 20, 20 + k) for k in range(20)] + [tuple(range(20))[::-1], tuple(range(20, 40))], hearth, "none")
    PARTS.pop()
    bpy.context.view_layer.update()
    import bmesh
    for obj in (cutter, body):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(obj.data)
        bm.free()
    mod = body.modifiers.new("creux", "BOOLEAN")
    mod.operation, mod.object, mod.solver, mod.material_mode = "DIFFERENCE", cutter, "EXACT", "TRANSFER"
    result = bpy.data.meshes.new_from_object(body.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    body.modifiers.clear()
    body.data = result
    bpy.data.objects.remove(cutter)

    iron = lambda part: material(IRON, part)
    lip, band, stack, limb, foot, copper = iron(3), iron(4), iron(5), iron(6), iron(7), material(COPPER, 8)
    # Visiere et machoire : arcs de fonte, dents en grille.
    top = lambda a: 1.00 + .10 * math.cos(math.radians(a * 2))
    mesh_object("visiere", *arc(-56, 56, lambda a: top(a) - .13 - .16 * (abs(a) / 50) ** 2, lambda a: top(a) + .07, -.10, .24), lip, "brow", smooth=False)
    for a in (-39, -20, 0, 20, 39):
        mesh_object("dent", *fang(a, .93 - .10 * (abs(a) / 50) ** 2, .52 if a else .60, 6.2, .19), lip, "brow", smooth=False)
    mesh_object("machoire", *arc(-56, 56, lambda a: .06 + .12 * (abs(a) / 50) ** 2, lambda a: .27 + .26 * (abs(a) / 50) ** 2, -.12, .34), lip, "jaw", smooth=False)
    for a in (-30, -10, 10, 30):
        mesh_object("croc", *fang(a, .27, .72, 6.0, .28), lip, "jaw", smooth=False)
    for a in (-55, 55):
        mesh_object("charniere", *ball(.17), copper, "body", Matrix.Translation(on_body(a, .52, .10)))
    # Cerclages et rivets.
    mesh_object("socle", *lathe([(-.10, .55), (-.08, .80), (.04, .92), (.12, .95), (.14, .80)], 40), band, "body")
    mesh_object("cercle", *arc(44, 316, lambda a: 1.16, lambda a: 1.28, -.05, .06, 48), band, "body", smooth=False)
    mesh_object("bas", *arc(54, 306, lambda a: .33, lambda a: .43, -.05, .055, 36), band, "body", smooth=False)
    for a in range(30, 330, 30):
        mesh_object("rivet", *ball(.045), copper, "body", Matrix.Translation(on_body(a + 15, 1.22, .07)))
    # Regards : deux trous de surveillance inegaux, chacun sous une paupiere de fonte.
    for a, size, slope in ((-19, .175, .32), (20, .125, -.45)):
        spot = on_body(a, 1.27, .03)
        face = Euler((math.radians(72), 0, math.radians(a))).to_matrix().to_4x4()
        mesh_object("bague", *lathe([(-.06, size + .05), (.07, size + .055), (.085, size), (0, size * .9)], 18), band, "body", Matrix.Translation(spot) @ face, smooth=False)
        mesh_object("regard", *lathe([(.0, size * .95), (.05, size * .95)], 14), material(FIRE, 9, emissive="eye"), "body", Matrix.Translation(spot) @ face)
        lid = Matrix.Translation(spot + Vector((0, -.02, size * 1.05))) @ Euler((.15, slope, math.radians(a))).to_matrix().to_4x4()
        w = size * 1.45
        box = [(x, y, z) for x in (-w, w) for y in (-.12, .06) for z in (-.045, .055)]
        mesh_object("paupiere", box, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], lip, "body", lid, smooth=False)
    # Cheminee coudee, en trois troncons articules.
    mesh_object("embase", *lathe([(-.1, .40), (.08, .38), (.14, .30)], 24), band, "stack0", smooth=False)
    mesh_object("tuyau1", *lathe([(0, .31), (.40, .27), (.41, .34), (.50, .34), (.51, .2)], 24), stack, "stack0")
    mesh_object("tuyau2", *lathe([(-.05, .26), (.30, .25), (.31, .31), (.39, .31), (.40, .2)], 24), stack, "stack1")
    mesh_object("tuyau3", *lathe([(-.05, .24), (.12, .25), (.20, .36), (.28, .38), (.29, .26), (.12, .15)], 24), stack, "stack2")
    mesh_object("chapeau", *lathe([(0, .42), (.05, .41), (.16, .12), (.18, .07), (.25, .08), (.28, .001)], 20), copper, "lid", smooth=False)
    shards = []
    for k in range(8):
        a = 2 * pi * k / 8
        shards.append((k, a))
    teeth = [(.29 * math.cos(a), .29 * math.sin(a), -.02) for _, a in shards] + [(.29 * math.cos(a + .39), .29 * math.sin(a + .39), .10 + .13 * ((k * 5) % 3)) for k, a in shards]
    mesh_object("cassure", teeth, [f for k in range(8) for f in ((k, (k + 1) % 8, 8 + k), (8 + k, (k + 1) % 8, k))], stack, "stub", smooth=False)
    # Alambic de cuivre, epaule droite : bulbe et col de cygne.
    mesh_object("bulbe", *lathe([(-.22, .16), (-.12, .29), (.05, .33), (.20, .27), (.32, .13), (.42, .09)], 22), copper, "body", Matrix.Translation((.62, .34, 1.42)) @ Matrix.Rotation(.42, 4, "Y"))
    neck = [(.78, .33, 1.78), (.86, .33, 1.98), (1.02, .34, 2.08), (1.20, .35, 2.02), (1.30, .36, 1.82), (1.32, .36, 1.52), (1.28, .36, 1.22), (1.16, .36, .98), (.98, .34, .84)]
    mesh_object("col", *tube(neck, [.10, .095, .09, .085, .08, .075, .075, .075, .075]), copper, "body")
    mesh_object("bride", *ball(.12), band, "body", Matrix.Translation((1.31, .36, 1.60)))
    # Dos : trappe a cendres.
    mesh_object("trappe", *arc(157, 203, lambda a: .50, lambda a: .98, -.04, .09, 8), band, "body", smooth=False)
    for z in (.60, .74, .88):
        mesh_object("fente", *arc(164, 196, lambda a, z=z: z - .035, lambda a, z=z: z + .035, .0, .10, 6), material(FIRE, 10, emissive="eye"), "body", smooth=False)
    # Pattes.
    for k in range(4):
        mesh_object("hanche", *ball(.27), band, f"hip{k}")
        mesh_object("cuisse", *lathe([(0, .20), (.25, .25), (.55, .20), (.72, .17)], 14), limb, f"thigh{k}")
        mesh_object("genou", *ball(.225), copper, f"knee{k}")
        mesh_object("tibia", *lathe([(0, .17), (.10, .17), (.12, .24), (.30, .25), (.62, .16), (.64, .21), (.72, .21), (.74, .14), (.86, .13)], 14), limb, f"shin{k}")
        mesh_object("cheville", *lathe([(.0, .25), (.10, .22), (.18, .13)], 14), foot, f"foot{k}")
        for spread in (-.65, 0, .65):
            toe = tube([(0, 0, .10), (.20 * math.sin(spread), -.20 * math.cos(spread), .13), (.40 * math.sin(spread), -.40 * math.cos(spread), .0)], [.12, .11, .025], 8)
            mesh_object("griffe", *toe, foot, f"foot{k}")
    # Feu libre et metal fondu, reformes a chaque image.
    flame, melt = material(FIRE, 11, emissive="flame"), material(MELT, 12, emissive="melt")
    for k in range(3):
        mesh_object(f"flamme{k}", *tube([(0, 0, j * .1) for j in range(9)], [.1] * 9), flame, f"flame{k}")
    blast = material(FIRE, 13, emissive="burst")
    for k in range(6):
        mesh_object(f"gerbe{k}", *tube([(0, 0, j * .1) for j in range(9)], [.1] * 9), blast, f"burst{k}")
    for k in range(len(DRIPS)):
        mesh_object(f"coulure{k}", *tube([(0, 0, j * .1) for j in range(9)], [.1] * 9), melt, f"drip{k}")
        mesh_object(f"goutte{k}", *ball(.075, 1.5), melt, f"drop{k}")
    mesh_object("flaque", *lathe([(0, 1.0), (.05, .97), (.07, .85)], 40), melt, "pool")


DRIPS = [(-30, .30, .62, .11), (4, .27, .80, .13), (33, .30, .5, .10), (-68, .95, .62, .085), (72, .75, .7, .095), (112, .9, .6, .085), (-118, .8, .75, .10), (160, .45, .6, .09), (-165, 1.0, .5, .08)]


def reshape(obj, points, radii):
    verts, _ = tube(points, radii)
    obj.data.vertices.foreach_set("co", [c for v in verts for c in v])
    obj.data.update()


def bone(start, end):
    return Matrix.Translation(start) @ (end - start).to_track_quat("Z", "Y").to_matrix().to_4x4()


def place(p, angle):
    root = Matrix.Rotation(angle, 4, "Z")
    s = p["squash"]
    body = root @ Matrix.Translation((p["x"], p["y"], .62 + p["z"])) @ Euler((p["pitch"], p["roll"], 0)).to_matrix().to_4x4() @ Matrix.Diagonal((1 - s * .6, 1 - s * .6, 1 + s, 1))
    groups = {"body": body}
    # Un pitch positif baisse l'avant (-y).
    hinge = Vector((0, -.72, .06))
    jaw = max(0.0, p["jaw"])
    groups["jaw"] = body @ Matrix.Translation(hinge + Vector((0, -.06 * jaw, -.10 * jaw))) @ Matrix.Rotation(.62 * jaw, 4, "X") @ Matrix.Translation(-hinge)
    groups["brow"] = body @ Matrix.Translation((0, -.02 * jaw, .16 * jaw + .03 * p["brow"])) @ Matrix.Translation((0, -.6, 1)) @ Matrix.Rotation(-.22 * jaw, 4, "X") @ Matrix.Translation((0, .6, -1))
    bend, side = p["stack"], p["stack_side"]
    turn = lambda f, g: Euler((-f, g, 0)).to_matrix().to_4x4()
    groups["stack0"] = body @ Matrix.Translation((-.34, .20, 1.44)) @ turn(.10 + bend * .35, -.22 + side * .3)
    groups["stack1"] = groups["stack0"] @ Matrix.Translation((0, 0, .48)) @ turn(.22 + bend * .6, -.30 + side * .6)
    groups["stack2"] = groups["stack1"] @ Matrix.Translation((0, 0, .38)) @ turn(-.18 + bend * .6, .42 + side * .6)
    groups["lid"] = groups["stack2"] @ Matrix.Translation((-.34, 0, .28)) @ Matrix.Rotation(-1.15 * p["lid"], 4, "Y") @ Matrix.Translation((.34, 0, .03 + .06 * p["lid"]))
    hidden = {"stack1", "stack2", "lid"} if p["broken"] else {"stub"}
    groups["stub"] = groups["stack0"] @ Matrix.Translation((0, 0, .50))
    for k, foot in enumerate(p["feet"]):
        sx, sy = math.copysign(1, foot[0]), -1 if k < 2 else 1
        hip = body @ Vector((sx * .66, sy * .52, .02))
        ankle = root @ Vector((foot[0], foot[1], foot[2] + .12))
        upper, lower = .74, .90
        reach = ankle - hip
        length = min(reach.length, (upper + lower) * .995)
        along = reach.normalized()
        ankle = hip + along * length
        out = root.to_3x3() @ Vector((sx * .75, sy * .45, 0)) + Vector((0, 0, 1.0))
        out = (out - along * out.dot(along)).normalized()
        a = (upper ** 2 - lower ** 2 + length ** 2) / (2 * length)
        knee = hip + along * a + out * math.sqrt(max(0, upper ** 2 - a ** 2))
        groups[f"hip{k}"], groups[f"knee{k}"] = Matrix.Translation(hip), Matrix.Translation(knee)
        groups[f"thigh{k}"], groups[f"shin{k}"] = bone(hip, knee), bone(knee, ankle)
        yaw = math.atan2(sx * .55, 1.0 if sy < 0 else -.7)
        groups[f"foot{k}"] = Matrix.Translation(ankle - Vector((0, 0, .12))) @ root @ Matrix.Rotation(yaw, 4, "Z")
    t = 2 * pi * p["time"]
    top = groups["stack0"] @ Vector((0, 0, .52)) if p["broken"] else groups["stack2"] @ Vector((0, 0, .24))
    tip = max(p["tip"], .45 if p["broken"] and p["fire"] > .5 else 0)
    objects = {obj.name: obj for obj, _, _ in PARTS}
    back = root.to_3x3() @ Vector((0, 1, 0))
    for k in range(3):
        groups[f"flame{k}"] = Matrix.Translation(top + Vector((.11 * (k - 1), 0, 0)))
        if tip < .08:
            hidden.add(f"flame{k}")
            continue
        size = tip * (.95 if k == 1 else .6) * (1 + .18 * math.sin(t * 2 + k * 2))
        blow = back * max(0.0, p["stack"]) * .8
        reshape(objects[f"flamme{k}"], [Vector((.09 * j / 8 * math.sin(t + k * 2 + j * .8), 0, size * j / 8)) + blow * size * (j / 8) ** 1.5 for j in range(9)],
                [size * w for w in (.16, .22, .25, .235, .20, .15, .10, .05, .008)])
    for k in range(6):
        groups[f"burst{k}"] = body
        if p["burst"] < .08:
            hidden.add(f"burst{k}")
            continue
        size = p["burst"] * (.75 + .25 * ((k * 7) % 3) / 2)
        spread = (k - 2.5) / 2.5
        aim = Vector((spread * .62, -1, .12 + .16 * ((k * 5) % 3 - 1))).normalized()
        start = Vector((spread * .40, -.85, .58))
        reshape(objects[f"gerbe{k}"], [start + aim * size * 1.15 * j / 8 + Vector((.07 * math.sin(j * 1.1 + k * 2), 0, .09 * math.sin(j * .9 + k * 1.7))) * (j / 8) for j in range(9)],
                [size * w for w in (.18, .25, .28, .24, .26, .20, .11, .06, .008)])
    for k, (degrees, z, length, thick) in enumerate(DRIPS):
        amount = p["drip"]
        groups[f"drip{k}"] = body
        phase = (p["flow"] + k * .37) % 1.0
        if amount < .06:
            hidden |= {f"drip{k}", f"drop{k}"}
            continue
        run = length * amount * (.85 + .15 * math.sin(2 * pi * (p["flow"] + k * .3)))
        path = []
        for j in range(9):
            level = z - run * j / 8
            path.append(on_body(degrees, max(0, level), .05 if k > 2 else .22) + Vector((0, 0, min(0, level))))
        reshape(objects[f"coulure{k}"], path, [thick * w for w in (.75, .8, .7, .62, .60, .64, .85, 1.05, .55)])
        start = body @ path[-1]
        fall = start - Vector((0, 0, phase ** 2 * 1.1))
        groups[f"drop{k}"] = Matrix.Translation(fall)
        if fall.z < .08 or p["pool"] > 0 or amount < .5:
            hidden.add(f"drop{k}")
    if p["pool"] < .05:
        hidden.add("pool")
    groups["pool"] = root @ Matrix.Translation((0, -.45, 0)) @ Matrix.Diagonal((.4 + 1.15 * p["pool"], .4 + .85 * p["pool"], .8, 1))
    for obj, group, local in PARTS:
        obj.hide_render = group in hidden
        obj.matrix_world = groups.get(group, body) @ local
    values = {"fire": p["fire"], "eyes": p["eyes"] * min(1.05, .35 + p["fire"]), "melt": max(.35, min(1.0, p["fire"] + .22)), "crack2": p["crack2"], "crack3": p["crack3"], "wave": .5 * math.sin(t)}
    for name, value in values.items():
        for node in GLOBALS.get(name, []):
            node.outputs[0].default_value = value
    for name, value in {"mouth": body @ Vector((0, -1.25, .55)), "drift": Vector((.25 * math.cos(t), 0, -.3 * math.cos(t)))}.items():
        for node in GLOBALS.get(name, []):
            for socket, part in zip(node.inputs, value):
                socket.default_value = part
    return body


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("vide")
    scene.render.engine = "CYCLES"
    c = scene.cycles
    c.device, c.samples, c.use_denoising, c.use_adaptive_sampling, c.max_bounces = "CPU", 1, False, False, 0
    c.pixel_filter_type = "BOX"
    c.filter_width = .01
    r = scene.render
    r.resolution_x = r.resolution_y = CELL * OVER
    r.film_transparent, r.use_persistent_data = True, True
    r.image_settings.file_format, r.image_settings.color_depth, r.image_settings.color_mode = "OPEN_EXR", "32", "RGBA"
    scene.view_settings.view_transform = "Raw"
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    bpy.context.collection.objects.link(camera)
    camera.data.type, camera.data.ortho_scale = "ORTHO", CELL / UNIT
    camera.rotation_euler = (pi / 2 - ELEVATION, 0, 0)
    lift = (ANCHOR[1] - CELL / 2) / UNIT
    up = Vector((0, math.sin(ELEVATION), math.cos(ELEVATION)))
    camera.location = up * lift + Vector((0, -math.cos(ELEVATION), math.sin(ELEVATION))) * 10
    scene.camera = camera
    return scene, camera


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    out = Path(args[0])
    out.mkdir(parents=True, exist_ok=True)
    wanted = args[2].split(",") if len(args) > 2 and args[2] != "all" else DIRECTIONS
    only = [int(v) for v in args[3].split(",")] if len(args) > 3 else None
    scene, camera = setup()
    build()
    exr = out / f"tmp_{args[1].replace(':', '').split(',')[0]}.exr"
    scene.render.filepath = str(exr)
    side = CELL * OVER
    for job in args[1].split(","):
        action, _, phase = job.partition(":")
        phase = int(phase or {"phase3": 2, "death": 3}.get(action, 1))
        count = ACTIONS[action][0]
        for direction in wanted:
            for i in only or range(count):
                body = place(pose(action, i, count, phase), math.radians(TURN[direction]))
                bpy.context.view_layer.update()
                bpy.ops.render.render(write_still=True)
                image = bpy.data.images.load(str(exr))
                image.colorspace_settings.name = "Non-Color"
                data = np.empty(side * side * 4, np.float32)
                image.pixels.foreach_get(data)
                bpy.data.images.remove(image)
                data = data.reshape(side, side, 4)[::-1]
                solid = data[..., 3] > .5
                key = np.where(solid, np.rint(data[..., 0]), 0).astype(np.uint16)
                tone = np.floor(data[..., 1])
                mouth = camera.matrix_world.inverted() @ (body @ Vector((0, -1.12, .58)))
                np.savez_compressed(out / f"{action}_p{phase}_{direction}_{i:02d}.npz", key=key, tone=np.where(solid, tone, 0).astype(np.uint8),
                                    warm=np.where(solid, (data[..., 1] - tone) * 255, 0).astype(np.uint8),
                                    depth=np.where(solid, data[..., 2], 99).astype(np.float16),
                                    mouth=np.array([CELL / 2 + mouth.x * UNIT, CELL / 2 - mouth.y * UNIT]))
    exr.unlink(missing_ok=True)


if __name__ == "__main__":
    main()
