#!/usr/bin/env python3
"""Model the holo stand of the figures and bake its light (scripts/view/figures).

Usage: python3 tools/make_figure_stand.py [hero|enemy] [samples]      (default: both, 160)

Needs Blender as a Python package (pip install bpy). Writes to assets/figures:
  stand_<kind>.glb        two meshes on one texture sheet: "Foot", which never moves, and "Turn",
                          the lens with the jaws and the frame, which swings in it
  stand_<kind>_metal.png  the lit surface, without any colour of its own
  stand_<kind>_masks.png  red: light of the ring, the lens and the slot, on all parts it falls
                          on; green: how much a part takes the colour of the figure
The light is baked as seen by the player, for both sides of the stand. Units are those of
the board, Z is up here and the figure looks towards -Y.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy  # first: it brings bmesh and mathutils
import bmesh
import numpy as np
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parent.parent / "assets" / "figures"
SHEET = 1024
R = 0.80
DECK = 0.185
# The frame leans back; its foot stands in the slot between the jaws.
LEAN = math.radians(18)
FOOT = Vector((0.0, 0.03, DECK - 0.03))
# Outline of the frame, from the middle of its foot: half of it, upwards.
FRAME = [(0.47, 0.0), (0.755, 0.31), (0.755, 1.52), (0.60, 1.675)]
BAR = 0.055
# The jaw in front of the picture, and the middle between it and the one behind.
JAW = (-0.170, -0.096)
MIDDLE = 0.045


def material(name: str, color, metal: float, rough: float, glow: float = 0.0, shine: float = 0.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Emission Color"].default_value = (1, 1, 1, 1)
    b.inputs["Emission Strength"].default_value = 0.0
    b.inputs["Specular IOR Level"].default_value = shine
    m["glow"] = glow
    if metal > 0.5:
        # Turned metal: fine rings and a little wear in the polish.
        nodes, links = m.node_tree.nodes, m.node_tree.links
        where = nodes.new("ShaderNodeNewGeometry")
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 14
        noise.inputs["Detail"].default_value = 8
        links.new(where.outputs["Position"], noise.inputs["Vector"])
        span = nodes.new("ShaderNodeMapRange")
        span.inputs["To Min"].default_value = rough - 0.10
        span.inputs["To Max"].default_value = rough + 0.16
        links.new(noise.outputs[0], span.inputs["Value"])
        links.new(span.outputs[0], b.inputs["Roughness"])
    return m


class Parts:
    """Collects the pieces of one stand."""

    def __init__(self) -> None:
        self.objects = []

    def add(self, bm, mat, bevel: float = 0.0, steps: int = 2, place=None):
        mesh = bpy.data.meshes.new("part")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(mat)
        ob = bpy.data.objects.new("part", mesh)
        bpy.context.collection.objects.link(ob)
        if place is not None:
            ob.matrix_world = place
        if bevel > 0:
            mod = ob.modifiers.new("bevel", "BEVEL")
            mod.width = bevel
            mod.segments = steps
            mod.limit_method = "ANGLE"
            mod.angle_limit = math.radians(35)
        self.objects.append(ob)
        return ob

    def lathe(self, profile, mat, sides: int = 96):
        bm = bmesh.new()
        rings = []
        for r, z in profile:
            rings.append([bm.verts.new((r * math.cos(a), r * math.sin(a), z))
                          for a in (math.tau * i / sides for i in range(sides))])
        for low, high in zip(rings, rings[1:]):
            for i in range(sides):
                bm.faces.new((low[i], low[(i + 1) % sides], high[(i + 1) % sides], high[i]))
        ob = self.add(bm, mat)
        for face in ob.data.polygons:
            face.use_smooth = True
        ob.modifiers.new("split", "EDGE_SPLIT").split_angle = math.radians(28)
        return ob

    def disc(self, r: float, z: float, mat, sides: int = 96):
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((r * math.cos(a), r * math.sin(a), z))
                      for a in (math.tau * i / sides for i in range(sides))])
        return self.add(bm, mat)

    def prism(self, points, low: float, high: float, mat, bevel: float = 0.0, place=None):
        """A flat outline in X/Y, from `low` to `high`."""
        bm = bmesh.new()
        a = [bm.verts.new((x, y, low)) for x, y in points]
        b = [bm.verts.new((x, y, high)) for x, y in points]
        bm.faces.new(a)
        bm.faces.new(b)
        for i in range(len(points)):
            j = (i + 1) % len(points)
            bm.faces.new((a[i], a[j], b[j], b[i]))
        return self.add(bm, mat, bevel, place=place)

    def arc(self, inner: float, outer: float, start: float, end: float, low: float, high: float, mat, bevel=0.0, steps=8):
        turn = [start + (end - start) * i / steps for i in range(steps + 1)]
        points = [(outer * math.cos(a), outer * math.sin(a)) for a in turn]
        points += [(inner * math.cos(a), inner * math.sin(a)) for a in reversed(turn)]
        return self.prism(points, low, high, mat, bevel)


def on_card() -> Matrix:
    """X to the right, Y up along the frame, Z out of the picture."""
    turn = Matrix(((1, 0, 0), (0, math.sin(LEAN), -math.cos(LEAN)), (0, math.cos(LEAN), math.sin(LEAN))))
    return Matrix.Translation(FOOT) @ turn.to_4x4()


def outline(inset: float) -> list:
    """The frame outline, `inset` further in on every side."""
    points = [Vector((x, y)) for x, y in FRAME] + [Vector((-x, y)) for x, y in reversed(FRAME)]
    result = []
    for i, p in enumerate(points):
        a = (p - points[i - 1]).normalized()
        b = (points[(i + 1) % len(points)] - p).normalized()
        na, nb = Vector((-a.y, a.x)), Vector((-b.y, b.x))
        mid = (na + nb).normalized()
        result.append(p + mid * inset / mid.dot(na))
    return result


def ring_of(parts: Parts, outer: float, inner: float, low: float, high: float, mat, bevel: float):
    bm = bmesh.new()
    loops = [[bm.verts.new((p.x, p.y, z)) for p in outline(inset)]
             for inset, z in ((outer, low), (outer, high), (inner, high), (inner, low))]
    for a, b in zip(loops, loops[1:] + loops[:1]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    return parts.add(bm, mat, bevel, place=on_card())


def build(kind: str) -> list:
    enemy = kind == "enemy"
    steel = material("steel", (0.23, 0.25, 0.29) if not enemy else (0.13, 0.11, 0.12), 1.0, 0.30)
    dark = material("dark", (0.035, 0.04, 0.05), 1.0, 0.42)
    bright = material("bright", (0.62, 0.65, 0.70) if not enemy else (0.36, 0.33, 0.34), 1.0, 0.24)
    paint = material("paint", (0.86, 0.86, 0.86), 0.35, 0.30)
    lamp = material("lamp", (0.05, 0.05, 0.05), 0.0, 0.5, 1.0, 0.1)
    lens = material("lens", (0.02, 0.022, 0.03), 0.0, 0.35, 0.035, 0.06)
    glass = material("glass", (0.10, 0.10, 0.11), 0.0, 0.4, 0.22, 0.1)
    p = Parts()
    # The foot: a dark sole, a groove, the body with its painted band and the deck.
    p.lathe([(R - 0.03, 0.0), (R, 0.012), (R, 0.042), (R - 0.016, 0.056), (R - 0.045, 0.056)], steel)
    p.lathe([(R - 0.045, 0.056), (R - 0.055, 0.060), (R - 0.055, 0.076), (R - 0.045, 0.080)], dark)
    p.lathe([(R - 0.045, 0.080), (R - 0.022, 0.080), (R - 0.016, 0.086), (R - 0.016, 0.104), (R - 0.022, 0.110)], paint)
    p.lathe([(R - 0.022, 0.110), (R - 0.022, 0.150), (R - 0.050, DECK - 0.006), (R - 0.062, DECK), (0.635, DECK),
             (0.627, DECK - 0.008), (0.627, DECK - 0.045)], steel)
    p.lathe([(0.627, DECK - 0.045), (0.525, DECK - 0.045)], dark)
    p.lathe([(0.525, DECK - 0.045), (0.525, DECK + 0.004), (0.518, DECK + 0.012), (0.492, DECK + 0.012), (0.484, DECK + 0.004),
             (0.484, DECK - 0.03)], bright)
    p.lathe([(0.484, DECK - 0.03), (0.40, DECK - 0.036), (0.0, DECK - 0.036)], lens)
    # Rings and spokes in the lens, like a projector looked into.
    for r in (0.43, 0.33, 0.23):
        p.lathe([(r + 0.007, DECK - 0.037), (r + 0.005, DECK - 0.029), (r - 0.005, DECK - 0.029), (r - 0.007, DECK - 0.037)], glass)
    for i in range(24):
        a = math.tau * (i + 0.5) / 24
        p.arc(0.35, 0.41, a - 0.012, a + 0.012, DECK - 0.037, DECK - 0.031, glass, steps=1)
    # The light itself: segments for heroes, teeth for villains.
    if enemy:
        for i in range(28):
            a = math.tau * i / 28
            w = math.tau / 28 * 0.40
            points = [(r * math.cos(a + t), r * math.sin(a + t)) for r, t in ((0.542, -w), (0.542, w), (0.617, 0.0))]
            p.prism(points, DECK - 0.046, DECK - 0.012, lamp, 0.004)
    else:
        for i in range(12):
            a = math.tau * i / 12
            p.arc(0.548, 0.606, a + 0.045, a + math.tau / 12 - 0.045, DECK - 0.046, DECK - 0.014, lamp, 0.006, 6)
    # Bolts, seams and plates on the deck.
    count = 16 if not enemy else 12
    for i in range(count):
        a = math.tau * (i + 0.5) / count
        c = Vector((0.685 * math.cos(a), 0.685 * math.sin(a)))
        if i % 2 == 0:
            six = [(c.x + 0.019 * math.cos(math.tau * k / 6), c.y + 0.019 * math.sin(math.tau * k / 6)) for k in range(6)]
            p.prism(six, DECK - 0.002, DECK + 0.011, bright, 0.003)
        else:
            p.arc(0.660, 0.712, a - 0.085, a + 0.085, DECK - 0.002, DECK + 0.007, dark if not enemy else steel, 0.004, 5)
    # Cooling ribs around the body, or blades that point outwards.
    ribs = 48 if not enemy else 20
    for i in range(ribs):
        a = math.tau * i / ribs
        turn = Matrix.Rotation(a, 4, "Z")
        if enemy:
            blade = [(R - 0.03, -0.045), (R + 0.045, 0.0), (R - 0.03, 0.045)]
            p.prism(blade, 0.112, 0.146, steel, 0.004, turn)
        else:
            p.prism([(R - 0.03, -0.017), (R - 0.012, -0.017), (R - 0.012, 0.017), (R - 0.03, 0.017)], 0.116, 0.146, dark, 0.003, turn)
    # The jaws that hold the frame, each with a slot of light before the picture.
    for side in (-1, 1):
        y0, y1 = JAW
        wide = 0.40
        body = [(-wide, y0 + 0.03), (-wide + 0.05, y0), (wide - 0.05, y0), (wide, y0 + 0.03), (wide, y1), (-wide, y1)]
        plate = [(-0.30, y0 - 0.006), (0.30, y0 - 0.006), (0.30, y0 + 0.02), (-0.30, y0 + 0.02)]
        slot = [(-0.40, y1 + 0.002), (0.40, y1 + 0.002), (0.40, y1 + 0.026), (-0.40, y1 + 0.026)]
        for points, low, high, mat, bevel in ((body, -0.05, 0.055, steel, 0.012), (plate, 0.004, 0.030, paint, 0.005),
                                              (slot, -0.03, 0.036, lamp, 0.004)):
            # The same behind the picture, measured from the middle of the frame.
            p.prism([(x, y if side < 0 else 2 * MIDDLE - y) for x, y in points], DECK + low, DECK + high, mat, bevel)
    for side in (-1, 1):
        # A cheek at each end goes up along the slanted corner of the frame.
        cheek = [(0.385, -0.02), (0.50, -0.055), (0.655, 0.115), (0.735, 0.255), (0.700, 0.275), (0.52, 0.10), (0.385, 0.05)]
        points = [(side * x, y) for x, y in cheek]
        p.prism(points, -0.105, 0.105, steel, 0.012, on_card())
        c = (side * 0.565, 0.048)
        six = [(c[0] + 0.022 * math.cos(math.tau * k / 6), c[1] + 0.022 * math.sin(math.tau * k / 6)) for k in range(6)]
        p.prism(six, 0.10, 0.118, bright, 0.003, on_card())
        p.prism(six, -0.118, -0.10, bright, 0.003, on_card())
    # The frame: steel, with a painted rail let into both of its faces.
    ring_of(p, 0.0, BAR, -0.052, 0.052, steel, 0.010)
    ring_of(p, 0.016, 0.034, 0.048, 0.060, paint, 0.003)
    ring_of(p, 0.016, 0.034, -0.060, -0.048, paint, 0.003)
    return p.objects


def join(objects: list):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # Nothing is seen of the sole.
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -0.9 and f.calc_center_median().z < 0.1], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.002, area_weight=0.6)
    bpy.ops.uv.pack_islands(margin=0.002)
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def split(ob) -> list:
    """What turns inside the ring of light, and what stays: decided piece by piece."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    seen, still = set(), set()
    for first in bm.verts:
        if first.index in seen:
            continue
        piece, todo = [], [first]
        seen.add(first.index)
        while todo:
            v = todo.pop()
            piece.append(v)
            for edge in v.link_edges:
                other = edge.other_vert(v)
                if other.index not in seen:
                    seen.add(other.index)
                    todo.append(other)
        if min(v.co.xy.length for v in piece) > 0.5245 and max(v.co.z for v in piece) < DECK + 0.02:
            still.update(f.index for v in piece for f in v.link_faces)
    bm.free()
    parts = []
    for name, keep in (("Foot", True), ("Turn", False)):
        part = ob.copy()
        part.data = ob.data.copy()
        part.name = part.data.name = name
        bpy.context.collection.objects.link(part)
        bm = bmesh.new()
        bm.from_mesh(part.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.index in still) != keep], context="FACES")
        bm.to_mesh(part.data)
        bm.free()
        parts.append(part)
    return parts


def area(at, size, energy: float, color) -> None:
    light = bpy.data.lights.new("soft", "AREA")
    light.shape = "RECTANGLE"
    light.size, light.size_y = size
    light.energy = energy
    light.color = color
    ob = bpy.data.objects.new("soft", light)
    ob.location = at
    ob.rotation_euler = (Vector((0, 0, 0.6)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(ob)


def bake(ob, kind: str) -> np.ndarray:
    sheet = bpy.data.images.new("bake", SHEET, SHEET, float_buffer=True)
    for slot in ob.material_slots:
        nodes = slot.material.node_tree.nodes
        target = nodes.get("Bake") or nodes.new("ShaderNodeTexImage")
        target.name = "Bake"
        target.image = sheet
        nodes.active = target
    options = bpy.context.scene.render.bake
    options.margin = 6
    options.view_from = "ACTIVE_CAMERA"
    options.normal_space = "OBJECT"
    bpy.ops.object.bake(type=kind)
    pixels = np.empty(SHEET * SHEET * 4, dtype=np.float32)
    sheet.pixels.foreach_get(pixels)
    bpy.data.images.remove(sheet)
    return pixels.reshape(SHEET, SHEET, 4)[::-1, :, :3].copy()


def emission(ob, strength) -> None:
    for slot in ob.material_slots:
        node = slot.material.node_tree.nodes["Principled BSDF"]
        node.inputs["Emission Strength"].default_value = strength(slot.material)


def save(name: str, pixels: np.ndarray) -> None:
    from PIL import Image
    Image.fromarray((np.clip(pixels, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / name, optimize=True)


def make(kind: str, samples: int) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.max_bounces = 5
    scene.cycles.sample_clamp_indirect = 4
    ob = join(build(kind))
    ob.name = "Stand"
    # The picture fills the frame in the game; here a dark board keeps the light from behind out.
    Parts().prism([tuple(v) for v in outline(0.03)], -0.02, 0.02, material("board", (0.03, 0.03, 0.035), 0.0, 0.8), place=on_card())
    eye = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    eye.location = (0, -16, 14)
    eye.rotation_euler = (Vector((0, 0, 0.6)) - eye.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(eye)
    scene.camera = eye
    # A studio: a dim blue room, a warm window on the left, a cool strip from the right and
    # behind, and a low one that draws the front edge of the foot.
    world = bpy.data.worlds.new("room")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.42, 0.60, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.42
    scene.world = world
    area((-4.0, -1.0, 5.5), (2.6, 2.6), 520, (1.0, 0.95, 0.88))
    area((4.5, 3.0, 3.5), (1.0, 4.0), 420, (0.70, 0.86, 1.0))
    area((0.8, 5.0, 5.0), (4.0, 0.8), 380, (0.85, 0.93, 1.0))
    area((-0.5, -6.0, 1.3), (5.0, 0.5), 130, (0.80, 0.90, 1.0))
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    metal = bake(ob, "COMBINED")
    # What looks back, and the half behind the frame, is seen when the figure is turned round:
    # it gets the light of a studio that has turned too.
    scene.cycles.samples = 4
    normal = bake(ob, "NORMAL") * 2.0 - 1.0
    behind = normal[:, :, 1:2] + 2.0 * np.maximum(normal[:, :, 2:3], 0.0) * bake(ob, "POSITION")[:, :, 1:2]
    scene.cycles.samples = samples
    away = np.clip(behind / 0.36 + 0.5, 0, 1)
    for other in scene.objects:
        if other.type in ("LIGHT", "CAMERA"):
            other.matrix_world = Matrix.Rotation(math.pi, 4, "Z") @ other.matrix_world
    metal = metal * (1 - away) + bake(ob, "COMBINED") * away
    # Now only the lamps of the stand itself.
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    for other in scene.objects:
        if other.type == "LIGHT":
            other.hide_render = True
    emission(ob, lambda m: m["glow"] * 2.2)
    glow = bake(ob, "COMBINED").mean(axis=2)
    emission(ob, lambda m: 1.0 if m.name.startswith("paint") else 0.14 if m.name.startswith("steel") else 0.0)
    scene.cycles.samples = 4
    colored = bake(ob, "EMIT").mean(axis=2)
    save(f"stand_{kind}_metal.png", np.where(metal <= 0.0031308, metal * 12.92, 1.055 * np.maximum(metal, 1e-6) ** (1 / 2.4) - 0.055))
    save(f"stand_{kind}_masks.png", np.dstack([np.sqrt(np.clip(glow, 0, 1)), colored, np.zeros_like(glow)]))
    for slot in ob.material_slots:
        slot.material.node_tree.nodes.remove(slot.material.node_tree.nodes["Bake"])
    ob.data.materials.clear()
    ob.data.materials.append(bpy.data.materials.new("Stand"))
    for face in ob.data.polygons:
        face.material_index = 0
    parts = split(ob)
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"stand_{kind}.glb"), use_selection=True, export_apply=True)
    print("STAND", kind, [len(part.data.polygons) for part in parts], "faces", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    chosen = [a for a in sys.argv[1:] if a in ("hero", "enemy")] or ["hero", "enemy"]
    amount = next((int(a) for a in sys.argv[1:] if a.isdigit()), 160)
    for one in chosen:
        make(one, amount)
