"""Render Bramble's animation frames from the 3D models.

blender --background --factory-startup --python tools/bake.py -- bramble.glb art/frames [names]

The standing model faces -Y and stands along Z, its sides being +X and -X.
Frames face left; the app mirrors them for right. "names" limits what is rendered,
such as "walk,fly", or for a few frames only, "settle:10+20"; "mouths" renders nothing
and only updates where the mouth is in each picture.
"""
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Quaternion, Matrix, Vector
from mathutils.bvhtree import BVHTree
from bpy_extras.object_utils import world_to_camera_view

args = sys.argv[sys.argv.index("--") + 1:]
STANDING, OUT = args[:2]
JUST_MOUTHS = args[2:] == ["mouths"]
ONLY = {n: f for n, _, f in (a.partition(":") for a in args[2].split(","))} if len(args) > 2 and not JUST_MOUTHS else None

# The canvas, in model units and in pixels (twice the size shown on screen).
PIXELS = (456, 440)
WIDTH, FLOOR, BELOW = 2.4, -0.70, 0.26  # BELOW: room under the floor line
HEIGHT = WIDTH * PIXELS[1] / PIXELS[0]
INK = (43, 35, 33)  # the drawing's outline colour


def linear(colour):
    return tuple(((c / 255 + 0.055) / 1.055) ** 2.4 for c in colour) + (1.0,)


# ------------------------------------------------------------------ look ----
def noise(height, width, cell, seed):
    """Smooth random field between -1 and 1 with features about "cell" pixels."""
    rng = np.random.default_rng(seed)
    grid = rng.uniform(-1, 1, (height // cell + 2, width // cell + 2))
    y, x = np.arange(height) / cell, np.arange(width) / cell
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = (y - y0)[:, None], (x - x0)[None, :]
    top = grid[y0][:, x0] * (1 - fx) + grid[y0][:, x0 + 1] * fx
    bottom = grid[y0 + 1][:, x0] * (1 - fx) + grid[y0 + 1][:, x0 + 1] * fx
    return top * (1 - fy) + bottom * fy


GRAIN = (0.045 * noise(PIXELS[1], PIXELS[0], 2, 1) + 0.035 * noise(PIXELS[1], PIXELS[0], 9, 2))


def recoloured(source):
    """Nudge the model's texture onto the colours of the 2D drawing."""
    width, height = source.size
    rgba = np.empty(width * height * 4, dtype=np.float32)
    source.pixels.foreach_get(rgba)
    rgba = rgba.reshape(-1, 4)
    r, g, b = rgba[:, 0].copy(), rgba[:, 1].copy(), rgba[:, 2].copy()
    light = 0.3 * r + 0.6 * g + 0.1 * b
    ink = light < 0.13
    belly = light > 0.6
    wing = ~ink & ~belly & (g < r * 1.12)
    body = ~ink & ~belly & ~wing
    for mask, factor in ((body, (0.965, 0.965, 0.89)), (wing, (0.96, 0.955, 0.9)), (belly, (0.99, 0.99, 0.95))):
        rgba[mask, :3] *= factor
    rgba[ink, :3] = np.array(INK) / 255
    image = bpy.data.images.new(source.name + "_2d", width, height, alpha=True)
    image.pixels.foreach_set(rgba.ravel())
    image.update()
    return image


def flat_material(name, colour):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs[0].default_value = linear(colour)
    output = nodes.new("ShaderNodeOutputMaterial")
    material.node_tree.links.new(emit.outputs[0], output.inputs[0])
    return material


def toon_material(texture):
    """Two flat tones of the texture: the lit side and the shaded side."""
    material = bpy.data.materials.new("toon")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    image = nodes.new("ShaderNodeTexImage")
    image.image = texture
    diffuse = nodes.new("ShaderNodeBsdfDiffuse")
    to_rgb = nodes.new("ShaderNodeShaderToRGB")
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].color = (0.62, 0.62, 0.62, 1)
    ramp.color_ramp.elements[1].position = 0.3
    ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    multiply = nodes.new("ShaderNodeVectorMath")
    multiply.operation = "MULTIPLY"
    emit = nodes.new("ShaderNodeEmission")
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(diffuse.outputs[0], to_rgb.inputs[0])
    links.new(to_rgb.outputs[0], ramp.inputs[0])
    links.new(image.outputs[0], multiply.inputs[0])
    links.new(ramp.outputs[0], multiply.inputs[1])
    links.new(multiply.outputs[0], emit.inputs[0])
    links.new(emit.outputs[0], output.inputs[0])
    return material


def load(path):
    """Fresh scene holding the model, thinned, toon shaded and outlined."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=path)
    body = next(o for o in scene.objects if o.type == "MESH")
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    mesh = bmesh.new()
    mesh.from_mesh(body.data)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=0.0005)
    mesh.to_mesh(body.data)
    mesh.free()
    thin = body.modifiers.new("thin", "DECIMATE")
    thin.ratio = min(1.0, 80000 / len(body.data.polygons))
    bpy.ops.object.modifier_apply(modifier=thin.name)

    texture = next(n.image for n in body.data.materials[0].node_tree.nodes
                   if n.type == "TEX_IMAGE" and any(l.to_socket.name == "Base Color" for l in n.outputs[0].links))
    ink = flat_material("ink", INK)
    ink.use_backface_culling = True
    materials = [toon_material(recoloured(texture)), ink]
    body.data.materials.clear()
    for material in materials:
        body.data.materials.append(material)

    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.data.use_shadow = False
    sun.rotation_euler = (math.radians(40), math.radians(40), 0)
    scene.collection.objects.link(sun)

    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = PIXELS
    scene.render.image_settings.color_mode = "RGBA"
    return scene, body


def outline(body, thickness):
    shell = body.modifiers.new("outline", "SOLIDIFY")
    shell.thickness = thickness
    shell.offset = 1.0
    shell.use_flip_normals = True
    shell.material_offset = 1
    shell.use_even_offset = False


def camera(scene, direction):
    data = bpy.data.cameras.new("cam")
    data.type, data.ortho_scale = "ORTHO", WIDTH
    cam = bpy.data.objects.new("cam", data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    d = Vector(direction).normalized()
    cam.location = Vector((0, 0, FLOOR - BELOW + HEIGHT / 2)) + d * 8
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()


# ---------------------------------------------------------------- output ----
hulls, counts = {}, {}


def hull(points):
    points = sorted(set(points))

    def half(sequence):
        chain = []
        for p in sequence:
            while len(chain) > 1 and ((chain[-1][0] - chain[-2][0]) * (p[1] - chain[-2][1])
                                      - (chain[-1][1] - chain[-2][1]) * (p[0] - chain[-2][0])) <= 0:
                chain.pop()
            chain.append(p)
        return chain[:-1]

    return half(points) + half(points[::-1])


def snap(scene, name, index):
    """Render one frame, add paper grain and note where the drawing reaches."""
    if JUST_MOUTHS:
        return
    path = os.path.abspath(f"{OUT}/{name}/{index:03d}.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(path)
    width, height = image.size
    rgba = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(rgba)
    rgba = rgba.reshape(height, width, 4)
    light = rgba[:, :, :3].mean(axis=2)
    paper = (light > 0.2) & (rgba[:, :, 3] > 0)
    rgba[:, :, :3] = np.where(paper[:, :, None], np.clip(rgba[:, :, :3] * (1 + GRAIN[:, :, None]), 0, 1), rgba[:, :, :3])
    image.pixels.foreach_set(rgba.ravel())
    image.save()
    bpy.data.images.remove(image)

    opaque = rgba[::-1, :, 3] > 0.15  # image rows start at the bottom
    rows = np.where(opaque.any(axis=1))[0]
    for y in rows:
        xs = np.where(opaque[y])[0]
        # Widen by a few pixels so that resampling is never cut off.
        for dx, x in ((-4, xs[0]), (5, xs[-1])):
            for dy in (-4, 5):
                hulls.setdefault(name, []).append((int(x + dx), int(y + dy)))
    hulls[name] = hull(hulls[name])
    counts[name] = index + 1


def wanted(name):
    return ONLY is None or name in ONLY


def frames(name, count):
    chosen = ONLY and ONLY[name]
    return [int(i) for i in chosen.split("+")] if chosen else range(count)


# ------------------------------------------------------------- the rig ------
bones = {}  # name: (head, tail, parent, thickness)


def bone(name, head, tail, parent, thickness):
    bones[name] = (Vector(head), Vector(tail), parent, thickness)


# Points were read off orthographic renders of the model.
bone("spine", (0, -0.07, -0.24), (0, -0.44, -0.2), None, 0.17)
# Part way along the back, so that the rear can wiggle while the chest stays still.
bone("hips", (0, -0.27, -0.22), (0, -0.07, -0.24), "spine", 0.15)
bone("neck1", (0, -0.44, -0.2), (0, -0.50, 0.06), "spine", 0.10)
bone("neck2", (0, -0.50, 0.06), (0, -0.57, 0.24), "neck1", 0.09)
bone("head", (0, -0.57, 0.24), (0, -0.86, 0.32), "neck2", 0.15)
bone("tail1", (0, -0.07, -0.25), (0, 0.22, -0.33), "hips", 0.12)
bone("tail2", (0, 0.22, -0.33), (0, 0.52, -0.43), "tail1", 0.07)
bone("tail3", (0, 0.52, -0.43), (0, 0.92, -0.30), "tail2", 0.05)
for side, s in (("L", 1), ("R", -1)):
    bone("arm1." + side, (0.17 * s, -0.46, -0.24), (0.19 * s, -0.41, -0.43), "spine", 0.08)
    bone("arm2." + side, (0.19 * s, -0.41, -0.43), (0.19 * s, -0.47, -0.60), "arm1." + side, 0.06)
    bone("paw." + side, (0.19 * s, -0.47, -0.60), (0.19 * s, -0.57, -0.66), "arm2." + side, 0.06)
    bone("leg1." + side, (0.14 * s, -0.07, -0.27), (0.17 * s, 0.05, -0.44), "hips", 0.10)
    bone("leg2." + side, (0.17 * s, 0.05, -0.44), (0.17 * s, -0.03, -0.59), "leg1." + side, 0.06)
    bone("foot." + side, (0.17 * s, -0.03, -0.59), (0.17 * s, -0.11, -0.66), "leg2." + side, 0.06)
    bone("wing1." + side, (0.09 * s, -0.31, -0.08), (0.15 * s, -0.07, 0.16), "spine", 0.04)
    bone("wing2." + side, (0.15 * s, -0.07, 0.16), (0.22 * s, -0.09, 0.56), "wing1." + side, 0.04)
    bone("wing3." + side, (0.22 * s, -0.09, 0.56), (0.32 * s, 0.46, -0.16), "wing2." + side, 0.04)


def back_line(y):
    """Height of the back; anything above it, away from the middle, is wing."""
    points = [(-0.45, 0.02), (-0.32, -0.09), (0.0, -0.09), (0.15, -0.14), (0.35, -0.25), (1.0, -0.22)]
    if y <= points[0][0]:
        return 9.0
    for (y0, z0), (y1, z1) in zip(points, points[1:]):
        if y <= y1:
            return z0 + (z1 - z0) * (y - y0) / (y1 - y0)
    return 9.0


def is_wing(p):
    # The neck and its fin sit near the middle, ahead of the wing's front bone.
    clear = abs(p.x) > (0.07 if p.y < -0.12 else 0.035)
    ahead = p.y < (-0.29 if p.z > -0.02 else -0.36)
    horn = p.y < -0.23 and p.z > 0.38
    return clear and not ahead and not horn and p.z > back_line(p.y) and p.y < 0.6


def distance(point, head, tail):
    line = tail - head
    t = max(0.0, min(1.0, (point - head).dot(line) / line.length_squared))
    return (point - head - line * t).length


def skin(scene, body):
    data = bpy.data.armatures.new("rig")
    rig = bpy.data.objects.new("rig", data)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent, _) in bones.items():
        edit = data.edit_bones.new(name)
        edit.head, edit.tail = head, tail
        if parent:
            edit.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")

    weights = []
    for vertex in body.data.vertices:
        p = vertex.co
        side = "L" if p.x > 0 else "R"
        if is_wing(p):
            allowed = [f"wing1.{side}", f"wing2.{side}", f"wing3.{side}"]
        else:
            allowed = ["spine", "neck1", "neck2", "head", "tail1", "tail2", "tail3"]
            if p.z < -0.18 and abs(p.x) > 0.05 and p.y < 0.2:
                limb = ("arm1", "arm2", "paw") if p.y < -0.25 else ("leg1", "leg2", "foot")
                allowed += [f"{n}.{side}" for n in limb]
        pull = {}
        for name in allowed:
            head, tail, _, thickness = bones[name]
            pull[name] = (1.0 / max(distance(p, head, tail) - thickness * 0.8, 0.012)) ** 4
        total = sum(pull.values())
        weights.append({n: w / total for n, w in pull.items()})

    neighbours = [[] for _ in weights]
    for edge in body.data.edges:
        a, b = edge.vertices
        neighbours[a].append(b)
        neighbours[b].append(a)
    for _ in range(9):  # smooth, so joints bend instead of creasing
        smoothed = []
        for i, own in enumerate(weights):
            mixed = {n: w * 0.5 for n, w in own.items()}
            for j in neighbours[i]:
                for n, w in weights[j].items():
                    mixed[n] = mixed.get(n, 0.0) + w * 0.5 / len(neighbours[i])
            smoothed.append(mixed)
        weights = smoothed

    # Behind the middle of the back the skin follows the hips; the chest never does.
    for vertex, own in zip(body.data.vertices, weights):
        back = max(0.0, min(1.0, (vertex.co.y + 0.34) / 0.22))
        share = own.get("spine", 0.0) * back * back * (3 - 2 * back)
        if share:
            own["hips"] = own.get("hips", 0.0) + share
            own["spine"] -= share
    groups = {n: body.vertex_groups.new(name=n) for n in bones}
    for i, own in enumerate(weights):
        for n, w in own.items():
            if w > 0.01:
                groups[n].add([i], w, "REPLACE")
    body.modifiers.new("rig", "ARMATURE").object = rig
    body.parent = rig
    return rig


# ------------------------------------------------------------- posing -------
# A pose is (rotation of every bone in world space, height of the body).
def rot(axis, degrees):
    return Matrix.Rotation(math.radians(degrees), 3, axis)


def posed(world, lift=0.0, grow=None):
    """Fill in the bones not listed: they keep the rotation of their parent."""
    total = {}
    for name, (_, _, parent, _) in bones.items():
        total[name] = world.get(name, total.get(parent, Matrix.Identity(3)))
    return total, lift, grow or {}


def blend(a, b, w):
    mixed = {n: a[0][n].to_quaternion().slerp(b[0][n].to_quaternion(), w).to_matrix() for n in bones}
    grow = {}
    for name in {*a[2], *b[2]}:
        (ao, as_), (bo, bs) = a[2].get(name, (Vector(), 1.0)), b[2].get(name, (Vector(), 1.0))
        grow[name] = (ao.lerp(bo, w), as_ + (bs - as_) * w)
    return mixed, a[1] + (b[1] - a[1]) * w, grow


def apply(rig, pose, yaw=0.0):
    total, lift, grow = pose
    for name, (_, _, parent, _) in bones.items():
        rest = rig.data.bones[name].matrix_local.to_3x3()
        inherited = total[parent] if parent else Matrix.Identity(3)
        pb = rig.pose.bones[name]
        offset, size = grow.get(name, (Vector(), 1.0))
        pb.location = rest.inverted() @ inherited.inverted() @ offset
        pb.scale = (size, size, size)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (rest.inverted() @ inherited.inverted() @ total[name] @ rest).to_quaternion()
    rig.location = (0, 0, lift)
    rig.rotation_euler = (0, 0, math.radians(yaw))


def reach(world, kind, side, move):
    """Two-bone IK in the side plane; the paw stays level."""
    upper, lower = f"{kind}1.{side}", f"{kind}2.{side}"
    hip, knee = bones[upper][0], bones[upper][1]
    ankle = bones[lower][1]
    a, b = (knee - hip).yz, (ankle - knee).yz
    line = (ankle + Vector((0, move[0], move[1])) - hip).yz
    la, lb = a.length, b.length
    length = max(abs(la - lb) + 1e-4, min(la + lb - 1e-4, line.length))
    bend = 1 if (ankle - hip).yz.cross(a) > 0 else -1
    opening = math.acos(max(-1, min(1, (la * la + length * length - lb * lb) / (2 * la * length))))
    upper_angle = math.atan2(line.y, line.x) + bend * opening
    new_knee = Vector((math.cos(upper_angle), math.sin(upper_angle))) * la
    new_lower = line.normalized() * length - new_knee
    world[upper] = rot("X", math.degrees(upper_angle - math.atan2(a.y, a.x)))
    world[lower] = rot("X", math.degrees(math.atan2(new_lower.y, new_lower.x) - math.atan2(b.y, b.x)))
    world[("paw." if kind == "arm" else "foot.") + side] = Matrix.Identity(3)


OFFSETS = (("leg", "L", 0.0), ("arm", "L", 0.25), ("leg", "R", 0.5), ("arm", "R", 0.75))
STANCE, HALF_STRIDE, LIFT = 0.65, 0.085, 0.14


def walk(phase):
    world = {}
    bob = 0.038 * (abs(math.sin(phase * math.tau * 2)) - 0.5)
    for kind, side, offset in OFFSETS:
        step = (phase - offset) % 1.0
        swing = 1.0 - STANCE
        if step < swing:
            u = step / swing
            move = (HALF_STRIDE * (1 - 2 * u * u * (3 - 2 * u)), math.sin(u * math.pi) * LIFT - bob)
        else:
            move = (-HALF_STRIDE + 2 * HALF_STRIDE * (step - swing) / STANCE, -bob)
        reach(world, kind, side, move)
    roll = rot("Y", 3.5 * math.sin(phase * math.tau))
    nod = math.sin(phase * math.tau * 2 - 0.9) * 6.0
    world["neck1"], world["neck2"], world["head"] = roll @ rot("X", nod), roll @ rot("X", nod * 1.3), rot("X", nod * 0.2)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", math.sin(phase * math.tau * 2 - i * 0.9) * (3 + i * 3)) @ rot("Z", math.sin(phase * math.tau - i * 0.9) * (9 + i * 8))
    for side, s in (("L", 1), ("R", -1)):
        for i, (lag, reach_) in enumerate(((0.9, 5.5), (1.4, 9), (1.9, 13))):
            beat = math.sin(phase * math.tau * 2 - lag)
            world[f"wing{i + 1}.{side}"] = rot("X", beat * reach_) @ rot("Y", (beat + 1) * reach_ * 0.5 * s)
    return posed(world, bob)


def held_between(t, begin, full, fade, done):
    """0, easing up to 1, held, and easing back."""
    return ease((t - begin) / (full - begin)) * (1 - ease((t - fade) / (done - fade)))


def idle(phase):
    t = phase * math.tau
    world = {}
    breath = math.sin(t * 2)
    bob = 0.022 * breath
    for kind, side, _ in OFFSETS:
        reach(world, kind, side, (0.015 * math.sin(t), -bob))  # weight shifting
    glance = held_between(phase, 0.55, 0.66, 0.84, 0.95)  # round to look at you
    past = 1 + 0.15 * math.sin(math.pi * min(1.0, max(0.0, (phase - 0.62) / 0.12)))  # a little too far
    look = math.sin(t) * 10 * (1 - glance) + 32 * glance * past
    dip = math.sin(t * 2 - 0.9) * 5 + 2 * glance
    cock = 12 * held_between(phase, 0.68, 0.73, 0.82, 0.9)
    world["neck1"] = rot("Z", look * 0.25) @ rot("X", dip * 0.5)
    world["neck2"] = rot("Z", look * 0.6) @ rot("X", dip)
    world["head"] = rot("Z", look) @ rot("Y", cock) @ rot("X", dip * 0.6)
    flick = held_between(phase, 0.18, 0.26, 0.34, 0.48)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", flick * (8 + i * 16)) @ rot("Z", math.sin(t * 2 - i * 0.9) * (8 + i * 11))
    return posed(world, bob)


def fly(phase):
    t = phase * math.tau
    world, grow = {}, {}
    for side, s in (("L", 1), ("R", -1)):
        # Front paws tuck up, back legs trail.
        trail = math.cos(t - 2.6 + (0.5 if side == "R" else 0.0))
        for name, turn, swing in (("arm1", -18, 6), ("arm2", 55, 10), ("paw", 60, 14), ("leg1", 28, 8), ("leg2", 40, 12), ("foot", 55, 16)):
            world[f"{name}.{side}"] = rot("X", turn + swing * trail)
    wave = math.cos(t - 2.0)
    world["neck1"] = rot("X", 17 + wave * 4)
    world["neck2"] = rot("X", 21 + wave * 6)
    world["head"] = rot("X", 4 + wave * 3)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", 6 + math.cos(t - 1.2 - i * 0.8) * (7 + i * 8))
    return posed(world, -0.095 * math.cos(t) + 0.095, grow)


def lying(rest=0.0):
    """Down on the floor, paws forward. "rest" lays the head on the paws."""
    world = {}
    for kind, side, _ in OFFSETS:
        reach(world, kind, side, (-0.15 + 0.1 * rest if kind == "arm" else -0.09, 0.17))
    world["neck1"] = rot("X", 28 + 30 * rest)
    world["neck2"] = rot("X", 36 + 26 * rest)
    world["head"] = rot("X", 6 - 8 * rest)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (-6, -2, -22)[i])
    return posed(world, -0.17)


# --------------------------------------------------------------- eyelids ----
def eyelids(scene, body, rig):
    """Returns a function that opens or closes the eyes."""
    lid = flat_material("lid", (109, 136, 93))
    body.data.materials.append(lid)
    body.data.materials.append(body.data.materials[1])  # the outline of the lid
    # Iron out the sculpted eye and paint it over; the eye is drawn on afterwards.
    def near(co, ry, rz):
        return abs(co.x) > 0.06 and ((co.y + 0.70) / ry) ** 2 + ((co.z - 0.385) / rz) ** 2 < 1

    mesh = bmesh.new()
    mesh.from_mesh(body.data)
    sculpted = [v for v in mesh.verts if near(v.co, 0.095, 0.07)]
    for _ in range(60):
        bmesh.ops.smooth_vert(mesh, verts=sculpted, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    mesh.to_mesh(body.data)
    mesh.free()
    body.data.update()
    for face in body.data.polygons:
        if near(face.center, 0.085, 0.06):
            face.material_index = 2
    dark = flat_material("lash", INK)
    white = flat_material("eyewhite", (226, 224, 192))
    head = rig.data.bones["head"]
    follow = (head.matrix_local @ Matrix.Translation((0, head.length, 0))).inverted()

    def on_head(s, dy, dz, out):
        """The point of the head's side at an offset from the eye, lifted off it a little."""
        hit, place, _, _ = body.ray_cast((s, -0.70 + dy, 0.385 + dz), (-s, 0, 0))
        return place + Vector((s * out, 0, 0)) if hit else Vector((s * 0.15, -0.70 + dy, 0.385 + dz))

    def attach(obj):
        scene.collection.objects.link(obj)
        obj.parent, obj.parent_type, obj.parent_bone = rig, "BONE", "head"
        obj.matrix_parent_inverse = follow
        return obj

    def stroke(points, thickness):
        curve = bpy.data.curves.new("line", "CURVE")
        curve.dimensions, curve.bevel_depth, curve.use_fill_caps = "3D", thickness, True
        spline = curve.splines.new("POLY")
        spline.points.add(len(points) - 1)
        for point, place in zip(spline.points, points):
            point.co = (*place, 1)
        curve.materials.append(dark)
        return attach(bpy.data.objects.new("line", curve))

    def finer(line):
        """Extra points along an outline, so that it hugs the curve of the head."""
        return [(a[0] + (b[0] - a[0]) * k / 4, a[1] + (b[1] - a[1]) * k / 4)
                for a, b in zip(line, line[1:]) for k in range(4)] + [line[-1]]

    def patch(s, top, bottom, material, out):
        """A filled shape between two outlines, laid over the head."""
        verts, faces, rows = [], [], 9
        top, bottom = finer(top), finer(bottom)
        for (dy, high), (_, low) in zip(top, bottom):
            verts += [on_head(s, dy, low + (high - low) * r / (rows - 1), out) for r in range(rows)]
        for i in range(len(top) - 1):
            for r in range(rows - 1):
                a = i * rows + r
                faces.append((a, a + rows, a + rows + 1, a + 1))
        data = bpy.data.meshes.new("patch")
        data.from_pydata(verts, [], faces)
        data.materials.append(material)
        return attach(bpy.data.objects.new("patch", data))

    # The narrow, sly eye of the drawing; -Y is the front of the face.
    top = [(-0.066, -0.006), (-0.045, 0.004), (-0.02, 0.012), (0.01, 0.020), (0.04, 0.028), (0.064, 0.030)]
    bottom = [(-0.066, -0.010), (-0.045, -0.022), (-0.02, -0.028), (0.01, -0.028), (0.04, -0.016), (0.064, 0.026)]
    pupil_top = [(-0.040, 0.004), (-0.027, 0.010), (-0.012, 0.013)]
    pupil_bottom = [(-0.040, -0.016), (-0.027, -0.025), (-0.012, -0.022)]
    open_parts, shut_parts = [], []
    for s in (1, -1):
        open_parts += [patch(s, top, bottom, white, 0.010), patch(s, pupil_top, pupil_bottom, dark, 0.018),
                       stroke([on_head(s, y, z + 0.002, 0.016) for y, z in finer(top)], 0.0085),
                       stroke([on_head(s, y, z, 0.014) for y, z in finer(bottom)], 0.0045)]
        shut_parts.append(stroke([on_head(s, y, z, 0.012) for y, z in
                                  finer([(-0.062, 0.0), (-0.025, -0.018), (0.015, -0.016), (0.062, 0.014)])], 0.008))
        stroke([on_head(s, y, z, 0.014) for y, z in finer([(-0.072, 0.020), (-0.02, 0.038), (0.035, 0.058), (0.078, 0.062)])], 0.009)

    def close(shut):
        for part in open_parts:
            part.hide_render = shut
        for part in shut_parts:
            part.hide_render = not shut

    close(False)
    return close


# --------------------------------------------------------------- render -----
scene, body = load(STANDING)
camera(scene, (1, 0, 0.14))
rig = skin(scene, body)
close_eyes = eyelids(scene, body, rig)
outline(body, 0.017)


FLY_YAW = 30.0  # turned a little towards the viewer


# ---- Wings for flight: cut off as separate pieces, so they swing without crumpling.
def cut(name, keep_wing, side=0):
    """A copy of the body holding only its wing on one side, or everything but the wings."""
    piece = body.copy()
    piece.data = body.data.copy()
    piece.name = name
    scene.collection.objects.link(piece)
    mesh = bmesh.new()
    mesh.from_mesh(piece.data)
    doomed = []
    for face in mesh.faces:
        # The wing takes whole faces; the body gives up any face touching the wing.
        if keep_wing:
            # Cut a little above the back, so that no skin travels with the wing.
            drop = face.calc_center_median().x * side < 0 or not all(
                is_wing(v.co) and (v.co.y > 0.35 or v.co.z > back_line(v.co.y) + 0.045) for v in face.verts)
        else:
            drop = any(is_wing(v.co) for v in face.verts)
        if drop:
            doomed.append(face)
    bmesh.ops.delete(mesh, geom=doomed, context="FACES")
    # Trim the spikes left along the cut, then even out the edge.
    for _ in range(4):
        spikes = [f for f in mesh.faces if sum(e.is_boundary for e in f.edges) >= 2]
        bmesh.ops.delete(mesh, geom=spikes, context="FACES")
    rim = {v for e in mesh.edges if e.is_boundary for v in e.verts}
    for _ in range(25):
        moved = {}
        for vert in rim:
            along = [e.other_vert(vert) for e in vert.link_edges if e.is_boundary]
            if len(along) == 2:
                moved[vert] = vert.co * 0.5 + (along[0].co + along[1].co) * 0.25
        for vert, place in moved.items():
            vert.co = place
    if not keep_wing:  # iron out the stumps where the wings grew
        stumps = [v for v in mesh.verts if 0.03 < abs(v.co.x) and -0.45 < v.co.y < 0.35
                  and v.co.z > back_line(v.co.y) - 0.035]
        for _ in range(30):
            bmesh.ops.smooth_vert(mesh, verts=stumps, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    # Throw away loose scraps: keep only the largest connected piece.
    seen, islands = set(), []
    for start in mesh.verts:
        if start in seen:
            continue
        island, queue = [], [start]
        seen.add(start)
        while queue:
            vert = queue.pop()
            island.append(vert)
            for edge in vert.link_edges:
                other = edge.other_vert(vert)
                if other not in seen:
                    seen.add(other)
                    queue.append(other)
        islands.append(island)
    largest = max(islands, key=len)
    bmesh.ops.delete(mesh, geom=[v for i in islands if i is not largest for v in i], context="VERTS")
    if not keep_wing:  # close the holes where the wings were
        filled = bmesh.ops.holes_fill(mesh, edges=[e for e in mesh.edges if e.is_boundary], sides=0)
        for face in filled["faces"]:
            face.material_index = 2
        # Press any spikes left by the cut down to the line of the back.
        crest = [v for v in mesh.verts if -0.31 < v.co.y < 0.35
                 and -0.05 < v.co.z - back_line(v.co.y) < 0.11]
        for _ in range(4):
            for vert in crest:
                spare = 0.04 * max(0.0, min(1.0, (-0.28 - vert.co.y) / 0.06))  # the neck fin starts here
                vert.co.z = min(vert.co.z, back_line(vert.co.y) + spare)
            for _ in range(8):
                bmesh.ops.smooth_vert(mesh, verts=crest, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    mesh.to_mesh(piece.data)
    mesh.free()
    piece.hide_render = True
    return piece


def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


# The model's own wings are cut off and replaced by one drawn wing, used by every
# animation: a wrist, an upper arm and three fingers. It can stand, beat or fold.
def build_wing(wrist, tips, bows, solid):
    """Meshes for a wing laid out flat; "solid" places flat points in space."""
    def along(i, t):
        return wrist * (1 - t) ** 2 + bows[i] * 2 * t * (1 - t) + tips[i] * t ** 2

    def made(name, vertices, faces, materials):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(vertices, [], faces)
        for material in materials:
            mesh.materials.append(material)
        return mesh

    def tube(points, radii, materials, sides=8):
        vertices, faces = [], []
        for i, (centre, radius) in enumerate(zip(points, radii)):
            ahead = points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]
            one = ahead.orthogonal().normalized() if i == 0 else (one - ahead * one.dot(ahead) / ahead.length_squared).normalized()
            two = ahead.cross(one).normalized()
            vertices += [centre + (one * math.cos(k * math.tau / sides) + two * math.sin(k * math.tau / sides)) * radius
                         for k in range(sides)]
        for i in range(len(points) - 1):
            for k in range(sides):
                a, b = i * sides + k, i * sides + (k + 1) % sides
                faces.append((a, b, b + sides, a + sides))
        faces.append(tuple(range(sides - 1, -1, -1)))
        faces.append(tuple(range((len(points) - 1) * sides, len(points) * sides)))
        return made("rib", vertices, faces, materials)

    pieces = []
    long, wide = 28, 10
    for panel in range(3):
        lift = -0.004 * panel
        grid = []
        for j in range(wide + 1):
            across = j / wide
            reach = 1 - 0.17 * math.sin(math.pi * across)  # the scalloped edge
            grid += [solid(along(panel, i / long * reach).lerp(along(panel + 1, i / long * reach), across), lift)
                     for i in range(long + 1)]
        faces = [(j * (long + 1) + i, j * (long + 1) + i + 1, (j + 1) * (long + 1) + i + 1, (j + 1) * (long + 1) + i)
                 for j in range(wide) for i in range(long)]
        pieces.append((made("membrane", grid, faces, [MEMBRANE[panel % 2]]), False))
        edge = [grid[j * (long + 1) + long] for j in range(wide + 1)]
        pieces.append((tube(edge, [0.011] * len(edge), [INK_FLAT]), False))
    for i, thick in enumerate((0.03, 0.022, 0.02, 0.042)):
        line = [solid(along(i, n / long), 0.008) for n in range(long + 1)]
        radii = [thick * (1 - 0.86 * (n / long) ** 1.5) if i < 3 else thick * (1 + 0.3 * n / long) for n in range(long + 1)]
        if i == 3:  # round off the shoulder end
            radii = [r * math.sqrt(max(0.03, 1 - max(0.0, (n / long - 0.84) / 0.16) ** 2)) for n, r in enumerate(radii)]
        pieces.append((tube(line, radii, [RIB, RIB_INK]), True))
    # A rounded knuckle where the fingers meet.
    knuckle = [solid(along(0, 0.0) + Vector((d, 0.0)), 0.008) for d in (-0.036, -0.026, 0.0, 0.026, 0.036)]
    pieces.append((tube(knuckle, [0.008, 0.028, 0.038, 0.028, 0.008], [RIB, RIB_INK]), True))
    return pieces


def shoulder(side):
    return Vector((0.09 * side, -0.31, -0.135))


def folding_wing(side, amount, under=None, back=0.0, lift_by=0.0):
    """Side view of the wing, from standing (0) to folded on the back (1).
    "under" is the body it comes to rest on."""
    drop = lift_by - 0.055

    def point(y, z):
        return Vector((y, z))

    spread = {"wrist": point(-0.129, 0.693 + drop), "arm": point(-0.34, -0.02 + drop),
              "tips": [point(0.49, -0.2 + drop), point(0.2, -0.1 + drop), point(-0.05, -0.05 + drop)],
              "bows": [point(0.53, 0.43 + drop), point(0.2, 0.34 + drop), point(-0.04, 0.33 + drop)]}
    folded = {"wrist": point(-0.2, back + 0.13), "arm": point(-0.33, back - 0.03),
              "tips": [point(0.4, back - 0.05), point(0.28, back - 0.11), point(0.08, back - 0.11)],
              "bows": [point(0.16, back + 0.17), point(0.08, back + 0.06), point(-0.08, back + 0.04)]}
    wrist = spread["wrist"].lerp(folded["wrist"], amount)

    def swung(a, b):
        """Turns a point about the wrist, rather than sliding it straight across."""
        u, v = a - spread["wrist"], b - folded["wrist"]
        turn = (math.atan2(v.y, v.x) - math.atan2(u.y, u.x) + math.pi) % math.tau - math.pi
        angle = math.atan2(u.y, u.x) + turn * amount
        length = u.length + (v.length - u.length) * amount
        return wrist + length * Vector((math.cos(angle), math.sin(angle)))

    tips = [swung(a, b) for a, b in zip(spread["tips"], folded["tips"])]
    bows = [swung(a, b) for a, b in zip(spread["bows"], folded["bows"])]
    tips.append(swung(spread["arm"], folded["arm"]))
    bows.append(swung(point(-0.06, 0.2 + drop), point(-0.21, back + 0.04)))

    def skin(x, y):
        hits = [under.ray_cast(Vector((x * side, y + d, 3.0)), Vector((0, 0, -1)))[0] for d in (-0.035, 0.0, 0.035)]
        # A smooth curve down the side carries the wing where the body falls away.
        side_curve = back - 0.2 + 0.2 * math.sqrt(max(0.0, 1 - (x / 0.24) ** 2))
        heights = [max(hit.z, side_curve) if hit else side_curve for hit in hits]
        return sum(heights) / len(heights)

    def solid(flat, lift):
        # Standing wings splay out and back, so that they show from the front as well.
        open_x = 0.1 + 0.16 * max(0.0, flat.y - drop + 0.08) / 0.77 + 0.46 * max(0.0, flat.x + 0.31) / 0.8
        if under is None:
            return Vector(((open_x + lift) * side, flat.x, flat.y))
        # Folded, the further down from the spine, the further out to the side.
        shut_x = min(0.21, max(0.03, 0.03 + (back + 0.12 - flat.y) * 0.85))
        resting = max(flat.y, skin(shut_x, flat.x) + 0.03 + max(0.0, flat.y - back) * 0.8)
        resting = min(resting, skin(shut_x, flat.x) + 0.03 + max(0.0, flat.y - back) * 0.8)
        x = open_x + (shut_x - open_x) * amount + lift
        return Vector((x * side, flat.x, flat.y + (resting - flat.y) * amount + lift * 0.7))

    return build_wing(wrist, tips, bows, solid)


DOWNSTROKE = 0.4  # share of each wingbeat spent on the way down
TOP, BOTTOM = 62, -44  # how high and low the wings swing, in degrees


def stroke(phase):
    """Height of the wing in degrees, and how far it is folded for the way up."""
    t = phase % 1.0
    if t < DOWNSTROKE:
        return TOP + (BOTTOM - TOP) * ease(t / DOWNSTROKE), 0.0
    rising = (t - DOWNSTROKE) / (1 - DOWNSTROKE)
    return BOTTOM + (TOP - BOTTOM) * ease(rising), math.sin(rising * math.pi)


def flight_wing(side, phase, reach=1.0, flare=0.0):
    """The wing opened out to the side, part way through a beat."""
    def point(chord, span):
        return Vector((chord, span))

    wrist = point(-0.08, 0.4)
    tips = [point(0.1, 0.98), point(0.44, 0.74), point(0.5, 0.42), point(0.02, 0.0)]
    bows = [point(-0.16, 0.82), point(0.14, 0.62), point(0.24, 0.36), point(-0.1, 0.18)]
    fold = stroke(phase)[1]

    def solid(flat, lift):
        chord, span = flat.x, flat.y * reach
        # The tip lags behind, so the wing flexes and is never edge-on all at once.
        degrees = stroke(phase - 0.11 * min(1.0, span))[0]
        height = math.radians(degrees)
        outer = min(1.0, span / 0.4)
        chord += 0.24 * fold * span
        span *= 1 - 0.3 * fold * outer
        # Leading edge up at the top of the beat, and down for the power stroke.
        # "flare" raises it further, showing the membrane to the front in a turn.
        level = -16 + 34 * (degrees - BOTTOM) / (TOP - BOTTOM)
        # On the way up the membrane hangs from the arm, so that it is never edge-on.
        hung = min(1.0, 1.6 * fold) if side < 0 else min(1.0, 3 * fold) * min(1.0, max(0.0, (stroke(phase)[0] + 24) / 2))
        pitch = math.radians(level + ((82 if side > 0 else 10) + (45 - (82 if side > 0 else 10)) * min(1.0, flare / 24) - level) * hung + flare)
        return shoulder(side) + Vector((side * (0.02 + span * math.cos(height)), chord * math.cos(pitch) + 0.6 * fold * span,
                                        span * math.sin(height) - chord * math.sin(pitch) + lift))

    return build_wing(wrist, tips, bows, solid)


MEMBRANE = [flat_material("membrane", (164, 104, 62)), flat_material("membrane shade", (140, 86, 52))]
RIB = flat_material("rib", (95, 127, 78))
INK_FLAT = flat_material("wing ink", INK)
INK_FLAT.use_backface_culling = False
RIB_INK = flat_material("rib ink", INK)
RIB_INK.use_backface_culling = True

shown_wings = []


def clear_wings():
    while shown_wings:
        obj = shown_wings.pop()
        mesh = obj.data
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(mesh)


def show_wings(make):
    """Puts a pair of wings on the dragon; "make" builds one from its side (1 or -1)."""
    clear_wings()
    for side in (1, -1):
        for mesh, outlined in make(side):
            obj = bpy.data.objects.new("wing", mesh)
            scene.collection.objects.link(obj)
            obj.parent = rig
            if outlined:
                outline(obj, 0.016)
            shown_wings.append(obj)


def standing(rock=0.0):
    """Wings held up on the back, rocked by a few degrees."""
    def make(side):
        pieces = folding_wing(side, 0.0)
        pivot, turn = shoulder(side), rot("X", rock)
        for mesh, _ in pieces:
            for vertex in mesh.vertices:
                vertex.co = pivot + turn @ (vertex.co - pivot)
        return pieces
    return make


def beating(phase, reach=1.0, flare=0.0):
    return lambda side: flight_wing(side, phase, reach, flare)


def opening(amount):
    """Between standing wings and the top of a wingbeat, for take-off."""
    def make(side):
        pieces = folding_wing(side, 0.0)
        for (mesh, _), (open_mesh, _) in zip(pieces, flight_wing(side, 0.0)):
            for vertex, other in zip(mesh.vertices, open_mesh.vertices):
                pivot, w = shoulder(side), ease(amount)
                a, b = vertex.co - pivot, other.co - pivot
                if a.length > 1e-4 and b.length > 1e-4:
                    turn = Quaternion().slerp(a.rotation_difference(b), w)
                    vertex.co = pivot + (turn @ a).normalized() * (a.length + (b.length - a.length) * w)
                else:
                    vertex.co = vertex.co.lerp(other.co, w)
            bpy.data.meshes.remove(open_mesh)
        return pieces
    return make


trunk = cut("trunk", keep_wing=False)


# The model's mouth is only drawn on. To open it, the skin under that line turns
# about the corner of the mouth, and the faces stretched between become the inside.
LIPS = [(-1.0, 0.195), (-0.869, 0.195), (-0.835, 0.235), (-0.80, 0.2515), (-0.74, 0.244), (-0.694, 0.255),
        (-0.682, 0.235), (-0.668, 0.228), (-0.657, 0.24), (-0.656, 0.276), (-0.633, 0.302)]  # dips round the fang
HINGE = Vector((0, -0.635, 0.29))
MOUTH, AHEAD = Vector((0, -0.85, 0.20)), Vector((0, -1.1, 0.13))
CROWN = Vector((0, -0.62, 0.56))  # just above the head
mouths = {}


def jaw_weight(p):
    if not -1.0 < p.y < -0.56 or p.z < 0.1:
        return 0.0
    line = next((z0 + (z1 - z0) * (p.y - y0) / (y1 - y0) for (y0, z0), (y1, z1) in zip(LIPS, LIPS[1:])
                 if y0 <= p.y <= y1), 0.302)
    return ease((-0.57 - p.y) / 0.09) if p.z < line else 0.0


jaw = {v.index: (v.co.copy(), w) for v in trunk.data.vertices if (w := jaw_weight(v.co)) > 0}
inside = [f.index for f in trunk.data.polygons
          if any(i in jaw for i in f.vertices) and any(i not in jaw for i in f.vertices)
          and f.center.y < -0.645 and f.center.z > 0.17]
skin_of = {i: trunk.data.polygons[i].material_index for i in inside}
ink = trunk.data.materials[1]
for extra in (ink, flat_material("mouth", (92, 30, 30)), ink):  # the outline uses the slot after
    trunk.data.materials.append(extra)
MOUTH_SLOT = len(trunk.data.materials) - 2


def open_mouth(degrees):
    for i, (co, weight) in jaw.items():
        trunk.data.vertices[i].co = HINGE + rot("X", degrees * weight) @ (co - HINGE)
    for i in inside:
        trunk.data.polygons[i].material_index = MOUTH_SLOT if degrees > 3 else skin_of[i]
    trunk.data.update()


def note_mouth(name):
    """Where the mouth is on the picture, a point ahead of it for the direction, and the
    top of the head."""
    bpy.context.view_layer.update()
    turned = rig.matrix_world @ rig.pose.bones["head"].matrix @ rig.data.bones["head"].matrix_local.inverted()
    spots = [world_to_camera_view(scene, scene.camera, turned @ p) for p in (MOUTH, AHEAD, CROWN)]
    if name == "toast":  # and the paw that holds the stick
        paw = (rig.matrix_world @ rig.pose.bones["paw.L"].matrix).translation
        spots.append(world_to_camera_view(scene, scene.camera, paw))
    mouths.setdefault(name, []).append([round(c, 1) for q in spots for c in (q.x * PIXELS[0], (1 - q.y) * PIXELS[1])])


# The bump on a bumped head: a lump that grows out of the crown.
bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0)
bump = bpy.context.object
bpy.ops.object.shade_smooth()
bump.data.materials.append(flat_material("bump", (214, 122, 104)))
bump.data.materials.append(ink)
bump.parent, bump.parent_type, bump.parent_bone = rig, "BONE", "head"
bump.matrix_parent_inverse = (rig.data.bones["head"].matrix_local
                              @ Matrix.Translation((0, rig.data.bones["head"].length, 0))).inverted()
outline(bump, 0.26)  # in the sphere's own units
bump.hide_render = True


def show_bump(size):
    bump.hide_render = size < 0.02
    bump.location = Vector((0.04, -0.63, 0.46 + 0.05 * size))
    bump.scale = Vector((0.075, 0.075, 0.125)) * max(size, 0.02)


# On top of a window the legs hang below the floor line, so these are drawn higher up and
# further right. The app moves them back: PERCH_SHIFT in src/main.gd is this in pixels.
PERCHED, PERCH_SHIFT = ("settledown", "dangle", "slip"), (0, 0.12, 0.34)


def animation(name, count, pose_at, wing_at, yaw_at=lambda i: 0.0, shut=lambda i: False, tilt_at=None, jaw_at=None, hold_at=None, bump_at=None):
    if not wanted(name):
        return
    body.hide_render = True
    trunk.hide_render = False
    for i in frames(name, count):
        apply(rig, pose_at(i), yaw_at(i))
        if tilt_at:
            roll, rise = tilt_at(i)
            rig.rotation_euler.y = math.radians(roll)
            rig.location.z += rise
        if hold_at:  # tip the whole dragon, nose up, about one point and put that point somewhere
            pitch, point, place = hold_at(i)
            rig.rotation_euler.x = math.radians(-pitch)
            rig.location = Vector(place) - rig.rotation_euler.to_matrix() @ Vector(point)
        if name in PERCHED:
            rig.location += Vector(PERCH_SHIFT)
        show_wings(wing_at(i))
        close_eyes(shut(i))
        show_bump(bump_at(i) if bump_at else 0.0)
        if jaw_at:
            open_mouth(jaw_at(i))
        note_mouth(name)
        snap(scene, name, i)
    clear_wings()
    show_bump(0.0)
    if jaw_at:
        open_mouth(0)
    body.hide_render = False
    trunk.hide_render = True


stand = idle(0.0)


def rocking(phase, amount=1.0):
    return standing(8 * amount * math.sin(phase * math.tau * 2 - 1.4))


animation("walk", 24, lambda i: walk(i / 24), lambda i: rocking(i / 24))
animation("idle", 48, lambda i: idle(i / 48), lambda i: standing(5 * math.sin(i / 48 * math.tau * 2) + 5 * held_between(i / 48, 0.36, 0.41, 0.43, 0.5) * math.sin(i * 2.1)),
          shut=lambda i: i in (11, 12, 27, 28, 45))
# Talking: the same as standing, with the mouth part open and wide open.
for level, degrees in ((1, 10), (2, 22)):
    animation(f"talk{level}", 48, lambda i: idle(i / 48), lambda i: standing(5 * math.sin(i / 48 * math.tau * 2) + 5 * held_between(i / 48, 0.36, 0.41, 0.43, 0.5) * math.sin(i * 2.1)),
              shut=lambda i: i in (11, 12, 27, 28, 45), jaw_at=lambda i, degrees=degrees: degrees)
def thrust(phase):
    """In flight with the neck stretched out and the head down behind the flames."""
    pose = fly(phase)
    world = dict(pose[0])
    shake = math.sin(phase * math.tau * 4) * 2
    world["neck1"], world["neck2"], world["head"] = rot("X", 24 + shake), rot("X", 30 + shake), rot("X", 6)
    return world, pose[1], pose[2]


# Flying with the mouth wide open, to breathe fire from the air.
animation("flyfire", 24, lambda i: thrust(i / 24), lambda i: beating(i / 24), yaw_at=lambda i: FLY_YAW, jaw_at=lambda i: 22)
def legs(move, body_up, neck):
    """Standing with the body lower or higher over planted feet."""
    world = dict(stand[0])
    for kind, side, _ in OFFSETS:
        reach(world, kind, side, (move, -body_up))
    for name, share in (("neck1", 0.5), ("neck2", 0.7), ("head", -0.6)):
        world[name] = rot("X", neck * share)
    return posed(world, body_up)


def swung(pose, head, tail):
    """A pose with the neck and head turned one way and the tail the other."""
    total = dict(pose[0])
    for name, share in (("neck1", 0.35), ("neck2", 0.7), ("head", 1.0)):
        total[name] = rot("Z", head * share) @ total[name]
    for name, share in (("tail1", 0.3), ("tail2", 0.7), ("tail3", 1.0)):
        total[name] = rot("Z", -tail * share) @ total[name]
    return total, pose[1], pose[2]


animation("circle", 36, lambda i: swung(walk((i % 18) / 18), 40 * math.sin(math.pi * i / 36), 30 * math.sin(math.pi * i / 36)),
          lambda i: rocking((i % 18) / 18), yaw_at=lambda i: i * 10 - 18 * math.sin(i / 36 * math.tau), shut=lambda i: 15 <= i <= 21, jaw_at=lambda i: 10 * held_between(i / 36, 0.35, 0.45, 0.55, 0.65))
animation("fly", 24, lambda i: fly(i / 24), lambda i: beating(i / 24), yaw_at=lambda i: FLY_YAW)


# ---- Joins. Each starts and ends on a pose that another animation has: standing,
# ---- the walk at phase 0 or 0.5, or the wingbeat at its top (0) or bottom (0.4).
def joining(name, count, start, gain):
    """Half a walk cycle that grows out of standing still, or dies down to it."""
    def amount(i):
        t = (i + 1) / (count + 1) if gain else i / count
        return start + 0.5 * t, ease(t if gain else 1 - t)

    def pose(i):
        t = i / (count - 1)
        mixed = blend(stand, walk(amount(i)[0] % 1.0), amount(i)[1])
        def leaning_at(u):
            if gain:  # rocks back, then leads with the head
                return -22 * math.sin(min(1.0, u / 0.45) * math.pi) + 14 * math.sin(max(0.0, u - 0.45) / 0.55 * math.pi)
            return 28 * math.sin(u * math.pi * 2) * (1 - u)  # the head carries on, comes back past, and settles
        lean, after = leaning_at(t), leaning_at(max(0.0, t - 0.12) if t < 1 else 1.0)
        mixed = blend(mixed, legs(0.0, -0.06, 0), 0.45 * held_between(t, 0.0, 0.25, 0.3, 0.7))
        world = dict(mixed[0])
        for bone_name, share in (("neck1", 0.4), ("neck2", 0.8), ("head", 0.5)):
            world[bone_name] = rot("X", lean * share) @ world[bone_name]
        for j, bone_name in enumerate(("tail1", "tail2", "tail3")):
            world[bone_name] = rot("X", -after * (0.4 + 0.4 * j)) @ world[bone_name]
        return world, mixed[1], mixed[2]

    animation(name, count, pose, lambda i: rocking(*amount(i)), shut=lambda i: not gain and 2 <= i <= 5)


joining("setoff", 12, 0.5, True)
joining("halt", 12, 0.0, False)
joining("halthalf", 12, 0.5, False)


CROUCH, STRETCH = legs(-0.02, -0.12, 24), legs(0.03, 0.035, -6)


def through(keys, t):
    """Eases from pose to pose; "keys" is a list of (time, pose)."""
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            return blend(a, b, ease((t - t0) / (t1 - t0)))
    return keys[-1][1]


def leap(i, count=18):
    return (i + 1) / (count + 1)


# Crouch with the wings going up, then spring off the ground on the downstroke.
animation("takeoff", 18,
          lambda i: through([(0, stand), (0.06, stand), (0.3, CROUCH), (0.46, CROUCH), (0.64, STRETCH), (1, fly(0.4))], leap(i)),
          lambda i: opening(leap(i) / 0.45) if leap(i) < 0.45 else beating(0.4 * (leap(i) - 0.45) / 0.55),
          yaw_at=lambda i: FLY_YAW * ease((leap(i) - 0.3) / 0.7))
# Reach for the ground, sink into the landing and stand up as the wings fold.
animation("land", 18,
          lambda i: through([(0, fly(0.0)), (0.36, STRETCH), (0.54, CROUCH), (0.66, CROUCH), (0.86, legs(0.01, 0.02, -8)), (0.94, stand), (1, stand)], leap(i)),
          lambda i: opening(1 - (leap(i) - 0.25) / 0.7),
          yaw_at=lambda i: FLY_YAW * (1 - ease(leap(i) / 0.85)), shut=lambda i: 0.5 < leap(i) < 0.7)


def braced(move, body_up, neck1, neck2, head):
    """Feet planted, with the neck posed separately; positive angles reach forward and down."""
    world = dict(legs(move, body_up, 0)[0])
    world["neck1"], world["neck2"], world["head"] = rot("X", neck1), rot("X", neck2), rot("X", head)
    return posed(world, body_up)


# ---- Breathing fire: rear back for a big breath, then lunge and blast. ----------
REARED, BLAST = braced(0.05, 0.03, -24, -36, -14), braced(-0.05, -0.07, 24, 26, 2)
FIRE = 48


def along(keys, t):
    """Eases between numbers in the same way as "through" does for poses."""
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            return a + (b - a) * ease((t - t0) / (t1 - t0))
    return keys[-1][1]


def blasting(i):
    t = leap(i, FIRE)
    total, lift, grow = through([(0, stand), (0.24, REARED), (0.31, REARED), (0.40, BLAST), (0.74, BLAST), (1, stand)], t)
    shake = math.sin(i * 2.4) * along([(0.36, 0), (0.42, 1), (0.70, 1), (0.76, 0)], t)
    total = dict(total)
    total["neck2"] = rot("X", 1.2 * shake) @ total["neck2"]
    total["head"] = rot("X", 2.0 * shake) @ total["head"]
    return total, lift, grow


animation("fire", FIRE, blasting,
          lambda i: opening(along([(0, 0), (0.28, 0.75), (0.36, 0.75), (0.44, 0.45), (0.72, 0.45), (0.95, 0)], leap(i, FIRE))),
          yaw_at=lambda i: along([(0.05, 0), (0.38, 24), (0.74, 24), (0.98, 0)], leap(i, FIRE)),
          jaw_at=lambda i: along([(0.05, 0), (0.24, 7), (0.32, 7), (0.39, 27), (0.72, 27), (0.82, 0)], leap(i, FIRE)))


# Turning is a real movement: the head leads, the tail follows, the feet step
# (or the wings beat) and the body banks into the curve.
def turning(name, count, sense, airborne):
    """Frames from facing left to facing right. "sense" is -1 for frames played in
    reverse, which have their steps and wingbeats reversed to come out forwards."""
    def step(i):
        t = (i + 1) / (count + 1)
        return t, math.sin(math.pi * t) * sense

    def pose_at(i):
        t, bend = step(i)
        pose = fly((2 * t * sense) % 1.0) if airborne else walk((2 * t * sense) % 1.0)
        lead = math.sin(math.pi * min(1.0, t * 1.6)) * sense
        return swung(pose, 56 * lead, 46 * bend)

    def wing_at(i):
        t, bend = step(i)
        return beating((2 * t * sense) % 1.0, 1.0 - 0.12 * abs(bend), 48 * abs(bend)) if airborne else opening(0.6 * abs(bend))

    def yaw_at(i):
        t = step(i)[0]
        start, finish = (FLY_YAW, 180 - FLY_YAW) if airborne else (0, 180)
        return start + (finish - start) * (0.4 * t + 0.6 * ease(t))  # gently in and out

    def tilt_at(i):
        bend = step(i)[1]
        # In the air, rise into the bank, keeping the wingtip clear.
        return (24 if airborne else 7) * bend, (0.13 if airborne else 0.09) * abs(bend)

    animation(name, count, pose_at, wing_at, yaw_at, tilt_at=tilt_at)


turning("turn", 28, 1, False)
turning("turnback", 28, -1, False)
turning("flyturn", 28, 1, True)
turning("flyturnback", 28, -1, True)

# ---- Picked up, thrown and bumped. In the air the app turns the whole picture, so
# ---- these keep one point in place: the tail when held, and the middle in a tumble.
TAIL, HELD_AT = (0, 0.62, -0.42), (0, 0.32, 0.94)
MIDRIFF, CENTRE = (0, -0.12, -0.16), (0, 0.0, FLOOR - BELOW + HEIGHT / 2)
HANG = -80  # degrees nose-up when held by the tail: nearly straight down


def limbs(world, kind, side, upper, lower, end, out=0.0):
    names = ("arm1", "arm2", "paw") if kind == "arm" else ("leg1", "leg2", "foot")
    sign = 1 if side == "L" else -1
    for name, angle in zip(names, (upper, lower, end)):
        world[f"{name}.{side}"] = rot("Y", -out * sign) @ rot("X", angle)


def by_tail(phase):
    """Hanging upside down by the tail, looking about and waving all four paws."""
    t = phase * math.tau
    world = {}
    for kind, side, offset in OFFSETS:
        a, b = math.sin(t + offset * math.tau), math.sin(t + offset * math.tau - 1.1)
        limbs(world, kind, side, -42 + 20 * a, -52 + 22 * b, -40 + 20 * b)
    world["neck1"], world["neck2"] = rot("X", 10), rot("X", 24 + 5 * math.sin(t))
    world["head"] = rot("Z", 16 * math.sin(t)) @ rot("X", 44 + 6 * math.sin(t - 0.6))
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (-4, 2, 14)[i])
    return posed(world)


def flailing(phase):
    """Head over heels: legs splayed and wheeling, tail curled round."""
    t = phase * math.tau
    world = {}
    for kind, side, offset in OFFSETS:
        a = math.sin(t + offset * math.tau)
        b = math.cos(t + offset * math.tau)
        out = 1 if side == "L" else -1
        upper, lower, end = (("arm1", "arm2", "paw") if kind == "arm" else ("leg1", "leg2", "foot"))
        lean = -34 if kind == "arm" else 30
        world[f"{upper}.{side}"] = rot("Y", -16 * out) @ rot("X", lean + 24 * a)
        world[f"{lower}.{side}"] = rot("Y", -10 * out) @ rot("X", lean + 26 * b)
        world[f"{end}.{side}"] = rot("X", lean + 40 * b)
    world["neck1"], world["neck2"] = rot("X", -6), rot("X", -4 + 5 * math.sin(t))
    world["head"] = rot("X", -8 + 8 * math.sin(t - 0.8))
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", 22 + i * 30 + 8 * math.sin(t - i * 0.8))
    return posed(world)


def flattened():
    """Belly to the wall, spread out along it; the app squashes the picture."""
    world = {}
    for kind, side, _ in OFFSETS:
        out = 1 if side == "L" else -1
        upper, lower, end = (("arm1", "arm2", "paw") if kind == "arm" else ("leg1", "leg2", "foot"))
        lean = -62 if kind == "arm" else 48
        far = 1.0 if side == "L" else 0.72
        world[f"{upper}.{side}"] = rot("Y", -12 * out) @ rot("X", lean * far)
        world[f"{lower}.{side}"] = rot("X", lean * 1.15 * far)
        world[f"{end}.{side}"] = rot("X", lean * 0.4)
    world["neck1"], world["neck2"], world["head"] = rot("X", -4), rot("X", 6), rot("X", 30)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (4, 2, -14)[i])
    return posed(world)


def mixed_hold(a, b, w):
    """Between two ways of holding: pitch, point and place. Half way, when the dragon
    is at its longest, it is moved over to keep the nose in the picture."""
    over = Vector((0, 0.24 * 4 * w * (1 - w), 0))
    return (a[0] + (b[0] - a[0]) * w, Vector(a[1]).lerp(Vector(b[1]), w), Vector(a[2]).lerp(Vector(b[2]), w) + over)


HOLD = (HANG, TAIL, HELD_AT)
ON_FOOT = (0, TAIL, TAIL)
AIRBORNE = (0, TAIL, Vector(TAIL) + Vector((0, 0, fly(0.0)[1])))


def drooping(phase):
    return opening(0.35 + 0.12 * math.sin(phase * math.tau))


animation("pickup", 8, lambda i: blend(stand, by_tail(0.0), ease((i + 1) / 9)),
          lambda i: opening(0.35 * ease((i + 1) / 9)),
          hold_at=lambda i: mixed_hold(ON_FOOT, HOLD, ease((i + 1) / 9)))
animation("held", 24, lambda i: by_tail(i / 24), lambda i: drooping(i / 24),
          hold_at=lambda i: HOLD, shut=lambda i: i in (17, 18))
# Let go gently: the wings open and the flight takes over.
animation("letgo", 10, lambda i: blend(by_tail(0.0), fly(0.0), ease((i + 1) / 11)),
          lambda i: opening(0.35 + 0.65 * ease((i + 1) / 11)),
          yaw_at=lambda i: FLY_YAW * ease((i + 1) / 11),
          hold_at=lambda i: mixed_hold(HOLD, AIRBORNE, ease((i + 1) / 11)))
animation("tumble", 16, lambda i: flailing(i / 16), lambda i: opening(0.45 + 0.25 * math.sin(i / 16 * math.tau)),
          hold_at=lambda i: (0, MIDRIFF, CENTRE), jaw_at=lambda i: 20)
animation("splat", 1, lambda i: flattened(), lambda i: opening(0.3), shut=lambda i: True,
          hold_at=lambda i: (90, MIDRIFF, CENTRE))

# ---- Down in a heap, quickly up, a hard shake of the head, and a glare at the viewer. --
DAZED = 60
HEAP = lying(1.0)
HEAP[0].update({"neck1": rot("X", 74), "neck2": rot("X", 84), "head": rot("X", 12)})  # chin on the floor
GROGGY = braced(0.0, -0.09, 10, 16, 4)


def grumpy(i):
    t = leap(i, DAZED)
    total, lift, grow = through([(0, HEAP), (0.14, HEAP), (0.28, GROGGY), (0.46, stand), (1, stand)], t)
    total = dict(total)
    shake = along([(0.28, 0), (0.33, 1), (0.44, 0.8), (0.52, 0)], t) * math.sin((t - 0.28) * math.tau * 14)
    glare = along([(0.52, 0), (0.62, 1), (0.88, 1), (1, 0)], t)
    for name, share, look in (("neck1", 0.25, 0.1), ("neck2", 0.6, 0.4), ("head", 1.0, 1.0)):
        shaken = rot("Z", 42 * share * shake) @ rot("Y", 14 * share * shake)
        total[name] = rot("Z", 52 * look * glare) @ rot("X", 10 * look * glare) @ shaken @ total[name]
    return total, lift, grow


animation("dazed", DAZED, grumpy,
          lambda i: opening(along([(0, 0.42), (0.28, 0.2), (0.5, 0), (0.62, 0.3), (0.88, 0.3), (1, 0)], leap(i, DAZED))),
          yaw_at=lambda i: along([(0, 26), (0.9, 26), (1, 0)], leap(i, DAZED)),
          shut=lambda i: leap(i, DAZED) < 0.2 or 0.28 < leap(i, DAZED) < 0.5,
          bump_at=lambda i: along([(0.05, 0), (0.15, 1.25), (0.2, 1), (0.84, 1), (0.98, 0)], leap(i, DAZED)))

# ---- Resting on top of a window. The floor line is the window's top edge: the near
# ---- front and back legs hang over it and the far ones stay on top.
LEDGE_YAW = 20
ON_TOP = -0.17  # how far the body sinks to lie on its belly
DANGLE, SETTLEDOWN, SLIP = 32, 40, 36


def hang(world, kind, side, swing=0.0):
    upper, lower, end = (-12, 20, 42) if kind == "arm" else (-34, 26, 40)
    limbs(world, kind, side, upper + swing, lower + swing * 1.5, end + swing * 1.8, 8)


def limp(phase):
    """Head, legs and tail tip all hanging over the front, swaying with each breath."""
    t = phase * math.tau
    sway, breath = 5 * math.sin(t), 0.006 * math.sin(t)
    world = {}
    for kind in ("arm", "leg"):
        reach(world, kind, "R", (-0.12 if kind == "arm" else -0.09, 0.17 - breath))
    hang(world, "arm", "L", 6 * math.sin(t))
    hang(world, "leg", "L", 6 * math.sin(t - 0.7))
    world["neck1"] = rot("Z", 24) @ rot("X", 62)
    world["neck2"] = rot("Z", 30) @ rot("X", 72)
    world["head"] = rot("Z", 26 + sway) @ rot("X", 34 + sway)
    world["tail1"] = rot("Z", -14) @ rot("X", -4)
    world["tail2"] = rot("Z", -30) @ rot("X", -14)
    world["tail3"] = rot("Z", -34) @ rot("X", -62 + sway)
    return posed(world, ON_TOP + breath)


def ledge_wings(phase):
    return opening(0.3 + 0.03 * math.sin(phase * math.tau))


# Mostly asleep, with the odd peek.
animation("dangle", DANGLE, lambda i: limp(i / DANGLE), lambda i: ledge_wings(i / DANGLE),
          yaw_at=lambda i: LEDGE_YAW, shut=lambda i: not 20 <= i < 27)

# Peer over the edge, think about it, lie down, let the legs over one at a time and go limp.
ON_BELLY = lying(0.0)
PEER = braced(-0.03, -0.07, 20, 40, 30)
PEER[0].update({"neck1": rot("Z", 26) @ rot("X", 34), "neck2": rot("Z", 52) @ rot("X", 62), "head": rot("Z", 56) @ rot("X", 58)})
ONE_LEG, BOTH_LEGS = blend(ON_BELLY, ON_BELLY, 0.0), blend(ON_BELLY, ON_BELLY, 0.0)
ONE_LEG[0].update({n: limp(0.0)[0][n] for n in ("arm1.L", "arm2.L", "paw.L")})
BOTH_LEGS[0].update({n: limp(0.0)[0][n] for n in ("arm1.L", "arm2.L", "paw.L", "leg1.L", "leg2.L", "foot.L")})
animation("settledown", SETTLEDOWN,
          lambda i: through([(0, stand), (0.16, PEER), (0.32, PEER), (0.47, ON_BELLY), (0.52, ON_BELLY), (0.63, ONE_LEG), (0.67, ONE_LEG),
                             (0.78, BOTH_LEGS), (1, limp(0.0))], leap(i, SETTLEDOWN)),
          lambda i: opening(along([(0, 0), (0.16, 0.25), (0.42, 0.2), (0.6, 0.05), (1, 0.3)], leap(i, SETTLEDOWN))),
          yaw_at=lambda i: along([(0, 0), (0.2, LEDGE_YAW), (1, LEDGE_YAW)], leap(i, SETTLEDOWN)),
          shut=lambda i: i in (11, 12) or leap(i, SETTLEDOWN) > 0.9)


# The window goes: hang there, look down, look at the viewer, and only then fall.
def midair(look, down):
    world = {}
    for kind, side, _ in OFFSETS:
        hang(world, kind, side)
    world["neck1"] = rot("Z", look * 0.15) @ rot("X", 12 + down * 0.2)
    world["neck2"] = rot("Z", look * 0.5) @ rot("X", 18 + down * 0.5)
    world["head"] = rot("Z", look) @ rot("X", down)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (-6, -2, 10)[i])
    return posed(world, ON_TOP)


FALLING = (flailing(0.0)[0], ON_TOP, {})
animation("slip", SLIP,
          lambda i: through([(0, limp(0.0)), (0.14, midair(0, 0)), (0.3, midair(20, 62)), (0.44, midair(20, 62)), (0.56, midair(56, 6)),
                             (0.84, midair(56, 6)), (1, FALLING)], leap(i, SLIP)),
          lambda i: opening(along([(0, 0.3), (0.14, 0.14), (0.84, 0.14), (1, 0.45)], leap(i, SLIP))),
          yaw_at=lambda i: LEDGE_YAW * (1 - ease((leap(i, SLIP) - 0.8) / 0.2)),
          shut=lambda i: leap(i, SLIP) < 0.1 or i in (23, 24),
          jaw_at=lambda i: along([(0, 0), (0.84, 0), (1, 20)], leap(i, SLIP)))

# ---- Watching a video, with the back to the viewer. Facing left is a yaw of 0, and
# ---- facing straight away from the viewer is -90.
AWAY = -35
SIT = 40  # degrees nose-up when sitting
SEAT, SEATED_AT = (0, 0.02, -0.52), (0, 0.02, -0.70)
VIEW, PEEK, PLONK, REACT = 30, 30, 30, 30
WINGS = 0.68  # half folded: standing wings are edge-on from behind


def seated():
    world = {}
    for kind, side, _ in OFFSETS:
        limbs(world, kind, side, *((26, 30, 50) if kind == "arm" else (-34, -44, 10)), 8 if kind == "leg" else 0)
    world["neck1"], world["neck2"], world["head"] = rot("X", 26), rot("X", 32), rot("X", 40)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (44, 48, 54)[i])
    return posed(world)


def level(pitch, turn=0.0, nod=0.0, roll=0.0):
    """A direction in the room, for a dragon whose whole body is pitched up."""
    return rot("X", pitch) @ rot("Z", turn) @ rot("Y", roll) @ rot("X", nod)


def sit(look=0.0, nod=0.0, roll=0.0, tail=0.0, pitch=SIT, arms=None, out=14):
    world = dict(seated()[0])
    world["neck1"] = level(pitch, look * 0.15, nod * 0.3, roll * 0.3)
    world["neck2"] = level(pitch, look * 0.55, nod * 0.6, roll * 0.6)
    world["head"] = level(pitch, look, nod, roll)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = level(pitch, math.sin(tail - i * 0.9) * (8 + i * 12), (18, 14, -4)[i])
    if arms is not None:
        for side, angle in zip("LR", arms):
            limbs(world, "arm", side, angle, angle * 1.1, angle * 0.9, out)
    return posed(world)


def nudged(held, forward):
    pitch, point, place = held
    return pitch, point, place + Vector((0, -forward, 0))


def on_seat(pitch=SIT, up=0.0):
    return pitch, SEAT, Vector(SEATED_AT) + Vector((0, 0, up))


GLANCE = 100  # how far the head turns to look back over the shoulder


def viewing(t, look=0.0):
    return sit(look + 7 * math.sin(t * math.tau), -4 * math.sin(t * math.tau * 2), 8 * math.sin(t * math.tau), t * math.tau)


def half_folded(t):
    return opening(WINGS + 0.03 * math.sin(t * math.tau))


def turned_away(i):
    return AWAY


# Everything from here on starts and ends on the first picture of "view".
animation("view", VIEW, lambda i: viewing(i / VIEW), lambda i: half_folded(i / VIEW),
          yaw_at=turned_away, hold_at=lambda i: on_seat(), shut=lambda i: i == 18)
# A look over the shoulder at the viewer.
animation("peek", PEEK, lambda i: viewing(leap(i, PEEK), GLANCE * along([(0, 0), (0.28, 1), (0.72, 1), (1, 0)], leap(i, PEEK))),
          lambda i: half_folded(leap(i, PEEK)), yaw_at=turned_away, hold_at=lambda i: on_seat(), shut=lambda i: i in (17, 18))


STOOD = (0, SEAT, SEAT)


def seat_from(w, up=0.0):
    pitch, point, place = mixed_hold(STOOD, on_seat(), w)
    return pitch, point, Vector(SEAT).lerp(Vector(SEATED_AT), w) + Vector((0, 0, up))


def hop():
    total, _, grow = fly(0.0)
    return dict(total), 0.0, grow


def plonking(i):
    """Springs up, spins round in the air and lands on its rump."""
    return through([(0, stand), (0.16, CROUCH), (0.3, hop()), (0.5, sit(0, -8, 0, 0, SIT, (-70, -70))), (0.62, sit(0, 24)), (0.76, sit(0, 4)), (1, viewing(0.0))], leap(i, PLONK))


animation("plonk", PLONK, plonking, lambda i: opening(along([(0, 0), (0.3, 0.9), (0.5, 0.8), (1, WINGS)], leap(i, PLONK))),
          yaw_at=lambda i: along([(0, 0), (0.16, 0), (0.5, 360 + AWAY), (1, 360 + AWAY)], leap(i, PLONK)),
          hold_at=lambda i: seat_from(along([(0, 0), (0.2, 0), (0.48, 1), (1, 1)], leap(i, PLONK)),
                                      along([(0, 0), (0.16, -0.08), (0.33, 0.3), (0.5, 0), (0.57, 0.07), (0.64, 0), (1, 0)], leap(i, PLONK))))


def round_to_you(t, turn=25):
    """From facing away to nearly facing the viewer, and back."""
    return AWAY + turn * along([(0, 0), (0.04, 0), (0.18, 1), (0.8, 1), (0.96, 0), (1, 0)], t)


def laughing(i):
    """Throws its head back laughing, shoulders shaking, and looks round to see if you laughed too."""
    t = leap(i, REACT)
    laugh = along([(0, 0), (0.12, 1), (0.5, 1), (0.62, 0.3), (0.9, 0.3), (1, 0)], t)
    shake = math.sin(t * math.tau * 9) * laugh
    look = GLANCE * along([(0, 0), (0.5, 0), (0.62, 1), (0.86, 1), (1, 0)], t)
    back = along([(0, 0), (0.12, -26), (0.5, -26), (0.62, 0), (1, 0)], t)
    return sit(look, back + 9 * shake, 0, t * math.tau * 2, SIT, None)


def frightened(i):
    """Leaps in fright, hides low behind its wings and peeps out again."""
    t = leap(i, REACT)
    scared = sit(0, -24, 0, 0.6, SIT, (-60, -60))
    hiding = sit(0, 36, 0, 0.6, SIT)
    peep = sit(0, 20, 20, 0.6, SIT)
    return through([(0, viewing(0.0)), (0.05, viewing(0.0)), (0.09, scared), (0.24, scared), (0.36, hiding), (0.62, hiding), (0.74, peep), (0.86, peep), (1, viewing(0.0))], t)


def cheering(i):
    """Up on its haunches with both arms and wings in the air, cheering."""
    t = leap(i, REACT)
    wave = math.sin(t * math.tau * 5) * 18
    up = sit(0, -16, 0, t * math.tau * 2, 58, (-70 + wave, -70 - wave), 82)
    return through([(0, viewing(0.0)), (0.05, viewing(0.0)), (0.2, up), (0.78, up), (1, viewing(0.0))], t)


def bounce(t, start, end, times, height):
    return height * abs(math.sin((t - start) / (end - start) * math.pi * times)) if start < t < end else 0.0


animation("laugh", REACT, laughing, lambda i: opening(WINGS + 0.13 * along([(0, 0), (0.12, 1), (0.5, 1), (0.64, 0), (1, 0)], leap(i, REACT)) * math.sin(leap(i, REACT) * math.tau * 9)),
          yaw_at=lambda i: round_to_you(leap(i, REACT)), shut=lambda i: 0.1 < leap(i, REACT) < 0.8, jaw_at=lambda i: along([(0, 0), (0.12, 18), (0.86, 14), (1, 0)], leap(i, REACT)),
          hold_at=lambda i: on_seat(SIT, bounce(leap(i, REACT), 0.12, 0.5, 7, 0.02)))
animation("fright", REACT, frightened, lambda i: opening(along([(0, WINGS), (0.1, 1), (0.26, 0.9), (0.4, 0.45), (0.7, 0.45), (1, WINGS)], leap(i, REACT))),
          yaw_at=lambda i: round_to_you(leap(i, REACT)), hold_at=lambda i: on_seat(SIT, along([(0, 0), (0.14, 0.24), (0.28, 0), (1, 0)], leap(i, REACT))))
animation("cheer", REACT, cheering,
          lambda i: opening(along([(0, WINGS), (0.2, 0.8), (0.78, 0.8), (1, WINGS)], leap(i, REACT)) + 0.14 * bounce(leap(i, REACT), 0.2, 0.78, 3, 0.07) / 0.07),
          yaw_at=lambda i: round_to_you(leap(i, REACT), 55), jaw_at=lambda i: 20 * along([(0, 0), (0.2, 1), (0.78, 1), (1, 0)], leap(i, REACT)), shut=lambda i: 0.22 < leap(i, REACT) < 0.76,
          hold_at=lambda i: nudged(on_seat(SIT + 18 * along([(0, 0), (0.2, 1), (0.78, 1), (1, 0)], leap(i, REACT)), bounce(leap(i, REACT), 0.2, 0.78, 3, 0.07) - 0.06 * along([(0, 0), (0.2, 1), (0.78, 1), (1, 0)], leap(i, REACT))), 0.2 * along([(0, 0), (0.2, 1), (0.78, 1), (1, 0)], leap(i, REACT))))

# ---- Dancing. Every loop is four beats of eight pictures each, with the beat on pictures 0, 8, 16
# ---- and 24, and starts where the movements into it end. src/main.gd keeps them in time.
N_DANCE = 32
FACING = 35  # turned towards the viewer


def beats(i):
    return i / N_DANCE * 4


def on_beat(b):
    """1 on each beat, 0 half way between."""
    return 0.5 + 0.5 * math.cos(b * math.tau)


def swing(b, every=4.0, late=0.0):
    return math.sin((b - late) / every * math.tau)


def drifting(b):
    """Standing with its eyes shut, head drifting from side to side: for slow songs, and while
    there is music but no beat yet."""
    world = {}
    for name, turn, nod in (("neck1", 0.25, 0.5), ("neck2", 0.6, 1.0), ("head", 1.0, 0.7)):
        world[name] = (rot("Z", swing(b) * 30 * turn) @ rot("Y", -swing(b) * 12 * turn)
                       @ rot("X", (-6 + 5 * swing(b, 2)) * nod))
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("Z", swing(b, 4, i * 0.4) * (6 + i * 6))
    bob = -0.006 * swing(b, 2)
    for kind, side, _ in OFFSETS:
        reach(world, kind, side, (0.0, -bob))
    return posed(world, bob)


def nodding(b):
    """Sits nodding to every beat, drumming one paw."""
    tap = abs(math.sin(b * math.pi))
    total, lift, grow = sit(swing(b) * 10, 18 * on_beat(b) - 4, swing(b) * 8, b / 2 * math.tau)
    total = dict(total)
    for name, angle in (("arm1", 26 - 60 * tap), ("arm2", 30 - 45 * tap), ("paw", 50 - 40 * tap)):
        total[name + ".L"] = rot("X", angle)
    return total, lift, grow


def spinning(b):
    """Rears up on its haunches, waving its paws, while turning right round."""
    wave = math.sin(b * math.tau)
    total, lift, grow = sit(wave * 18, -12, wave * 12, b * math.tau, 58, (-30 + 34 * wave, -30 - 34 * wave), 22)
    total = dict(total)
    for i, name in enumerate(("tail1", "tail2", "tail3")):  # curled round, so that it fits
        total[name] = level(58, (30, 65, 105)[i] + 10 * wave, (18, 14, -4)[i])
    return total, lift, grow


animation("drift", N_DANCE, lambda i: drifting(beats(i)), lambda i: standing(5 * swing(beats(i))),
          yaw_at=lambda i: FACING, shut=lambda i: True, tilt_at=lambda i: (3 * swing(beats(i)), 0.0))
animation("nod", N_DANCE, lambda i: nodding(beats(i)), lambda i: opening(0.3 + 0.25 * on_beat(beats(i))),
          yaw_at=lambda i: FACING, hold_at=lambda i: on_seat(), shut=lambda i: i in (20, 21))
animation("spin", N_DANCE, lambda i: spinning(beats(i)), lambda i: opening(0.4 + 0.15 * on_beat(beats(i))),
          yaw_at=lambda i: FACING + 360 * beats(i) / 4, jaw_at=lambda i: 14.0,
          hold_at=lambda i: on_seat(58, 0.07 * abs(math.sin(beats(i) * math.pi))))


def at(i, count):
    """How far through a movement picture i is, from the very start to the very end."""
    return i / (count - 1)


# Turning to face the viewer, stepping round.
animation("cue", 12,
          lambda i: blend(blend(stand, drifting(0.0), ease(at(i, 12))), walk(at(i, 12)), 0.7 * math.sin(at(i, 12) * math.pi)),
          lambda i: standing(0.0), yaw_at=lambda i: FACING * ease(at(i, 12)), shut=lambda i: at(i, 12) > 0.7)
# Sitting down.
animation("bopdown", 18,
          lambda i: through([(0, drifting(0.0)), (0.35, CROUCH), (1, nodding(0.0))], at(i, 18)),
          lambda i: opening(0.55 * ease(at(i, 18))), yaw_at=lambda i: FACING, shut=lambda i: at(i, 18) < 0.3,
          hold_at=lambda i: seat_from(along([(0, 0), (0.3, 0), (0.85, 1), (1, 1)], at(i, 18))))
# Rearing up to spin.
animation("spinup", 10,
          lambda i: blend(nodding(0.0), spinning(0.0), ease(at(i, 10))),
          lambda i: opening(0.55), yaw_at=lambda i: FACING, jaw_at=lambda i: 14.0 * at(i, 10),
          hold_at=lambda i: on_seat(SIT + (58 - SIT) * ease(at(i, 10)), 0.08 * math.sin(at(i, 10) * math.pi)))


# ---- The cow dance: two high-kick bounces with one side's legs out, then two with the other's,
# ---- turning a quarter as they swap. Eight beats, once round.
N_COW, COW_EACH = 64, 2


def cow_side(b):
    """1 with the left legs out, -1 with the right, crossing over quickly on the beat."""
    return max(-1.0, min(1.0, math.sin(b * math.pi / COW_EACH) * COW_EACH * 1.6))


def cow_pose(b):
    side = cow_side(b)
    air = abs(math.sin(b * math.pi))  # down on each beat, off the floor between them
    pump = 0.62 + 0.38 * air
    up = {"L": max(0.0, side) ** 0.7 * pump, "R": max(0.0, -side) ** 0.7 * pump}
    bob = 0.016 * air - 0.012
    world = {}
    for kind, which, _ in OFFSETS:
        if up[which] > 0.001:
            angles = (-62, -70, -52) if kind == "arm" else (46, 54, 24)
            limbs(world, kind, which, *(a * up[which] for a in angles), 20 * up[which])
        else:
            reach(world, kind, which, (0.0, -bob))
    nod = 10 * on_beat(b) - 5
    for name, turn, much in (("neck1", 0.2, 0.4), ("neck2", 0.6, 0.8), ("head", 1.0, 0.8)):
        world[name] = rot("Z", -14 * side * turn) @ rot("X", nod * much)
    for i, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("Z", math.sin(b * math.pi / COW_EACH - i * 0.8) * (10 + i * 12))
    return posed(world, bob)


def cow_yaw(b):
    """Held through each stretch, and turned a quarter only as the sides swap. Starts and ends
    facing as the other dances do."""
    j = round(b / COW_EACH)
    w = ease(max(0.0, min(1.0, (b - j * COW_EACH + 0.4) / 0.8)))
    return FACING + 90 * (j - 1 + w) + 45


def cow_hold(i):
    b = i / 8
    point = (-0.07 if cow_side(b) > 0 else 0.07, 0.0, FLOOR)
    return 0.0, point, (point[0], point[1], FLOOR + 0.045 * abs(math.sin(b * math.pi)))


animation("cow", N_COW, lambda i: cow_pose(i / 8), lambda i: standing(9 * math.sin(i / 8 * math.tau)),
          yaw_at=lambda i: cow_yaw(i / 8), hold_at=cow_hold, tilt_at=lambda i: (-11 * cow_side(i / 8), 0.0),
          jaw_at=lambda i: 12.0, shut=lambda i: i in (20, 21))
# Opening its eyes and getting ready, from the drifting dance.
animation("cowon", 8, lambda i: blend(drifting(0.0), cow_pose(0.0), ease(at(i, 8))),
          lambda i: standing(0.0), yaw_at=lambda i: FACING, jaw_at=lambda i: 12.0 * at(i, 8),
          shut=lambda i: at(i, 8) < 0.4)


# ---- Being stroked: leaning into the hand, and rolling over as a treat. The loops start and
# ---- end on the same pose, and the other clips are also played backwards to get up again.
N_PETON, N_PET, N_ROLLON, N_ROLL = 12, 32, 20, 32


def leaning(p):
    """Head pushed up into the hand, rubbing from side to side; tail thumping."""
    rub = math.sin(p * math.tau * 2)
    world = dict(legs(0.01, -0.035, 0)[0])
    for name, share, up in (("neck1", 0.25, -10), ("neck2", 0.6, -18), ("head", 1.0, -6)):
        world[name] = rot("Z", (10 + 8 * rub) * share) @ rot("Y", 28 * rub * share) @ rot("X", up + 9 * abs(rub))
    for j, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", math.sin(p * math.tau * 4 - j * 0.7) * (5 + j * 8)) @ rot("Z", math.sin(p * math.tau * 2 - j * 0.8) * (6 + j * 7))
    return posed(world, -0.035)


def pet_tilt(p):
    return 7 + 4 * math.sin(p * math.tau * 2)


animation("peton", N_PETON, lambda i: blend(stand, leaning(0.0), ease(at(i, N_PETON))),
          lambda i: standing(0.0), yaw_at=lambda i: 32 * ease(at(i, N_PETON)),
          tilt_at=lambda i: (pet_tilt(0.0) * ease(at(i, N_PETON)), 0.0), shut=lambda i: at(i, N_PETON) > 0.5)
animation("pet", N_PET, lambda i: leaning(i / N_PET), lambda i: standing(5 * math.sin(i / N_PET * math.tau * 4)),
          yaw_at=lambda i: 32, tilt_at=lambda i: (pet_tilt(i / N_PET), 0.0), shut=lambda i: True)


def on_back(p, over):
    """Lying down, and as "over" goes to 1, on its back with its paws waving."""
    wave = math.sin(p * math.tau * 2)
    world = dict(lying(0.0)[0])
    for name, turn, up in (("neck1", 0.25, 12), ("neck2", 0.6, 8), ("head", 1.0, -4)):
        world[name] = rot("Z", 22 * turn * over) @ rot("Y", 20 * wave * turn * over) @ rot("X", up)
    for j, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (-6, -2, -22)[j]) @ rot("Z", math.sin(p * math.tau - j * 0.9) * (6 + j * 10))
    up_world = dict(world)
    for j, side in enumerate("LR"):
        w = math.sin(p * math.tau * 2 + j * math.pi)
        limbs(up_world, "arm", side, -40 + 18 * w, 20 + 35 * w, 60, 10 + 14 * j)
        limbs(up_world, "leg", side, -46 - 14 * w, 30 + 30 * w, 30, 12 + 18 * j)
    return blend(posed(world, -0.17), posed(up_world, -0.17), over)


def going_over(t):
    return ease((t - 0.4) / 0.6)


def rolled_by(over):
    return -116 * over, 0.2 * math.sin(over * math.pi) - 0.05 * over


def dropping(i):
    t = at(i, N_ROLLON)
    return through([(0, leaning(0.0)), (0.42, on_back(0.0, 0.0)), (1, on_back(0.0, 1.0))], t) if t < 0.42 else on_back(0.0, going_over(t))


def drop_tilt(i):
    t = at(i, N_ROLLON)
    roll, rise = rolled_by(going_over(t))
    return pet_tilt(0.0) * (1 - ease(t / 0.4)) + roll, rise


animation("rollon", N_ROLLON, dropping,
          lambda i: (lambda side: folding_wing(side, ease(at(i, N_ROLLON) / 0.6))),
          yaw_at=lambda i: 32 - 7 * ease(at(i, N_ROLLON)), tilt_at=drop_tilt,
          jaw_at=lambda i: 12 * going_over(at(i, N_ROLLON)), shut=lambda i: True)
animation("roll", N_ROLL, lambda i: on_back(i / N_ROLL, 1.0), lambda i: (lambda side: folding_wing(side, 1.0)),
          yaw_at=lambda i: 25 + 10 * math.sin(i / N_ROLL * math.tau), tilt_at=lambda i: (rolled_by(1.0)[0] + 18 * math.sin(i / N_ROLL * math.tau), rolled_by(1.0)[1]),
          jaw_at=lambda i: 16.0, shut=lambda i: 10 <= i < 20)


# ---- Pouncing on the pointer: stalk and wiggle, then either spring onto it or overshoot
# ---- and somersault. The app moves the window; these are the poses. Times run from 0 to 1
# ---- through the whole of a pounce, and each clip covers part of it.
POUNCE_BACK = 0.13  # drawn this far back in the picture, so that no head is cut off


def pounce_crouch(chin=0.0, low=-0.16, arm=0.17, leg=0.02):
    world = {}
    for kind, side, _ in OFFSETS:
        reach(world, kind, side, (-0.12, arm) if kind == "arm" else (-0.02, leg))
    world["neck1"], world["neck2"], world["head"] = rot("X", 30 + chin), rot("X", 18 + chin), rot("X", -12)
    for j, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (30, 44, 60)[j])
    return posed(world, low)


def pounce_air(arm=-78, leg=64, neck=16):
    world = {}
    for kind, side, _ in OFFSETS:
        limbs(world, kind, side, *((arm, arm * 0.85, arm * 0.6) if kind == "arm" else (leg, leg, leg * 1.2)), 5)
    world["neck1"], world["neck2"], world["head"] = rot("X", neck), rot("X", neck), rot("X", -neck * 0.4)
    for j, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (-14, -12, -4)[j])
    return posed(world, 0.05)


def pounce_ball():
    """Curled up tight, for rolling."""
    world = {}
    for kind, side, _ in OFFSETS:
        limbs(world, kind, side, *((-40, 20, 40) if kind == "arm" else (-55, 25, 10)), 4)
    world["neck1"], world["neck2"], world["head"] = rot("X", 62), rot("X", 112), rot("X", 140)
    for j, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("X", (-40, -95, -150)[j])
    return posed(world, 0.0)


def wiggling(pose, swing, lag):
    """The hips and tail swing; the chest, head and front paws stay put."""
    total, lift, grow = pose
    world, grow = dict(total), dict(grow)
    turn = rot("Z", swing) @ rot("X", -5 * min(1.0, abs(swing) / 27)) @ rot("Y", swing * 0.4)
    world["hips"] = turn @ total["hips"]
    for side in "LR":
        hip = bones["leg1." + side][0] - bones["hips"][0]
        moved = turn @ hip - hip
        lean = math.degrees(math.asin(max(-0.9, min(0.9, moved.x / 0.39))))
        for name in ("leg1.", "leg2."):  # lean the leg so that the foot stays where it was
            world[name + side] = rot("Y", lean) @ total[name + side]
        grow["leg1." + side] = (Vector((0, -moved.y * 0.6, -moved.z)), 1.0)
    for j, name in enumerate(("tail1", "tail2", "tail3")):
        world[name] = rot("Z", swing * (0.9 + 0.45 * j) + lag * (10 + 14 * j)) @ total[name]
    return world, lift, grow


def swings(t, begin, end, count):
    if not begin < t < end:
        return 0.0
    u = (t - begin) / (end - begin)
    return math.sin(u * math.tau * count) * min(1.0, u * 4, (1 - u) * 4)


def pounce(name, count, time_of, poses, fold, pitch, up, yaw, flare=((0, 0), (1, 0)), jaw=((0, 0), (1, 0)),
           shut=(), seat=((0, 0), (1, 0)), back=((0, 0), (1, 0)), post=None, middle=None):
    def value(keys, i):
        return along(list(keys), time_of(i))

    def pose(i):
        mixed = through(poses, time_of(i))
        return post(time_of(i), mixed) if post else mixed

    def wing(i):
        folded = value(fold, i)
        if folded > 0.001:
            return lambda side: folding_wing(side, folded)
        if value(seat, i) > 0.001:
            return standing(SIT * value(seat, i))
        return opening(value(flare, i))

    def hold(i):
        sat = value(seat, i)
        if middle and sat <= 0.001:  # rolling: turn about the middle of the body
            return value(pitch, i), middle, Vector(middle) + Vector((0, POUNCE_BACK + value(back, i), value(up, i)))
        tipped, point, place = seat_from(sat, value(up, i))
        return tipped + value(pitch, i), point, Vector(place) + Vector((0, POUNCE_BACK + value(back, i), 0))

    animation(name, count, pose, wing, yaw_at=lambda i: value(yaw, i), hold_at=hold, jaw_at=lambda i: value(jaw, i),
              shut=lambda i: any(a < time_of(i) < b for a, b in shut))


# Stalking: slinks forward flat to the floor, then wiggles, turned towards the front.
N_STALK, N_SPRING, N_FUMBLE = 51, 30, 43


def stalk_time(i):
    return 0.36 * i / 23 if i <= 23 else 0.36 + 0.18 * (i - 23) / (N_STALK - 24)


def creeping(step):
    return blend(pounce_crouch(2), walk(step), 0.3)


def stalk_wiggle(t, pose):
    swing = swings(t, 0.37, 0.54, 3)
    lag = math.cos((t - 0.37) / 0.17 * math.tau * 3) if 0.37 < t < 0.54 else 0.0
    return wiggling(pose, 27 * swing, -lag * min(1.0, abs(swing) * 3))


pounce("stalk", N_STALK, stalk_time,
       [(0, stand), (0.1, pounce_crouch(4)), (0.16, creeping(0.0)), (0.21, creeping(0.25)), (0.26, creeping(0.5)),
        (0.31, creeping(0.75)), (0.36, pounce_crouch()), (1, pounce_crouch())],
       fold=[(0, 0), (0.12, 0.93), (1, 0.93)], pitch=[(0, 0), (0.1, -10), (0.36, -10), (0.4, -14), (1, -14)],
       up=[(0, 0), (0.1, 0.05), (1, 0.05)], yaw=[(0, 0), (0.33, 0), (0.4, 38), (1, 38)], post=stalk_wiggle)
# Springing: onto the pointer, pins it, grins and hops back.
pounce("spring", N_SPRING, lambda i: 0.54 + 0.46 * i / (N_SPRING - 1),
       [(0.54, pounce_crouch()), (0.57, pounce_crouch(6, -0.19, 0.19, 0.04)), (0.63, pounce_air()), (0.68, pounce_air(-60, 20, 30)),
        (0.72, pounce_crouch(24, -0.09, 0.12, 0.0)), (0.77, pounce_crouch(14, -0.09, 0.12, 0.0)),
        (0.86, pounce_crouch(14, -0.09, 0.12, 0.0)), (0.92, pounce_air(-24, 18, -6)), (1, stand)],
       fold=[(0, 0.93), (0.55, 0.93), (0.61, 0), (1, 0)], flare=[(0, 0), (0.56, 0), (0.63, 0.75), (0.74, 0.1), (0.8, 0), (1, 0)],
       pitch=[(0.54, -14), (0.57, -15), (0.61, 20), (0.68, -12), (0.73, -6), (0.86, -6), (0.92, 8), (1, 0)],
       up=[(0.54, 0.05), (0.57, 0.05), (0.62, 0), (0.72, 0.05), (0.86, 0.05), (1, 0)],
       yaw=[(0.54, 38), (0.59, 0), (0.72, 0), (0.78, 26), (0.86, 26), (0.93, 0), (1, 0)],
       jaw=[(0, 0), (0.74, 0), (0.79, 14), (0.86, 14), (0.93, 0), (1, 0)])


# Fumbling: too much leap, head over heels, and ends up sitting and dizzy.
def dizzy(t, pose):
    shake = swings(t, 0.76, 0.9, 3)
    world = dict(pose[0])
    world["neck2"] = rot("Y", 20 * shake) @ world["neck2"]
    world["head"] = rot("Y", 42 * shake) @ world["head"]
    return world, pose[1], pose[2]


sat_down = sit(0, 10, 0, 0)
pounce("fumble", N_FUMBLE, lambda i: 0.32 + 0.68 * i / (N_FUMBLE - 1),
       [(0.32, pounce_crouch()), (0.37, pounce_crouch(6, -0.19, 0.19, 0.04)), (0.44, pounce_air()), (0.52, pounce_ball()),
        (0.68, pounce_ball()), (0.73, sat_down), (0.88, sat_down), (0.94, legs(0.0, -0.05, 10)), (1, stand)],
       fold=[(0.32, 0.93), (0.36, 0.93), (0.41, 0), (0.46, 0), (0.52, 1), (0.67, 1), (0.73, 0), (1, 0)],
       flare=[(0, 0), (0.36, 0), (0.44, 0.9), (0.5, 0), (1, 0)],
       pitch=[(0.32, -14), (0.37, -15), (0.43, 20), (0.48, -20), (0.7, -360), (1, -360)],
       up=[(0.32, 0.05), (0.37, 0.05), (0.44, 0.03), (0.49, 0.22), (0.58, 0.32), (0.66, 0.22), (0.72, 0), (1, 0)],
       yaw=[(0.32, 38), (0.37, 0), (0.72, 0), (0.77, 28), (0.9, 28), (0.95, 0), (1, 0)],
       seat=[(0, 0), (0.7, 0), (0.75, 1), (0.88, 1), (0.95, 0), (1, 0)],
       back=[(0, 0), (0.68, 0), (0.75, -0.14), (0.88, -0.14), (0.96, 0), (1, 0)],
       jaw=[(0, 0), (0.4, 0), (0.46, 16), (0.52, 0), (1, 0)], shut=((0.5, 0.7),), post=dizzy, middle=(0.0, -0.3, -0.25))


# ---- Antics: a sneeze, chasing its own tail and toasting a marshmallow. --------
N_ANTIC, N_TOAST, SITTING = 80, 108, 14


def jolt(t, begin, end, count):
    if not begin < t < end:
        return 0.0
    u = (t - begin) / (end - begin)
    return math.sin(u * math.tau * count) * min(1.0, u * 5, (1 - u) * 5)


def shaken(pose, amount):
    world = dict(pose[0])
    for name, share in (("neck2", 0.4), ("head", 1.0)):
        world[name] = rot("Z", 30 * amount * share) @ world[name]
    return world, pose[1], pose[2]


def nose_up(k):
    pose = braced(0.05 * k, 0.05 * k, -30 * k, -46 * k, -34 * k)
    world = dict(pose[0])
    limbs(world, "arm", "L", -70 * k, -40 * k, 30 * k, 4)
    return world, pose[1], pose[2]


ACHOO = braced(-0.05, -0.11, 38, 44, 22)


def sneeze_time(i):
    return i / (N_ANTIC - 1)


def sneezing(i):
    t = sneeze_time(i)
    pose = through([(0, stand), (0.12, nose_up(0.45)), (0.18, nose_up(0.2)), (0.3, nose_up(0.75)), (0.36, nose_up(0.5)),
                    (0.5, nose_up(0.75)), (0.55, nose_up(0.8)), (0.6, ACHOO), (0.74, ACHOO), (0.82, stand), (1, stand)], t)
    pose = shaken(pose, jolt(t, 0.8, 0.97, 4) + 0.3 * jolt(t, 0.4, 0.55, 6) + 0.35 * jolt(t, 0.62, 0.76, 2))
    world = dict(pose[0])
    for j, name in enumerate(("tail1", "tail2", "tail3")):  # up in the air as he skids
        world[name] = rot("X", held_between(t, 0.57, 0.62, 0.72, 0.84) * (18 + j * 16)) @ world[name]
    return world, pose[1], pose[2]


def sneeze_hold(i):
    middle = (0.0, -0.1, -0.25)
    t = sneeze_time(i)
    return (along([(0, 0), (0.55, 0), (0.62, 16), (0.74, 6), (0.82, 0), (1, 0)], t), middle,
            Vector(middle) + Vector((0, 0.09 * held_between(t, 0.54, 0.6, 0.76, 0.86), along([(0, 0), (0.55, 0), (0.62, 0.08), (0.72, 0), (1, 0)], t))))


animation("sneeze", N_ANTIC, sneezing, lambda i: standing(2 * math.sin(sneeze_time(i) * math.tau * 3) + 18 * held_between(sneeze_time(i), 0.08, 0.5, 0.56, 0.6) + 16 * held_between(sneeze_time(i), 0.56, 0.61, 0.72, 0.84)),
          yaw_at=lambda i: along([(0, 0), (0.76, 0), (0.86, 28), (1, 0)], sneeze_time(i)),
          jaw_at=lambda i: along([(0, 0), (0.12, 8), (0.18, 2), (0.3, 12), (0.36, 4), (0.52, 18), (0.57, 0), (0.6, 26), (0.74, 20), (0.8, 0), (1, 0)], sneeze_time(i)),
          shut=lambda i: 0.5 < sneeze_time(i) < 0.8, hold_at=sneeze_hold)


def curled_round(pose, k):
    """Head and tail brought round towards each other."""
    world = dict(pose[0])
    for name, turn in (("neck1", 42), ("neck2", 98), ("head", 140), ("tail1", -46), ("tail2", -104), ("tail3", -165)):
        world[name] = rot("Z", turn * k) @ world[name]
    return world, pose[1], pose[2]


def dizzy_pose(i):
    t = i / (N_ANTIC - 1)
    if t < 0.55:
        k = along([(0, 0), (0.08, 0.7), (0.55, 0.9)], t)
        if t <= 0.08:
            return curled_round(stand, k)
        turns = along([(0, 0), (0.08, 0), (0.55, 3.0), (1, 3.0)], t)
        return curled_round(blend(stand, walk((turns * 3.0) % 1.0), min(1.0, k * 1.5)), k)
    wobble = jolt(t, 0.56, 0.74, 2.5)
    swayed = shaken(legs(0.03 * wobble, -0.03, 6), 1.3 * wobble)
    flop = shaken(lying(0.9), 0.8 * jolt(t, 0.79, 0.9, 1.5))
    return through([(0.55, curled_round(stand, 0.9)), (0.61, swayed), (0.72, swayed), (0.765, flop), (0.9, flop), (1, stand)], t)


def dizzy_hold(i):
    t = i / (N_ANTIC - 1)
    return 0.0, (0, 0, 0), (0.05 * jolt(t, 0.56, 0.74, 2.5), along([(0, 0), (0.72, 0), (0.8, 0.17), (0.9, 0.17), (1, 0)], t), 0)


animation("dizzy", N_ANTIC, dizzy_pose, lambda i: (lambda side: folding_wing(side, 0.38 * held_between(i / (N_ANTIC - 1), 0.04, 0.14, 0.86, 0.97))),
          tilt_at=lambda i: (-13 * held_between(i / (N_ANTIC - 1), 0.08, 0.2, 0.5, 0.58) + 14 * jolt(i / (N_ANTIC - 1), 0.56, 0.74, 2), 0.0),
          yaw_at=lambda i: along([(0, 0), (0.08, 0), (0.55, 1080), (1, 1080)], i / (N_ANTIC - 1)),
          jaw_at=lambda i: along([(0, 0), (0.6, 0), (0.66, 12), (0.78, 4), (1, 0)], i / (N_ANTIC - 1)),
          shut=lambda i: 0.78 < i / (N_ANTIC - 1) < 0.9, hold_at=dizzy_hold)


# Toasting: sits, holds a stick in the near paw (the app draws it), and gets up again.
def seated_share(i):
    return ease(min(1.0, min(i, N_TOAST - 1 - i) / SITTING))


def toast_time(i):
    return min(1.0, max(0.0, (i - SITTING) / 80))


def toasting(look, nod, up=-52):
    world = dict(sit(look, nod, 0)[0])
    limbs(world, "arm", "L", up, up * 0.55, up * 0.4, 12)
    return posed(world)


def toast_pose(i):
    keys = [(0, (0, 4)), (0.14, (0, 6)), (0.22, (55, -14)), (0.34, (60, -16)), (0.38, (4, -44, -74)), (0.44, (0, -36, -74)), (0.5, (0, -20)),
            (0.56, (0, 22)), (0.64, (0, 2, -52)), (0.74, (0, 26, -128)), (0.84, (10, -4, -64)), (1, (0, 4))]
    t = toast_time(i)
    pose = through([(k, toasting(*v)) for k, v in keys], t)
    return blend(stand, shaken(pose, 0.35 * jolt(t, 0.86, 0.96, 3)), seated_share(i))


animation("toast", N_TOAST, toast_pose, lambda i: standing(SIT * seated_share(i)),
          yaw_at=lambda i: seated_share(i) * along([(0, 0), (0.18, 0), (0.25, 34), (0.4, 34), (0.46, 0), (1, 0)], toast_time(i)),
          jaw_at=lambda i: along([(0, 0), (0.06, 0), (0.08, 10), (0.16, 10), (0.18, 0), (0.48, 0), (0.52, 20), (0.6, 20), (0.63, 0),
                                  (0.72, 0), (0.75, 24), (0.79, 0), (0.82, 14), (0.845, 0), (0.87, 14), (0.895, 0), (1, 0)], toast_time(i)),
          shut=lambda i: 0.8 < toast_time(i) < 0.95, hold_at=lambda i: seat_from(seated_share(i)))


# ---- Curling up to sleep: the posed dragon is bent round into a ring. ----------
CURVE = 2.7  # radians of bend per unit of length when fully curled
MIDDLE = -0.22  # the point along the body that the bend is measured from
LEVEL, TILTED = 0.14, 0.5  # the camera looks down more as the coil forms


HEAD_FROM = -0.52  # ahead of this the dragon is head, which stays rigid
HEAD_TURN = 100
TAIL_FROM = 0.45


def bent(co, curl, head_drop=0.0, horn=0.0):
    """Bends nose and tail round towards the viewer, in the floor plane.
    "horn" is how far a point belongs to the head although it lies over the neck."""
    k = CURVE * curl
    if k < 1e-4:
        return co.copy()
    radius, along = 1 / k, co.y - MIDDLE

    def at(x, s, stiff=False):
        if s > TAIL_FROM and not stiff:  # the tail curls in tighter than the body
            turned, tight = k * TAIL_FROM, 1 / (k * (1 + 0.3 * curl))
            angle = turned + (s - TAIL_FROM) / tight
            middle = Vector((radius + (tight - radius) * math.cos(turned),
                             MIDDLE - (tight - radius) * math.sin(turned)))
            return Vector((middle.x - (tight - x) * math.cos(angle), middle.y + (tight - x) * math.sin(angle), co.z))
        straight = HEAD_FROM if stiff else max(s, HEAD_FROM)
        angle, beyond = k * straight, s - straight
        return Vector((radius - (radius - x) * math.cos(angle) + beyond * math.sin(angle),
                       MIDDLE + (radius - x) * math.sin(angle) + beyond * math.cos(angle), co.z))

    place = at(co.x, along)
    if horn:
        place = place.lerp(at(co.x, along, True), horn)
    # The head carries on round the curl, to lie in front with its face in view.
    turned = max(horn, ease((-0.36 - along) / 0.24))
    if turned:
        pivot = at(0, HEAD_FROM)
        place = pivot + rot("Z", HEAD_TURN * curl * turned) @ (place - pivot)
        place.z = co.z - head_drop * turned
    return place


def screen_height(co, tilt):
    """How high on the picture a point appears."""
    length = math.hypot(1, tilt)
    return -co.x * tilt / length + (co.z - (FLOOR - BELOW + HEIGHT / 2)) / length


HORNS = [ease((v.co.z - 0.24) / 0.1) if v.co.y < -0.15 else 0.0 for v in trunk.data.vertices]


def curled(progress, breath=0.0):
    """Poses the dragon part way to sleep and returns temporary curled-up copies."""
    down, curl, rest = ease(progress / 0.45), ease((progress - 0.18) / 0.72), ease((progress - 0.55) / 0.4)
    apply(rig, blend(stand, lying(rest), down))
    close_eyes(progress > 0.72)
    body.hide_render = True
    parts = [trunk]
    for piece in parts:
        piece.hide_render = False
        piece.modifiers["outline"].show_viewport = False
    depsgraph = bpy.context.evaluated_depsgraph_get()
    pieces = []
    for obj in list(scene.objects):
        if obj.type not in ("MESH", "CURVE") or obj.hide_render:
            continue
        shown = obj.evaluated_get(depsgraph)
        mesh = bpy.data.meshes.new_from_object(shown, depsgraph=depsgraph)
        mesh.transform(shown.matrix_world)
        pieces.append((obj, mesh))

    # Fold the wings onto the straight body first, then bend everything together.
    trunk_mesh = next(mesh for obj, mesh in pieces if obj == trunk)
    points = [v.co.copy() for v in trunk_mesh.vertices]
    back = float(np.percentile([v.z for v in points if -0.18 < v.y < 0.3 and abs(v.x) < 0.06], 90))
    under = BVHTree.FromPolygons(points, [list(f.vertices) for f in trunk_mesh.polygons])
    for side in (1, -1):
        amount = ease(progress / 0.6)
        for mesh, outlined in folding_wing(side, amount, under if amount > 0.001 else None, back, rig.location.z):
            pieces.append(("rib" if outlined else "wing", mesh))
    # Lower the head until the chin rests just off the floor, on a paw.
    chin = min(v.z for v in points if v.y < -0.62)
    ground = min(v.z for v in points)
    head_drop = (chin - ground - 0.13) * rest * (1 - 0.35 * max(0.0, breath))
    ribs = []  # how much each point rises and falls with the breath
    for obj, mesh in pieces:
        ribs.append([ease((0.42 - abs(v.co.y + 0.08)) / 0.25) for v in mesh.vertices])
        for vertex in mesh.vertices:
            horn = HORNS[vertex.index] if obj == trunk else 0.0
            vertex.co = bent(vertex.co, curl, head_drop, horn)

    # Turn the face a little to the side, centre the coil and stand it on the floor.
    whole = next(mesh for obj, mesh in pieces if obj == trunk)
    centre = sum((v.co for v in whole.vertices), Vector()) / len(whole.vertices)
    turn = rot("Z", -32 * curl)
    move = Vector((-centre.x, 0.02 - centre.y, 0)) * curl
    tilt = LEVEL + (TILTED - LEVEL) * curl

    def place(co):
        return turn @ (co - Vector((centre.x, centre.y, 0))) + Vector((centre.x, centre.y, 0)) + move

    lowest = min(screen_height(place(v.co), tilt) for v in whole.vertices)
    lift = (floor_line - lowest) * math.hypot(1, tilt) * ease(progress / 0.2)
    temporary = []
    for obj, mesh in pieces:
        for vertex in mesh.vertices:
            vertex.co = place(vertex.co) + Vector((0, 0, lift))
    for (obj, mesh), moved in zip(pieces, ribs):
        for vertex, much in zip(mesh.vertices, moved):
            vertex.co.z += (vertex.co.z - FLOOR) * 0.16 * breath * much
        copy = bpy.data.objects.new("curled", mesh)
        scene.collection.objects.link(copy)
        if obj in parts:
            outline(copy, 0.017)
        elif obj == "rib":
            outline(copy, 0.016)
        temporary.append(copy)
    return tilt, temporary


def curl_frames(name, count, progress_at, breath_at=lambda i: 0.0):
    if JUST_MOUTHS or not wanted(name):
        return
    for i in frames(name, count):
        tilt, temporary = curled(progress_at(i), breath_at(i))
        originals = [o for o in scene.objects if o.type in ("MESH", "CURVE") and o not in temporary and not o.hide_render]
        for obj in originals:
            obj.hide_render = True
        bpy.data.objects.remove(scene.camera)
        camera(scene, (1, 0, tilt))
        snap(scene, name, i)
        for obj in temporary:
            mesh = obj.data
            bpy.data.objects.remove(obj)
            bpy.data.meshes.remove(mesh)
        for obj in originals:
            obj.hide_render = False
        body.hide_render = False
        trunk.hide_render = True
    bpy.data.objects.remove(scene.camera)
    camera(scene, (1, 0, LEVEL))


apply(rig, stand)
bpy.context.view_layer.update()
floor_line = min(screen_height(body.matrix_world @ v.co, LEVEL)
                 for v in body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.vertices)
curl_frames("settle", 60, lambda i: (i + 1) / 60)
curl_frames("coiled", 24, lambda i: 1.0, lambda i: math.sin(i / 24 * math.tau))

path = f"{OUT}/frames.json"
data = json.load(open(path)) if os.path.exists(path) else {}
for name, points in hulls.items():
    data[name] = {"count": counts[name], "hull": points}
for name, spots in mouths.items():  # x and y of the mouth, then of a point ahead of it
    data[name]["mouth"] = spots
with open(path, "w") as file:
    json.dump(data, file)
print("DONE", {n: c for n, c in counts.items()})
