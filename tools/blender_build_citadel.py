"""Perchta's Ice Citadel: a backdrop set piece for the final level.
blender -b --factory-startup -P tools/blender_build_citadel.py -- <out_dir>
Exports citadel.glb (about 60 m wide and 55 m tall; origin at the centre of its base, front facing -Y in Blender = +Z in Godot)."""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, noise

out_dir = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
R = random.Random(7)

def mat(name, col, rough=0.3, metal=0.0, emit=None, strength=0.0, alpha=1.0, coat=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*col, 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if coat and 'Coat Weight' in b.inputs: b.inputs['Coat Weight'].default_value = coat
    if emit:
        b.inputs['Emission Color'].default_value = (*emit, 1)
        b.inputs['Emission Strength'].default_value = strength
    return m

ICE = mat('CitadelIce', (0.2, 0.32, 0.5), 0.08, metal=0.1, coat=1.0, emit=(0.1, 0.25, 0.65), strength=0.25)
ICE_DARK = mat('CitadelIceDark', (0.12, 0.2, 0.34), 0.25, emit=(0.05, 0.12, 0.35), strength=0.2)
ROCK = mat('CitadelRock', (0.08, 0.09, 0.12), 0.85)
GLOW = mat('CitadelGlow', (0.4, 0.7, 1.0), 0.3, emit=(0.35, 0.65, 1.0), strength=3.5)
VIOLET = mat('CitadelViolet', (0.7, 0.4, 1.0), 0.3, emit=(0.65, 0.35, 1.0), strength=7.0)

def link(o, m):
    o.data.materials.clear(); o.data.materials.append(m)
    return o

def spire(x, y, base_r, height, m=ICE, sides=6, twist=0.0, lean=(0.0, 0.0), tip=0.0):
    """Tapered faceted crystal column with a pointed cap."""
    bm = bmesh.new()
    rings = 5
    verts_rings = []
    for k in range(rings + 1):
        t = k / rings
        z = height * t * 0.82
        r = base_r * (1.0 - 0.45 * t)
        ring = []
        for i in range(sides):
            a = i / sides * math.tau + twist * t
            ring.append(bm.verts.new((x + math.cos(a) * r + lean[0] * z, y + math.sin(a) * r + lean[1] * z, z)))
        verts_rings.append(ring)
    for k in range(rings):
        a, b = verts_rings[k], verts_rings[k + 1]
        for i in range(sides):
            bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
    top = bm.verts.new((x + lean[0] * height, y + lean[1] * height, height + tip))
    last = verts_rings[-1]
    for i in range(sides):
        bm.faces.new((last[i], last[(i + 1) % sides], top))
    bm.faces.new(list(reversed(verts_rings[0])))
    me = bpy.data.meshes.new('Spire'); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new('Spire', me); bpy.context.collection.objects.link(o)
    return link(o, m)

def box(name, loc, size, m, rot=0.0):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o = bpy.context.active_object; o.name = name
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2); o.rotation_euler.z = rot
    return link(o, m)

def rock_base(loc, scale, seed):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=loc)
    o = bpy.context.active_object; o.name = 'Crag'; o.scale = scale
    tex = bpy.data.textures.new('crag%d' % seed, type='VORONOI'); tex.noise_scale = 0.5
    md = o.modifiers.new('d', 'DISPLACE'); md.texture = tex; md.strength = 0.35; md.mid_level = 0.6
    return link(o, ROCK)

def windows_on(x, y, r, h0, h1, count, m=GLOW):
    for i in range(count):
        a = -math.pi / 2 + R.uniform(-0.9, 0.9)   # facing the player (-Y)
        z = R.uniform(h0, h1)
        rr = r * (1.0 - 0.45 * (z / max(h1 * 1.25, 0.01))) + 0.05
        box('Window', (x + math.cos(a) * rr, y + math.sin(a) * rr, z), (0.35, 0.25, 0.9), m, rot=a + math.pi / 2)

# crag the citadel stands on
rock_base((0, 4, -3), (34, 16, 7), 1)
rock_base((-22, 8, -2), (14, 10, 6), 2)
rock_base((23, 7, -2), (13, 10, 6), 3)

# central keep: the tallest spire, wrapped by four shoulders, with a hollow crown for the Star
spire(0, 6, 5.5, 46, ICE, 6, twist=0.25, tip=6)
for sx in (-1, 1):
    spire(sx * 5.5, 4, 3.6, 30, ICE, 6, twist=-0.2 * sx, lean=(sx * 0.04, 0), tip=3)
    spire(sx * 3.2, 9.5, 3.0, 36, ICE_DARK, 5, twist=0.3, lean=(sx * 0.02, 0.01), tip=4)
windows_on(0, 6, 5.5, 8, 34, 14)
# star cradle: a glowing violet ring near the crown where the Star was kept
bpy.ops.mesh.primitive_torus_add(major_radius=3.4, minor_radius=0.25, location=(0, 4.8, 38), rotation=(math.radians(80), 0, 0))
link(bpy.context.active_object, VIOLET)

# outer towers
for x, y, r, h in ((-17, 6, 3.2, 26), (17, 6, 3.2, 27), (-27, 10, 2.6, 19), (27, 10, 2.4, 18), (-10, 14, 2.4, 22), (11, 15, 2.2, 21)):
    spire(x, y, r, h, ICE if abs(x) < 20 else ICE_DARK, 6, twist=R.uniform(-0.3, 0.3), lean=(R.uniform(-0.03, 0.03), 0), tip=2.5)
    windows_on(x, y, r, 5, h * 0.7, 4)

# curtain walls between towers, with crenellations and ice teeth
for (x0, x1, y) in ((-27, -17, 8), (-17, -6, 5), (6, 17, 5), (17, 27, 8)):
    L = x1 - x0
    box('Wall', ((x0 + x1) / 2, y, 5), (L, 2.4, 10), ICE_DARK)
    n = int(L / 2.2)
    for i in range(n):
        box('Merlon', (x0 + (i + 0.5) * L / n, y - 0.2, 10.7), (1.2, 2.6, 1.4), ICE)
    for i in range(int(L / 3)):
        spire(x0 + R.uniform(0.5, L - 0.5), y - 1.3, 0.35, R.uniform(1.5, 3.2), ICE, 4)
    for i in range(int(L / 4)):
        box('Slit', (x0 + (i + 0.5) * L / max(int(L / 4), 1), y - 1.22, R.uniform(4, 8)), (0.35, 0.1, 1.6), GLOW)

# gate in the middle of the front with a glowing portcullis
box('GateFrameL', (-3.2, 2.5, 6), (1.6, 3.0, 12), ICE)
box('GateFrameR', (3.2, 2.5, 6), (1.6, 3.0, 12), ICE)
box('GateLintel', (0, 2.5, 12.5), (8.0, 3.0, 2.0), ICE)
box('GateGlow', (0, 3.4, 5.5), (4.8, 0.2, 11), mat('GateGlow', (0.3, 0.5, 1.0), 0.4, emit=(0.25, 0.5, 1.0), strength=2.5))
for i in range(6):
    box('Bar', (-2.0 + i * 0.8, 2.9, 5.5), (0.18, 0.18, 11), ICE)

# icicle fringe and scattered crystal outcrops around the crag
for i in range(60):
    a = R.uniform(-math.pi * 0.95, -math.pi * 0.05)
    rr = R.uniform(22, 38)
    x, y = math.cos(a) * rr, 8 + math.sin(a) * rr * 0.5
    if abs(x) < 14: x += math.copysign(14, x if x else 1)
    spire(x, y, R.uniform(0.4, 1.4), R.uniform(2, 8), ICE if i % 3 else ICE_DARK, R.choice((4, 5, 6)),
          lean=(R.uniform(-0.15, 0.15), R.uniform(-0.15, 0.05)), tip=R.uniform(0.3, 1.2))

# keep faces flat-shaded (crystal look) and merge per material to keep draw calls low
bpy.ops.object.select_all(action='SELECT')
for o in bpy.context.selected_objects:
    bpy.context.view_layer.objects.active = o
    for md in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
bpy.ops.object.join()
o = bpy.context.active_object; o.name = 'Citadel'
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
for p in o.data.polygons: p.use_smooth = False
os.makedirs(out_dir, exist_ok=True)
path = os.path.join(out_dir, 'citadel.glb')
bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_apply=True)
print('exported citadel', len(o.data.polygons), 'faces')
