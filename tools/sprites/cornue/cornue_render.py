"""Rendu brut de La Cornue (Blender, Cycles processeur) : matiere, ton, profondeur et seuils de liquide par pixel.

blender -b --factory-startup --python-exit-code 1 -P cornue_render.py -- <dossier brut> <action:phase,...|all> [direction,...] [image,...]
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
sys.path[:0] = [str(HERE), str(HERE.parent / "athanor")]
import render as kit  # noqa: E402  volumes, noeuds et camera de L'Athanor
from cornue_poses import ACTIONS, pose, variants  # noqa: E402
from render import DIRECTIONS, ELEVATION, OVER, UNIT, Graph, ball, bone, lathe, mesh_object, reshape, shared, tube  # noqa: E402

kit.CELL, kit.ANCHOR = CELL, ANCHOR = 288, (144, 212)
GLASS, BRASS, COPPER, LIQUID, CRACK, SHINE = 1, 2, 3, 4, 5, 6
BULB = 1  # piece de la panse, seule a porter le masque de liquide
pi = math.pi
GIRTH, TALL, LIFT = .95, .90, 1.60  # rayons de la panse, hauteur de son centre
RIGHT, UP = Vector((1, 0, 0)), Vector((0, math.sin(ELEVATION), math.cos(ELEVATION)))
VIEW = Vector((0, -math.cos(ELEVATION), math.sin(ELEVATION)))  # vers la camera
NECK = 40
FLAT = .5
SHARDS = 12


def material(kind, part, image=None):
    mat = bpy.data.materials.new(f"c{kind}_{part}")
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    g = Graph(mat.node_tree)
    m = g.math
    normal = g.add("ShaderNodeNewGeometry").outputs["Normal"]
    depth = g.add("ShaderNodeCameraData").outputs["View Z Depth"]
    dot = lambda v: g.vec("DOT_PRODUCT", normal, tuple(v))
    light = m("MAXIMUM", dot(Vector((-.52, -.48, .74)).normalized()), 0.0)
    facing, side, high = m("ABSOLUTE", dot(VIEW)), dot(RIGHT), dot(UP)
    fresnel = m("SUBTRACT", 1.0, facing)
    identity = float(kind)
    inside = lambda v, centre, half: m("COMPARE", v, centre, half)
    if kind == GLASS:
        tone = m("ADD", m("ADD", .20, m("MULTIPLY", light, .26)), m("MULTIPLY", m("POWER", fresnel, 1.6), .62))
        if part == BULB:
            window = m("MULTIPLY", inside(side, -.42, .13), inside(high, .44, .15))
            glint = m("MULTIPLY", inside(side, -.50, .06), inside(high, .14, .07))
            low = m("MULTIPLY", m("MULTIPLY", inside(side, .62, .10), inside(high, -.48, .16)), inside(facing, .58, .07))
            shine = m("MAXIMUM", m("MAXIMUM", window, glint), low)
            identity = m("ADD", identity, m("MULTIPLY", shine, float(SHINE - GLASS)))
            tone = m("ADD", m("MULTIPLY", tone, m("SUBTRACT", 1.0, shine)), m("ADD", m("MULTIPLY", window, .95), m("ADD", m("MULTIPLY", glint, .7), m("MULTIPLY", low, .45))))
        elif part in (2, 3):
            tone = m("ADD", tone, m("MULTIPLY", inside(side, -.45, .20), .36))
        else:
            tone = m("ADD", .36, m("MULTIPLY", light, .62))
        if image:
            split = g.add("ShaderNodeSeparateColor")
            g.link(g.add("ShaderNodeTexImage", image=image, interpolation="Closest").outputs[0], split.inputs[0])
            crack = m("MAXIMUM", m("GREATER_THAN", split.outputs[1], m("SUBTRACT", 1.001, shared(g, "crack"))), m("GREATER_THAN", split.outputs[2], m("SUBTRACT", 1.001, shared(g, "crack3"))))
            identity = m("ADD", m("MULTIPLY", identity, m("SUBTRACT", 1.0, crack)), m("MULTIPLY", crack, float(CRACK)))
            tone = m("ADD", m("MULTIPLY", tone, m("SUBTRACT", 1.0, crack)), m("MULTIPLY", crack, .70))
    elif kind == LIQUID:
        tone = m("ADD", .12, m("ADD", m("MULTIPLY", light, .56), m("MULTIPLY", m("POWER", facing, 2.0), .20)))
        tone = m("ADD", tone, m("MULTIPLY", m("MULTIPLY", inside(side, -.40, .16), inside(high, .45, .18)), .5))
        if part == 3:  # col plein : le bord reste en verre
            edge = m("LESS_THAN", facing, .42)
            identity = m("ADD", identity, m("MULTIPLY", edge, float(GLASS - LIQUID)))
            tone = m("ADD", tone, m("MULTIPLY", edge, .35))
    else:
        occlusion = g.add("ShaderNodeAmbientOcclusion", samples=6)
        occlusion.inputs["Distance"].default_value = .5
        tone = m("ADD", m("MULTIPLY", light, .74), m("ADD", .14, m("MULTIPLY", dot((0, 0, 1)), .10)))
        tone = m("MULTIPLY", tone, m("ADD", .45, m("MULTIPLY", occlusion.outputs["AO"], .55)))
        tone = m("ADD", tone, m("MULTIPLY", inside(side, -.45, .16), .10))
    tone = m("MINIMUM", m("MAXIMUM", tone, 0.0), 1.0)
    out = g.add("ShaderNodeCombineXYZ")
    g.link(m("ADD", m("MULTIPLY", identity, 64.0), float(part)), out.inputs[0])
    g.link(m("FLOOR", m("MULTIPLY", tone, 255.0)), out.inputs[1])
    g.link(depth, out.inputs[2])
    emission = g.add("ShaderNodeEmission")
    g.link(out.outputs[0], emission.inputs[0])
    g.link(emission.outputs[0], g.add("ShaderNodeOutputMaterial").inputs[0])
    return mat


def crack_texture():
    """Fissures de phase 2 (vert) et de rupture (bleu) ; la valeur donne l'ordre d'apparition."""
    width, height = 1024, 512
    rng = random.Random(11)
    img = np.zeros((height, width, 4), np.float32)
    img[..., 3] = 1

    def crack(channel, x, y, heading, length, thick, branches=2, birth=0.0):
        steps = max(3, int(length / 42))
        for step in range(steps):
            turn = heading + (.55 if step % 2 else -.55) + rng.uniform(-.25, .25)
            nx, ny = x + 44 * math.cos(turn), y + 40 * math.sin(turn)
            value = 1 - .95 * (birth + (1 - birth) * step / steps)
            for q in np.linspace(0, 1, 30):
                cx, cy = x + (nx - x) * q, y + (ny - y) * q
                ys = np.arange(max(0, int(cy - thick)), min(height, int(cy + thick) + 1))
                xs = np.arange(int(cx - thick), int(cx + thick) + 1) % width
                img[np.ix_(ys, xs, [channel])] = np.maximum(img[np.ix_(ys, xs, [channel])], value)
            if branches and step in (1, 3):
                crack(channel, nx, ny, heading + rng.choice([-1.15, 1.15]), length * .45, thick, 0, birth + (1 - birth) * step / steps)
            x, y = nx, ny

    for k in range(6):  # une grande fissure par face, visible sous tous les angles
        crack(1, (k * 60 + 22) / 360 * width, 400 - 40 * (k % 2), -1.45 - .3 * (k % 3), 230, 2.7)
    for k in range(9):
        crack(2, (k * 40 + 8) / 360 * width, 180 + 70 * (k % 3), rng.uniform(-2.6, -.4) * (1 if k % 2 else -1), 260, 3.2)
    image = bpy.data.images.new("fissures", width, height, float_buffer=True, is_data=True)
    image.pixels.foreach_set(img.ravel())
    image.pack()
    return image


def on_bulb(degrees, z, out=0.0):
    a = math.radians(degrees)
    r = GIRTH * math.sqrt(max(0, 1 - (z / TALL) ** 2)) + out
    return Vector((r * math.sin(a), -r * math.cos(a), z))


def ring(radius, thick, z=0.0, sides=32):
    return lathe([(z + thick * math.sin(2 * pi * k / 8), radius + thick * math.cos(2 * pi * k / 8)) for k in range(9)], sides)


def splinter(length, wide, thick, lean):
    """Eclat pointu a facettes, axe +Z, pointe dehors."""
    mid = length * .36
    verts = [(0, 0, 0), (wide, 0, mid), (lean, thick, mid * 1.15), (-wide * .8, 0, mid * .8), (lean, -thick, mid * 1.05), (lean * 1.5, 0, length)]
    return verts, [(0, 2, 1), (0, 3, 2), (0, 4, 3), (0, 1, 4), (5, 1, 2), (5, 2, 3), (5, 3, 4), (5, 4, 1)]


def build():
    rows, columns = 28, 64
    verts, faces = lathe([(-TALL * math.cos(pi * k / rows), max(.001, GIRTH * math.sin(pi * k / rows))) for k in range(rows + 1)], columns)
    bulb = mesh_object("panse", verts, faces, material(GLASS, BULB, crack_texture()), "bulb")
    uv = bulb.data.uv_layers.new(name="u")
    for poly in bulb.data.polygons:
        points = [verts[bulb.data.loops[l].vertex_index] for l in poly.loop_indices]
        angles = [math.atan2(v[0], -v[1]) % (2 * pi) for v in points]
        wrap = max(angles) - min(angles) > pi
        for l, a, v in zip(poly.loop_indices, angles, points):
            uv.data[l].uv = ((a + (2 * pi if wrap and a < pi else 0)) / (2 * pi), math.acos(max(-1, min(1, -v[2] / TALL))) / pi)
    brass, limb, foot, copper, beak = material(BRASS, 5), material(BRASS, 6), material(BRASS, 7), material(COPPER, 8), material(BRASS, 9)
    mesh_object("goulot", *lathe([(.70, .60), (.80, .42), (.92, .29), (1.12, .235)], 32), material(GLASS, 2), "bulb")
    mesh_object("collier", *lathe([(1.02, .24), (1.03, .34), (1.10, .37), (1.18, .34), (1.20, .30), (1.27, .30), (1.29, .22)], 24), copper, "collar", smooth=False)
    # Col : un seul tube reforme a chaque image ; ses anneaux passent du verre au liquide.
    neck = mesh_object("col", *tube([(0, 0, j * .05) for j in range(NECK + 1)], [.1] * (NECK + 1), 14), material(GLASS, 2), "neck")
    neck.data.materials.append(material(LIQUID, 3))
    neck.data.materials.append(material(LIQUID, 4))
    for k in range(2):
        mesh_object(f"bague{k}", *lathe([(-.085, .15), (-.08, .225), (0, .25), (.08, .225), (.085, .15)], 18), copper, f"band{k}", smooth=False)
    # Bec verseur : manchon, cone et levre evasee en trompe, sans renflement qui ferait une tete.
    mesh_object("manchon", *lathe([(-.08, .14), (-.07, .215), (.0, .235), (.07, .215), (.08, .16)], 20), copper, "beak", smooth=False)
    mesh_object("bec", *lathe([(.06, .175), (.30, .13), (.50, .115), (.62, .15), (.72, .235), (.77, .255), (.78, .20), (.66, .06)], 20), beak, "beak")
    # Berceau de laiton : anneau bas, quatre griffes et leurs rivets.
    mesh_object("berceau", *ring(.66, .075, -.66), brass, "body")
    for k, degrees in enumerate((-50, 50, -132, 132)):
        path = [on_bulb(degrees, -.66 + .60 * j / 8, .05) for j in range(9)]
        mesh_object("griffe", *tube(path, [.085, .085, .085, .08, .08, .075, .075, .08, .05], 8), brass, "body")
        mesh_object("rivet", *ball(.10), copper, "body", Matrix.Translation(on_bulb(degrees, -.12, .09)))
        mesh_object("hanche", *ball(.15), copper, f"hip{k}")
        mesh_object("cuisse", *lathe([(0, .09), (.3, .115), (.60, .085)], 12), limb, f"thigh{k}")
        mesh_object("genou", *ball(.145), copper, f"knee{k}")
        mesh_object("tibia", *lathe([(0, .10), (.2, .105), (.70, .075), (.72, .125), (.82, .125), (.84, .075), (.95, .075)], 12), limb, f"shin{k}")
        mesh_object("pied", *lathe([(0, .19), (.06, .20), (.12, .15), (.20, .08)], 16), foot, f"foot{k}")
    # Noyau, eclats, jet, goutte et flaque.
    mesh_object("noyau", *lathe([(-math.cos(pi * k / 20), max(.001, math.sin(pi * k / 20))) for k in range(21)], 32), material(LIQUID, 10), "core")
    for k in range(SHARDS):
        size = (1.0, .66, .82)[k % 3]
        mesh_object(f"eclat{k}", *splinter(1.12 * size, .25 * size, .13 * size, (.05, -.04, .02)[k % 3]), material(GLASS, 20 + k), f"shard{k}", smooth=False)
    wet = material(LIQUID, 11)
    mesh_object("jet", *tube([(0, 0, j * .1) for j in range(9)], [.1] * 9), wet, "jet")
    mesh_object("goutte", *ball(.085, 1.5), wet, "drop")
    mesh_object("flaque", *lathe([(0, 1.0), (.05, .97), (.07, .85)], 40), material(LIQUID, 12), "pool")
    # Noms de Blender uniques : les pieces animees une a une se retrouvent par leur nom.
    return {obj.name: obj for obj, _, _ in kit.PARTS}


def station(values, s):
    """Interpolation douce de quatre inclinaisons le long du col."""
    t = min(2.9999, s * 3)
    k = int(t)
    p = [values[max(0, k - 1)], values[k], values[k + 1], values[min(3, k + 2)]]
    f = t - k
    return .5 * (2 * p[1] + (p[2] - p[0]) * f + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * f * f + (3 * p[1] - p[0] - 3 * p[2] + p[3]) * f ** 3)


def mix(a, b, k):
    """Position et rotation interpolees : pieces qui se detachent et tombent."""
    (la, ra, _), (lb, rb, _) = a.decompose(), b.decompose()
    return Matrix.Translation(la.lerp(lb, k)) @ ra.slerp(rb, k).to_matrix().to_4x4()


def place(objects, p, angle):
    root = Matrix.Rotation(angle, 4, "Z")
    s, t, broken = p["squash"], 2 * pi * p["time"], p["broken"]
    body = root @ Matrix.Translation((p["x"], p["y"], LIFT + p["z"])) @ Euler((p["pitch"], p["roll"], 0)).to_matrix().to_4x4()
    groups, hidden = {"body": body}, set()
    groups["bulb"] = body @ Matrix.Diagonal((1 - s * .7, 1 - s * .7, 1 + s, 1))
    core = max(.08, p["core"])
    down = p["collapse"]
    heart = body @ Matrix.Translation((0, 0, -.50 * (1 - min(1, core))))
    groups["core"] = heart
    # Col
    top = Vector((0, 0, (1.24 * (1 + s) if not broken else .62 + .62 * core)))
    collar = body @ Matrix.Translation(top - Vector((0, 0, 1.24)))
    points, forward = [body @ top], []
    step = 2.75 * p["length"] / NECK
    turn = root.to_3x3()
    for j in range(NECK + 1):
        q = j / NECK
        lean, yaw = math.radians(station(p["neck"], q)), -math.radians(p["yaw"]) * min(1.0, q * 2.2)
        wave = .16 * math.sin(t + q * 7) * q if broken else 0
        forward.append((body.to_3x3() @ Vector((math.sin(yaw) * math.sin(lean) + wave, -math.cos(yaw) * math.sin(lean), math.cos(lean)))).normalized())
        points.append(points[-1] + forward[-1] * step)
    points.pop()
    radii = []
    for j in range(NECK + 1):
        q = j / NECK
        wide = (.195 - .05 * q) * (.72 * max(.05, 1 - 1.3 * p["pool"]) if broken else 1)
        radii.append(wide * (1 + 1.05 * p["gulp"] * math.exp(-((q - p["gulp_at"]) / .11) ** 2)))
    verts, _ = tube(points, radii, 14)
    neck = objects["col"]
    neck.data.vertices.foreach_set("co", [c for v in verts for c in v])
    neck.data.polygons.foreach_set("material_index", [2 if broken else int(min(f // 14, NECK - 1) / NECK < p["fill"]) for f in range(len(neck.data.polygons))])
    neck.data.update()
    if down > .55:
        hidden.add("neck")
    groups["neck"] = Matrix()
    stand = lambda point, ahead: Matrix.Translation(point) @ ahead.to_track_quat("Z", "Y").to_matrix().to_4x4()
    ground = lambda x, y, z, rx, ry: root @ Matrix.Translation((x, y, z)) @ Euler((rx, ry, 0)).to_matrix().to_4x4()
    # Repere complet : le bec ne vrille pas quand le col bascule.
    aim = forward[-1]
    across = aim.cross(Vector((0, 0, 1)))
    across = (across if across.length > .05 else turn @ Vector((1, 0, 0))).normalized()
    beak = Matrix.Translation(points[-1]) @ Matrix((across, aim.cross(across), aim)).transposed().to_4x4()
    groups["beak"] = mix(beak, ground(.25, -1.55, .18, pi / 2, .0), down) if down else beak
    groups["collar"] = mix(collar, ground(-.55, -.95, -.9, .25, 0), down) if down else collar
    for k, q in enumerate((.36, .70)):
        j = round(q * NECK)
        grown = radii[j] / (.195 - .05 * q)
        at = stand(points[j], forward[j])
        groups[f"band{k}"] = (mix(at, ground((1.15, -1.3)[k], (-.75, -.35)[k], .10, .1, .1), down) if down else at) @ Matrix.Diagonal((max(.9, grown), max(.9, grown), 1, 1))
    # Pattes : le genou s'ecarte vers le dehors.
    for k, foot in enumerate(p["feet"]):
        sx, sy = math.copysign(1, foot[0]), -1 if k < 2 else 1
        hip = body @ Vector((sx * .56, sy * .46, -.60))
        ankle = root @ Vector((foot[0], foot[1], foot[2] + .14))
        upper, lower = .62, .95
        reach = ankle - hip
        length = min(max(reach.length, .45), (upper + lower) * .995)
        along = reach.normalized()
        out = root.to_3x3() @ Vector((sx * .9, sy * .5, 0)) + Vector((0, 0, .8))
        out = (out - along * out.dot(along)).normalized()
        a = (upper ** 2 - lower ** 2 + length ** 2) / (2 * length)
        knee = hip + along * a + out * math.sqrt(max(0, upper ** 2 - a ** 2))
        groups[f"hip{k}"], groups[f"knee{k}"] = Matrix.Translation(hip), Matrix.Translation(knee)
        groups[f"thigh{k}"], groups[f"shin{k}"] = bone(hip, knee), bone(knee, ankle)
        groups[f"foot{k}"] = Matrix.Translation(ankle - Vector((0, 0, .14)))
    # Noyau : boule de vitriol qui ondule.
    if broken:
        hidden.add("bulb")
        verts = []
        for r in range(21):
            z, w = -math.cos(pi * r / 20), max(.001, math.sin(pi * r / 20))
            for c in range(32):
                b = 2 * pi * c / 32
                v = Vector((w * math.sin(b), -w * math.cos(b), z))
                swell = 1 + .035 * math.sin(3 * b + t) * w + .03 * math.sin(4 * z + t + 1) + .025 * math.sin(2 * b - 5 * z - t)
                verts += (v * swell * .74 * core)[:]
        objects["noyau"].data.vertices.foreach_set("co", verts)
        objects["noyau"].data.update()
        if core < .12:
            hidden.add("core")
    else:
        hidden.add("core")
    for k in range(SHARDS):
        name = f"shard{k}"
        if not broken or p["spread"] > 6:
            hidden.add(name)
            continue
        size = (1.0, .66, .82)[k % 3]
        turned = math.radians(k * 30 + p["spin"])
        rise = (.30, -.35, .72)[k % 3]
        out = Vector((math.sin(turned) * math.cos(rise), -math.cos(turned) * math.cos(rise), math.sin(rise)))
        reach = .30 + (.62 + .06 * math.sin(t + k * 2.1)) * p["spread"]
        # Penches en moulinet autour du noyau, pointes droit devant dans la rafale.
        lean = Vector((math.cos(turned), math.sin(turned), .25)) * .65 * max(0, min(1, 2.2 - p["spread"]))
        spot = stand(body @ (out * reach), (body.to_3x3() @ (out + lean)).normalized())
        if p["fallen"]:
            rest = root @ Matrix.Translation((out.x * (1.05 + .35 * (k % 2)), out.y * (1.05 + .35 * (k % 2)), .06)) @ stand(Vector(), Vector((out.x, out.y, .12 * (k % 3))).normalized())
            late = min(1, max(0, p["fallen"] * 1.7 - .06 * k))
            spot = mix(spot, rest, late)
        groups[name] = spot
    # Jet au bec et goutte qui perle.
    lip = groups["beak"] @ Vector((0, 0, .74))
    groups["jet"] = groups["drop"] = Matrix()
    if p["jet"] > .05:
        size = p["jet"]
        reshape(objects["jet"], [lip + aim * size * .85 * j / 8 - Vector((0, 0, .16 * size * (j / 8) ** 2)) for j in range(9)], [.10 + size * w for w in (0, .02, .05, .03, .06, .08, .05, .0, -.06)])
    else:
        hidden.add("jet")
    if p["drop"] > .15 and not p["jet"]:
        stretch = p["drop"]
        groups["drop"] = Matrix.Translation(lip - Vector((0, 0, .07 + .13 * stretch))) @ Matrix.Diagonal((.75 + .3 * stretch, .75 + .3 * stretch, .8 + .8 * stretch, 1))
    else:
        hidden.add("drop")
    if p["pool"] < .05:
        hidden.add("pool")
    groups["pool"] = root @ Matrix.Diagonal((.3 + 1.15 * p["pool"], .3 + 1.05 * p["pool"], .6, 1))
    for obj, group, local in kit.PARTS:
        obj.hide_render = group in hidden
        obj.matrix_world = groups.get(group, body) @ local
    for name in ("crack", "crack3"):
        for node in kit.GLOBALS.get(name, []):
            node.outputs[0].default_value = p[name]
    level = (root.to_3x3() @ Vector((p["slosh"][0], p["slosh"][1], 1))).normalized()
    return lip, [groups[f"foot{k}"].translation for k in range(4)], groups["bulb"], level


def thresholds(bulb, level, camera, side):
    """Pour chaque point de la panse : hauteur de la paroi avant et de la paroi arriere, de 0 (fond) a 1 (sommet)."""
    shape = np.array(bulb @ Matrix.Diagonal((GIRTH, GIRTH, TALL, 1)))
    m3, centre = shape[:3, :3], shape[:3, 3]
    inverse = np.linalg.inv(m3)
    offsets = (np.arange(side) + .5) / OVER - CELL / 2
    px, py = np.meshgrid(offsets / UNIT, -offsets / UNIT)
    start = np.array(camera.location) + px[..., None] * np.array(RIGHT) + py[..., None] * np.array(UP)
    ray = -np.array(VIEW)
    o, d = (start - centre) @ inverse.T, inverse @ ray
    b, a = o @ d, d @ d
    disc = b * b - a * ((o * o).sum(-1) - 1)
    hit = disc > 0
    root = np.sqrt(np.maximum(disc, 0))
    n = np.array(level)
    reach = np.linalg.norm(m3.T @ n)
    height = lambda k: np.clip((((start + k[..., None] * ray - centre) @ n) / reach + 1) / 2, 0, 1)
    front, back = (-b - root) / a, (-b + root) / a
    outward = (o + front[..., None] * d) @ inverse
    outward /= np.maximum(np.linalg.norm(outward, axis=-1, keepdims=True), 1e-9)
    facing = outward @ np.array(VIEW)
    tone = .30 * np.maximum(outward @ np.array(Vector((-.52, -.48, .74)).normalized()), 0) + .30 * np.maximum(facing, 0) ** 2 + .20 * (outward[..., 2] + 1)
    # shortcut: surface dessinee plus plate que la vraie perspective, pour que la panse paraisse remplie.
    low, high = height(back), height(front)
    middle, half = (low + high) / 2, (high - low) / 2 * FLAT
    pack = lambda v: np.where(hit, np.rint(np.clip(v, 0, 1) * 254 + 1), 0).astype(np.uint8)
    return pack(middle + half), pack(middle - half), pack(facing), pack(tone)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    out = Path(args[0])
    out.mkdir(parents=True, exist_ok=True)
    wanted = args[2].split(",") if len(args) > 2 and args[2] != "all" else DIRECTIONS
    only = [int(v) for v in args[3].split(",")] if len(args) > 3 else None
    scene, camera = kit.setup()
    objects = build()
    exr = out / f"tmp_{args[1].replace(':', '').split(',')[0]}_{wanted[0]}.exr"
    scene.render.filepath = str(exr)
    side = CELL * OVER
    bubbles = random.Random(5)
    bubbles = [(bubbles.uniform(-.5, .5), bubbles.uniform(-.5, .1), bubbles.random()) for _ in range(7)]
    jobs = [f"{action}:{phase}" for _name, action, phase, *_ in variants()] if args[1] == "all" else args[1].split(",")
    for job in jobs:
        action, phase = job.split(":")
        for direction in wanted:
            angle = math.radians(45 * DIRECTIONS.index(direction))
            for i in only or range(ACTIONS[action][0]):
                p = pose(action, i, int(phase))
                lip, feet, bulb, level = place(objects, p, angle)
                bpy.context.view_layer.update()
                bpy.ops.render.render(write_still=True)
                image = bpy.data.images.load(str(exr))
                image.colorspace_settings.name = "Non-Color"
                data = np.empty(side * side * 4, np.float32)
                image.pixels.foreach_get(data)
                bpy.data.images.remove(image)
                data = data.reshape(side, side, 4)[::-1]
                solid = data[..., 3] > .5
                spot = lambda v: [CELL / 2 + (camera.matrix_world.inverted() @ v).x * UNIT, CELL / 2 - (camera.matrix_world.inverted() @ v).y * UNIT]
                front, back, facing, tone = thresholds(bulb, level, camera, side) if not p["broken"] else [np.zeros((1, 1), np.uint8)] * 4
                rising = [spot(bulb @ Vector((x, y, -.6 + 1.1 * ((born + p["time"]) % 1.0)))) for x, y, born in bubbles]
                np.savez_compressed(out / f"{action}_p{phase}_{direction}_{i:02d}.npz", key=np.where(solid, np.rint(data[..., 0]), 0).astype(np.uint16),
                                    tone=np.where(solid, data[..., 1], 0).astype(np.uint8), depth=np.where(solid, data[..., 2], 99).astype(np.float16),
                                    front=front, back=back, facing=facing, wet=tone, bubbles=np.array(rising), lip=np.array(spot(lip)), feet=np.array([spot(v) for v in feet]), height=lip.z)
    exr.unlink(missing_ok=True)


if __name__ == "__main__":
    main()
