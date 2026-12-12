"""Headless Blender builder for The Long Night's stylized heroes, enemies and props.

Run:  blender -b -P tools/blender_build_characters.py -- <out_dir>
Each asset is built in a clean scene and exported as GLB. Object names matter:
Godot looks for nodes named Eye_L / Eye_R (blink), Glow (emissive pulse), ForkL / ForkR (sling bands).
"""
import bpy, bmesh, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else os.path.abspath('assets/characters')
os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------- helpers
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()

_mats = {}
def mat(name, color, rough=0.5, metal=0.0, sss=0.0, emit=None, strength=0.0, coat=0.0, sheen=0.0):
    key = name
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get('Principled BSDF')
    def setin(n, v):
        if n in b.inputs: b.inputs[n].default_value = v
    setin('Base Color', (*color, 1.0))
    setin('Roughness', rough)
    setin('Metallic', metal)
    setin('Subsurface Weight', sss)
    setin('Coat Weight', coat)
    setin('Sheen Weight', sheen)
    if emit:
        setin('Emission Color', (*emit, 1.0))
        setin('Emission Strength', strength)
    _mats[key] = m
    return m

def finish(o, m, smooth=True, subsurf=0):
    o.data.materials.clear()
    o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
    if subsurf:
        md = o.modifiers.new('sub', 'SUBSURF'); md.levels = subsurf; md.render_levels = subsurf
    return o

def sphere(name, loc, scale, m, segs=48, rings=32, subsurf=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1, location=loc)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    return finish(o, m, subsurf=subsurf)

def ico(name, loc, scale, m, sub=3, smooth=True):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1, location=loc)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    return finish(o, m, smooth=smooth)

def cone(name, loc, r1, r2, depth, m, rot=(0, 0, 0), verts=48):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name
    return finish(o, m)

def cyl(name, loc, r, depth, m, rot=(0, 0, 0), verts=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name
    return finish(o, m)

def torus(name, loc, major, minor, m, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=64, minor_segments=20, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    return finish(o, m)

def cube(name, loc, scale, m, bevel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    finish(o, m, smooth=False)
    if bevel:
        md = o.modifiers.new('bev', 'BEVEL'); md.width = bevel; md.segments = 3
        o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons))
    return o

def fluff(o, strength=0.04, size=0.12, kind='CLOUDS'):
    """Displace for fur / snow / beard look."""
    tex = bpy.data.textures.new(o.name + '_n', type=kind)
    if kind == 'CLOUDS':
        tex.noise_scale = size
    md = o.modifiers.new('fluff', 'DISPLACE'); md.texture = tex; md.strength = strength; md.mid_level = 0.5
    md.texture_coords = 'OBJECT'
    return o

def tube(name, pts, radius, m, res=12):
    """Curve tube through points, converted to mesh."""
    cd = bpy.data.curves.new(name, 'CURVE'); cd.dimensions = '3D'
    cd.bevel_depth = radius; cd.bevel_resolution = 4; cd.resolution_u = res
    sp = cd.splines.new('NURBS'); sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts): sp.points[i].co = (*p, 1.0)
    sp.use_endpoint_u = True; sp.order_u = min(4, len(pts))
    o = bpy.data.objects.new(name, cd); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.active_object
    return finish(o, m)

def eyes(z, y, spread, r, iris=(0.05, 0.08, 0.14), glow=None):
    white = mat('EyeWhite', (0.95, 0.95, 0.93), rough=0.15, coat=1.0)
    pupil = mat('Pupil_' + str(iris), iris, rough=0.1, coat=1.0) if not glow else mat('EyeGlow', glow, 0.3, emit=glow, strength=12)
    for side, sx in (('L', -1), ('R', 1)):
        e = sphere('Eye_' + side, (sx * spread, y, z), (r, r * 0.8, r), white, 32, 16)
        p = sphere('Pupil_' + side, (sx * spread, y - r * 0.72, z), (r * 0.55, r * 0.3, r * 0.6), pupil, 24, 12)
        p.parent = e; p.matrix_parent_inverse = e.matrix_world.inverted()

def export(name):
    root = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(root)
    for o in list(bpy.context.scene.objects):
        if o is not root and o.parent is None:
            o.parent = root
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + '.glb'), export_format='GLB', use_selection=True, export_apply=True,
                              export_yup=True)
    print('exported', name)

SKIN = (0.93, 0.66, 0.52)
WHITE_FUR = (0.92, 0.91, 0.88)
GOLD = (1.0, 0.74, 0.32)

# ---------------------------------------------------------------- heroes
def santa():
    reset()
    red = mat('SantaRed', (0.55, 0.02, 0.025), 0.62, sheen=0.6)
    fur = mat('Fur', WHITE_FUR, 0.95, sheen=1.0, sss=0.2)
    skin = mat('Skin', SKIN, 0.45, sss=0.35)
    leather = mat('Leather', (0.03, 0.025, 0.02), 0.32, coat=0.6)
    gold = mat('Gold', GOLD, 0.22, metal=1.0)
    sphere('Body', (0, 0, 0.5), (0.5, 0.47, 0.5), red)
    torus('Belt', (0, 0, 0.44), 0.47, 0.06, leather, scale=(1, 0.96, 1))
    cube('Buckle', (0, -0.52, 0.44), (0.17, 0.05, 0.13), gold, bevel=0.015)
    fluff(torus('HemFur', (0, 0, 0.13), 0.38, 0.08, fur), 0.035)
    fluff(cube('CoatFur', (0, -0.47, 0.62), (0.09, 0.1, 0.42), fur, bevel=0.04), 0.03)
    sphere('Head', (0, -0.02, 1.03), (0.29, 0.28, 0.29), skin)
    fluff(ico("Beard", (0, -0.17, 0.84), (0.3, 0.19, 0.22), fur, 4), 0.06, 0.09)
    fluff(sphere("Moustache", (0, -0.29, 0.99), (0.17, 0.06, 0.06), fur), 0.025)
    sphere('Nose', (0, -0.3, 1.04), (0.06, 0.055, 0.055), mat('NoseSkin', (0.95, 0.5, 0.42), 0.4, sss=0.4))
    for sx in (-1, 1): sphere('Cheek', (sx * 0.15, -0.23, 1.0), (0.07, 0.04, 0.05), mat('Blush', (0.95, 0.45, 0.4), 0.5, sss=0.5))
    eyes(1.12, -0.24, 0.1, 0.05)
    for sx in (-1, 1): fluff(sphere('Brow', (sx * 0.1, -0.25, 1.19), (0.075, 0.03, 0.025), fur), 0.01)
    hat = cone('Hat', (0, 0.06, 1.42), 0.3, 0.02, 0.55, red, rot=(math.radians(-18), 0, 0))
    fluff(torus('HatBrim', (0, 0.0, 1.22), 0.27, 0.065, fur), 0.03)
    fluff(sphere('Pompom', (0, 0.17, 1.66), (0.08, 0.08, 0.08), fur), 0.03)
    for sx in (-1, 1):
        sphere('Arm', (sx * 0.5, -0.02, 0.55), (0.13, 0.13, 0.2), red)
        fluff(torus('Cuff', (sx * 0.52, -0.02, 0.38), 0.1, 0.04, fur), 0.02)
        sphere('Mitt', (sx * 0.53, -0.04, 0.3), (0.1, 0.1, 0.09), leather)
        sphere('Boot', (sx * 0.2, -0.1, 0.06), (0.14, 0.18, 0.09), leather)
    export('santa')

def elf():
    reset()
    green = mat('ElfGreen', (0.04, 0.3, 0.1), 0.6, sheen=0.5)
    red = mat('ElfRed', (0.6, 0.04, 0.04), 0.55)
    skin = mat('Skin', SKIN, 0.45, sss=0.35)
    gold = mat('Gold', GOLD, 0.22, metal=1.0)
    hair = mat('Hair', (0.55, 0.28, 0.08), 0.7)
    sphere('Body', (0, 0, 0.38), (0.36, 0.34, 0.38), green)
    for i in range(8):
        a = i / 8 * math.tau
        cone('Collar', (math.sin(a) * 0.27, math.cos(a) * 0.27, 0.66), 0.09, 0.0, 0.18, red, rot=(math.cos(a) * 1.9, -math.sin(a) * 1.9, 0), verts=12)
    sphere('Head', (0, 0, 0.86), (0.27, 0.26, 0.27), skin)
    for sx in (-1, 1):
        cone('Ear', (sx * 0.31, 0.02, 0.9), 0.07, 0.0, 0.26, skin, rot=(0, sx * math.radians(70), 0))
        sphere('Arm', (sx * 0.36, 0, 0.42), (0.09, 0.09, 0.16), green)
        sphere('Hand', (sx * 0.38, -0.02, 0.27), (0.07, 0.07, 0.07), skin)
        sphere('Shoe', (sx * 0.14, -0.08, 0.05), (0.1, 0.17, 0.07), red)
        cone('ShoeTip', (sx * 0.14, -0.27, 0.09), 0.05, 0.0, 0.16, red, rot=(math.radians(-60), 0, 0), verts=16)
    sphere('Nose', (0, -0.26, 0.85), (0.045, 0.05, 0.045), mat('NoseSkin', (0.95, 0.55, 0.45), 0.4, sss=0.4))
    eyes(0.93, -0.21, 0.09, 0.055, iris=(0.08, 0.3, 0.12))
    sphere('Fringe', (0, -0.08, 1.04), (0.26, 0.2, 0.08), hair)
    cone('Hat', (0, 0.12, 1.3), 0.27, 0.01, 0.75, green, rot=(math.radians(-35), 0, 0))
    torus('HatBand', (0, 0.0, 1.03), 0.26, 0.04, red)
    sphere('Bell', (0, 0.36, 1.6), (0.06, 0.06, 0.06), gold)
    cube('Belt', (0, -0.33, 0.36), (0.24, 0.04, 0.06), mat('Leather', (0.05, 0.03, 0.02), 0.35), bevel=0.01)
    export('elf')

def reindeer():
    reset()
    fur = mat('DeerFur', (0.32, 0.17, 0.08), 0.85, sheen=0.8)
    belly = mat('DeerBelly', (0.78, 0.62, 0.45), 0.9, sheen=0.8)
    antler = mat('Antler', (0.78, 0.68, 0.52), 0.6)
    hoof = mat('Hoof', (0.07, 0.05, 0.04), 0.4)
    fluff(sphere('Body', (0, 0.05, 0.42), (0.38, 0.5, 0.36), fur), 0.015, 0.05)
    sphere('Belly', (0, -0.08, 0.36), (0.3, 0.36, 0.28), belly)
    sphere('Head', (0, -0.42, 0.82), (0.25, 0.26, 0.25), fur)
    sphere('Snout', (0, -0.62, 0.74), (0.15, 0.16, 0.12), belly)
    sphere('Glow', (0, -0.78, 0.77), (0.075, 0.07, 0.07), mat('RedNose', (1.0, 0.08, 0.05), 0.2, emit=(1.0, 0.08, 0.04), strength=6))
    eyes(0.92, -0.6, 0.11, 0.055, iris=(0.12, 0.06, 0.03))
    for sx in (-1, 1):
        cone('Ear', (sx * 0.24, -0.38, 0.98), 0.06, 0.0, 0.2, fur, rot=(0, sx * math.radians(75), 0), verts=16)
        main = [(sx * 0.1, -0.4, 1.02), (sx * 0.2, -0.38, 1.25), (sx * 0.3, -0.3, 1.45), (sx * 0.28, -0.2, 1.62)]
        tube('Antler', main, 0.028, antler)
        tube('AntlerTine', [(sx * 0.2, -0.38, 1.26), (sx * 0.17, -0.5, 1.4), (sx * 0.16, -0.52, 1.5)], 0.02, antler)
        tube('AntlerTine2', [(sx * 0.29, -0.31, 1.44), (sx * 0.42, -0.36, 1.55), (sx * 0.47, -0.35, 1.62)], 0.018, antler)
        for fy in (-0.25, 0.32):
            cyl('Leg', (sx * 0.2, fy, 0.12), 0.07, 0.24, fur)
            cyl('Hoof', (sx * 0.2, fy, 0.02), 0.075, 0.05, hoof)
    fluff(sphere('Tail', (0, 0.55, 0.55), (0.08, 0.08, 0.1), belly), 0.02)
    torus('Collar', (0, -0.3, 0.66), 0.2, 0.035, mat('CollarRed', (0.6, 0.04, 0.04), 0.5), rot=(math.radians(25), 0, 0))
    sphere('Bell', (0, -0.48, 0.58), (0.05, 0.05, 0.05), mat('Gold', GOLD, 0.22, metal=1.0))
    export('reindeer')

def gingerbread():
    reset()
    dough = mat('Gingerbread', (0.5, 0.25, 0.09), 0.82, sss=0.05)
    icing = mat('Icing', (0.98, 0.97, 0.95), 0.25, coat=0.6, sss=0.2)
    fluff(sphere('Body', (0, 0, 0.42), (0.3, 0.18, 0.32), dough), 0.012, 0.03, 'STUCCI')
    fluff(sphere('Head', (0, 0, 0.88), (0.25, 0.17, 0.25), dough), 0.012, 0.03, 'STUCCI')
    for sx in (-1, 1):
        fluff(sphere('Arm', (sx * 0.36, 0, 0.55), (0.18, 0.13, 0.11), dough), 0.01, 0.03, 'STUCCI')
        fluff(sphere('Leg', (sx * 0.16, 0, 0.1), (0.12, 0.13, 0.18), dough), 0.01, 0.03, 'STUCCI')
        tube('IcingWrist', [(sx * 0.47, -0.12, 0.62), (sx * 0.5, -0.13, 0.55), (sx * 0.47, -0.12, 0.48)], 0.012, icing)
        tube('IcingAnkle', [(sx * 0.08, -0.13, 0.02), (sx * 0.16, -0.14, -0.01), (sx * 0.24, -0.13, 0.02)], 0.012, icing)
    for i, col in enumerate([(0.85, 0.05, 0.08), (0.1, 0.6, 0.2), (0.85, 0.05, 0.08)]):
        sphere('Gumdrop', (0, -0.17, 0.55 - i * 0.13), (0.045, 0.03, 0.045), mat('Gum%d' % i, col, 0.15, coat=1.0, sss=0.5))
    tube('Smile', [(-0.09, -0.155, 0.83), (-0.04, -0.17, 0.79), (0.04, -0.17, 0.79), (0.09, -0.155, 0.83)], 0.012, icing)
    eyes(0.93, -0.14, 0.085, 0.045)
    export('gingerbread')

def snowman():
    reset()
    snow = mat('Snow', (0.93, 0.95, 0.98), 0.75, sss=0.6)
    coal = mat('Coal', (0.03, 0.03, 0.035), 0.55)
    fluff(sphere('Base', (0, 0, 0.38), (0.4, 0.4, 0.38), snow), 0.02, 0.15)
    fluff(sphere('Head', (0, 0, 0.92), (0.28, 0.28, 0.27), snow), 0.015, 0.15)
    cone('Carrot', (0, -0.38, 0.92), 0.05, 0.005, 0.26, mat('Carrot', (0.95, 0.38, 0.05), 0.55), rot=(math.radians(90), 0, 0), verts=16)
    eyes(1.0, -0.23, 0.1, 0.04, iris=(0.02, 0.02, 0.02))
    for i in range(5):
        a = (i - 2) * 0.22
        ico('CoalSmile', (math.sin(a) * 0.17, -0.24 + abs(a) * 0.04, 0.82 - math.cos(a * 1.3) * 0.02 + abs(a) * 0.06), (0.022,) * 3, coal, 1, False)
    for i in range(3): ico('CoalButton', (0, -0.38 + i * 0.02, 0.5 - i * 0.14), (0.035,) * 3, coal, 1, False)
    scarf = mat('Scarf', (0.7, 0.06, 0.1), 0.9, sheen=1.0)
    torus('Scarf', (0, 0, 0.7), 0.22, 0.06, scarf)
    tube('ScarfTail', [(0.12, -0.18, 0.7), (0.2, -0.24, 0.55), (0.24, -0.22, 0.4)], 0.05, scarf)
    hatm = mat('TopHat', (0.02, 0.02, 0.025), 0.4, sheen=0.6)
    cyl('HatBrim', (0, 0, 1.15), 0.26, 0.03, hatm, verts=48)
    cyl('Hat', (0, 0, 1.31), 0.17, 0.3, hatm, verts=48)
    cyl('HatBand', (0, 0, 1.19), 0.172, 0.05, mat('HatBand', (0.1, 0.35, 0.15), 0.5), verts=48)
    twig = mat('Twig', (0.22, 0.13, 0.06), 0.9)
    for sx in (-1, 1):
        tube('Arm', [(sx * 0.33, 0, 0.62), (sx * 0.5, 0, 0.72), (sx * 0.68, 0, 0.88)], 0.018, twig)
        tube('Finger', [(sx * 0.6, 0, 0.8), (sx * 0.7, -0.03, 0.78)], 0.012, twig)
    export('snowman')

# ---------------------------------------------------------------- enemies
def shade():
    """Perchta's minion: a hooded shadow with frost-lit eyes."""
    reset()
    cloak = mat('Cloak', (0.025, 0.03, 0.05), 0.85, sheen=0.4)
    ice = mat('Frost', (0.6, 0.85, 1.0), 0.08, coat=1.0, emit=(0.35, 0.7, 1.0), strength=0.6)
    c = cone('Cloak', (0, 0, 0.45), 0.42, 0.18, 0.9, cloak, verts=64)
    fluff(c, 0.06, 0.18)
    sphere('Hood', (0, 0.02, 0.98), (0.27, 0.27, 0.3), cloak)
    sphere('Void', (0, -0.14, 0.95), (0.19, 0.16, 0.21), mat('Void', (0.0, 0.0, 0.0), 1.0))
    for side, sx in (('L', -1), ('R', 1)):
        sphere('Eye_' + side, (sx * 0.075, -0.28, 0.98), (0.045, 0.02, 0.03), mat('EyeGlow', (0.4, 0.85, 1.0), 0.3, emit=(0.4, 0.85, 1.0), strength=14))
        sphere('Hand', (sx * 0.34, -0.12, 0.5), (0.07, 0.07, 0.09), mat('Pale', (0.55, 0.6, 0.7), 0.4, sss=0.3))
        for k in range(3):
            cone('Shard', (sx * (0.22 + k * 0.05), 0.05, 1.1 - k * 0.06), 0.035, 0.0, 0.22 - k * 0.04, ice, rot=(0, sx * math.radians(35 + k * 15), 0), verts=6)
    sphere('Glow', (0, -0.2, 0.62), (0.06, 0.04, 0.06), mat('Heart', (0.4, 0.85, 1.0), 0.3, emit=(0.3, 0.75, 1.0), strength=8))
    export('shade')

def vcolor_mat(name, rough=0.8, emit=None, strength=0.0):
    """Material whose base colour comes from the mesh's vertex colours (exported as COLOR_0)."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    ca = nt.nodes.new('ShaderNodeVertexColor'); ca.layer_name = 'Col'
    nt.links.new(ca.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = rough
    return m

def rock_paint(o, dark=(0.07, 0.08, 0.1), light=(0.28, 0.3, 0.34), snow=(0.9, 0.93, 0.98), snow_up=0.55, seed=0):
    """Vertex-paint rock tones with noise and snow on up-facing areas."""
    from mathutils import noise
    me = o.data
    if 'Col' not in me.color_attributes:
        me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER')
    col = me.color_attributes['Col']
    mw = o.matrix_world
    for poly in me.polygons:
        nz = (mw.to_3x3() @ poly.normal).normalized().z
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            w = mw @ v
            n = noise.noise(w * 3.0 + Vector((seed, 0, 0))) * 0.5 + 0.5
            c = [dark[i] + (light[i] - dark[i]) * n for i in range(3)]
            sn = max(0.0, min(1.0, (nz - snow_up) * 4.0 + noise.noise(w * 6.0) * 0.6))
            c = [c[i] * (1 - sn) + snow[i] * sn for i in range(3)]
            col.data[li].color = (*c, 1.0)

def rocky(name, loc, scale, strength=0.12, size=0.35, sub=3, seed=0):
    o = ico(name, loc, scale, None, sub, False)
    o.data.materials.clear()
    tex = bpy.data.textures.new(name + '_vor', type='VORONOI')
    tex.noise_scale = 0.55; tex.distance_metric = 'DISTANCE'
    md = o.modifiers.new('chunks', 'DISPLACE'); md.texture = tex; md.strength = strength * 2.6; md.mid_level = 0.6
    fluff(o, strength * 0.6, size)
    bpy.context.view_layer.objects.active = o
    for md in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    rock_paint(o, seed=seed)
    o.data.materials.append(bpy.data.materials.get('GolemRockV') or vcolor_mat('GolemRockV', 0.85))
    return o

def crystal_cluster(base, normal_tilt, m, count=5, size=0.35, seed=1):
    import random
    r = random.Random(seed)
    for i in range(count):
        h = size * r.uniform(0.6, 1.3)
        rot = (normal_tilt[0] + r.uniform(-0.45, 0.45), normal_tilt[1] + r.uniform(-0.45, 0.45), r.uniform(0, 6.28))
        off = Vector((r.uniform(-0.08, 0.08), r.uniform(-0.08, 0.08), 0))
        cone('Crystal', Vector(base) + off, h * 0.22, 0.0, h, m, rot=rot, verts=6)

def frost_golem():
    """Hulking golem of frozen rock: gorilla stance, crystal growths, glowing core in a chest crack."""
    reset()
    ice = mat('GolemIce', (0.55, 0.8, 0.97), 0.06, coat=1.0, sss=0.5, emit=(0.25, 0.6, 1.0), strength=0.8)
    core = mat('Core', (0.3, 0.8, 1.0), 0.2, emit=(0.35, 0.8, 1.0), strength=14)
    rocky('Body', (0, 0.05, 0.78), (0.62, 0.5, 0.52), 0.12, 0.4, seed=1)
    rocky('Belly', (0, -0.12, 0.5), (0.42, 0.36, 0.34), 0.08, 0.3, seed=2)
    rocky('Head', (0, -0.3, 1.12), (0.24, 0.22, 0.2), 0.05, 0.25, seed=3)
    rocky('Brow', (0, -0.42, 1.19), (0.22, 0.08, 0.06), 0.03, 0.2, seed=4)
    for side, sx in (('L', -1), ('R', 1)):
        rocky('Shoulder', (sx * 0.62, 0.0, 1.02), (0.3, 0.28, 0.27), 0.08, 0.3, seed=5 + sx)
        rocky('UpperArm', (sx * 0.78, -0.08, 0.7), (0.17, 0.17, 0.28), 0.05, 0.25, seed=7 + sx)
        rocky('Forearm', (sx * 0.82, -0.2, 0.38), (0.2, 0.2, 0.26), 0.06, 0.25, seed=9 + sx)
        rocky('Fist', (sx * 0.82, -0.26, 0.12), (0.24, 0.24, 0.16), 0.07, 0.25, seed=11 + sx)
        rocky('Leg', (sx * 0.3, 0.05, 0.18), (0.2, 0.22, 0.2), 0.05, 0.25, seed=13 + sx)
        crystal_cluster((sx * 0.72, 0.08, 1.24), (0.0, sx * 0.6), ice, 5, 0.5, seed=20 + sx)
        crystal_cluster((sx * 0.85, -0.25, 0.3), (0.0, sx * 1.2), ice, 3, 0.18, seed=30 + sx)
        sphere('Eye_' + side, (sx * 0.085, -0.5, 1.12), (0.04, 0.02, 0.026), mat('EyeGlow', (0.4, 0.85, 1.0), 0.3, emit=(0.4, 0.85, 1.0), strength=18))
    crystal_cluster((0.0, 0.42, 1.2), (-0.6, 0.0), ice, 8, 0.7, seed=40)
    crystal_cluster((0.28, 0.5, 0.88), (-1.1, 0.3), ice, 4, 0.42, seed=41)
    crystal_cluster((-0.3, 0.5, 0.92), (-1.1, -0.3), ice, 4, 0.42, seed=42)
    # chest crack with the glowing core inside
    sphere('Glow', (0, -0.47, 0.74), (0.06, 0.04, 0.09), core)
    for k, (dx, dz, rz) in enumerate(((0.0, 0.9, 0.2), (0.06, 0.55, -0.5), (-0.07, 0.6, 0.6))):
        cube('Vein', (dx, -0.5, dz), (0.012, 0.02, 0.12), core, rot=(0, rz, 0))
    export('frost_golem')

def perchta():
    """Boss: Perchta, the gaunt winter witch from the cutscenes. Hooded tattered cloak, glowing eyes,
    bony fingers and a gnarled crook staff with the stolen Solstice Star caught in it."""
    reset()
    import random
    rnd = random.Random(7)
    cloak = mat('Cloak', (0.1, 0.1, 0.115), 0.92, sheen=0.25)
    inner = mat('CloakInner', (0.05, 0.05, 0.07), 0.95)
    skin = mat('WitchSkin', (0.55, 0.56, 0.6), 0.55, sss=0.15)
    wood = mat('Gnarl', (0.17, 0.12, 0.09), 0.8)
    frost = mat('Rime', (0.82, 0.9, 1.0), 0.35, coat=0.6, emit=(0.35, 0.6, 1.0), strength=0.6)
    glow = mat('EyeGlow', (0.55, 0.9, 1.0), 0.3, emit=(0.55, 0.9, 1.0), strength=30)
    # cloak body: tall, narrow shoulders, flared tattered hem
    body = cone('Cloak', (0, 0, 1.25), 0.95, 0.28, 2.5, cloak, verts=128)
    bm = bmesh.new(); bm.from_mesh(body.data)
    for v in bm.verts:
        if v.co.z < -1.0:  # hem: ragged strips
            a = math.atan2(v.co.y, v.co.x)
            v.co.z -= (0.5 + 0.5 * math.sin(a * 11.0)) * 0.22 + rnd.random() * 0.08
        r = math.hypot(v.co.x, v.co.y)
        if r > 0.01:  # vertical folds
            a = math.atan2(v.co.y, v.co.x)
            f = 1.0 + 0.06 * math.sin(a * 9.0 + v.co.z * 1.5)
            v.co.x *= f; v.co.y *= f
    bm.to_mesh(body.data); bm.free()
    fluff(body, 0.05, 0.35)
    # rags hanging from the hem and sleeves
    for i in range(16):
        a = i / 16 * math.tau + rnd.random() * 0.2
        r = 0.9
        cube('Rag', (math.cos(a) * r, math.sin(a) * r, 0.05 - rnd.random() * 0.1), (0.09, 0.012, 0.22 + rnd.random() * 0.12), cloak,
             rot=(rnd.uniform(-0.2, 0.2), 0, a + math.pi / 2))
    # shoulders + mantle of rime
    sphere('Shoulders', (0, 0, 2.5), (0.42, 0.3, 0.22), cloak)
    fluff(torus('Rime', (0, 0, 2.55), 0.36, 0.09, frost, scale=(1, 0.8, 1)), 0.04, 0.1)
    # hood: deep cowl, open front, shadowed inside
    hood = sphere('Hood', (0, 0.02, 2.98), (0.3, 0.34, 0.44), cloak, 48, 32)
    bm = bmesh.new(); bm.from_mesh(hood.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().y < -0.35 and -0.75 < f.calc_center_median().z < 0.42 and abs(f.calc_center_median().x) < 0.62], context='FACES')
    for v in bm.verts:
        if v.co.z > 0.22: v.co.y += (v.co.z - 0.22) * 1.2; v.co.z += (v.co.z - 0.22) * 0.9  # tall peak folds back
        if v.co.y < -0.2 and v.co.z > 0.1: v.co.y -= 0.05  # brim overhangs the face
    bm.to_mesh(hood.data); bm.free()
    md = hood.modifiers.new('solid', 'SOLIDIFY'); md.thickness = 0.03
    sphere('HoodShadow', (0, 0.13, 2.95), (0.25, 0.2, 0.34), inner)
    # gaunt face deep in the hood, glowing eyes
    sphere('Face', (0, -0.01, 2.86), (0.115, 0.11, 0.17), skin)
    for side, sx in (('L', -1), ('R', 1)):
        sphere('Socket', (sx * 0.05, -0.115, 2.93), (0.035, 0.02, 0.024), inner)
        sphere('Eye_' + side, (sx * 0.05, -0.128, 2.93), (0.02, 0.008, 0.012), glow)
    cone('Nose', (0, -0.135, 2.85), 0.022, 0.0, 0.09, skin, rot=(-1.9, 0, 0), verts=8)
    # long sleeves and bony hands
    for side, sx in (('L', -1), ('R', 1)):
        hand = (sx * 0.72, -0.42, 1.9) if sx > 0 else (sx * 0.62, -0.3, 1.55)
        tube('Sleeve', [(sx * 0.36, 0, 2.45), (sx * 0.58, -0.12, 2.2), hand], 0.11, cloak)
        cone('Cuff', hand, 0.16, 0.09, 0.22, cloak, rot=(0.9, sx * 0.4, 0), verts=24)
        sphere('Palm', (hand[0], hand[1] - 0.05, hand[2] - 0.05), (0.05, 0.035, 0.06), skin)
        for k in range(4):
            off = (k - 1.5) * 0.022
            tube('Finger', [(hand[0] + off, hand[1] - 0.07, hand[2] - 0.07), (hand[0] + off * 1.4, hand[1] - 0.14, hand[2] - 0.12),
                            (hand[0] + off * 1.6, hand[1] - 0.17, hand[2] - 0.2)], 0.009, skin, res=6)
    # gnarled crook staff in the right hand, star caught in the hook
    sx, sy = 0.74, -0.5
    pts = [(sx + 0.02, sy, 0.0), (sx - 0.03, sy, 0.9), (sx + 0.03, sy, 1.9), (sx - 0.02, sy, 2.9), (sx + 0.08, sy, 3.35),
           (sx + 0.3, sy, 3.5), (sx + 0.45, sy, 3.3), (sx + 0.38, sy, 3.1)]
    staff = tube('Staff', pts, 0.045, wood, res=24)
    fluff(staff, 0.02, 0.05)
    for z in (1.2, 2.3, 3.0):
        cone('Knot', (sx, sy, z), 0.06, 0.02, 0.12, wood, rot=(0, 1.2, rnd.random() * 3), verts=8)
    star_pos = (sx + 0.25, sy, 3.2)
    star = ico('Glow', star_pos, (0.14,) * 3, mat('StolenStar', (1.0, 0.8, 0.4), 0.2, emit=(1.0, 0.75, 0.35), strength=25), 1, False)
    for i in range(12):
        v = star.data.vertices[i].co
        cone('Ray', (star_pos[0] + v.x * 0.14 * 1.6, star_pos[1] + v.y * 0.14 * 1.6, star_pos[2] + v.z * 0.14 * 1.6), 0.028, 0.0, 0.2,
             star.data.materials[0], rot=Vector(v).to_track_quat('Z', 'Y').to_euler(), verts=6)
    for i in range(3):  # frost chains binding the star
        a = i * 2.1
        torus('Bind', star_pos, 0.17, 0.008, frost, rot=(a, 0.6 * i, 0))
    export('perchta')

# ---------------------------------------------------------------- props
def slingshot():
    reset()
    wood = mat('SlingWood', (0.27, 0.16, 0.08), 0.75)
    rope = mat('Rope', (0.62, 0.5, 0.32), 0.95, sheen=0.5)
    iron = mat('Iron', (0.2, 0.2, 0.22), 0.45, metal=1.0)
    fluff(tube('Trunk', [(0, 0, 0), (0.02, 0, 0.8), (0, 0, 1.6)], 0.17, wood), 0.03, 0.08, 'STUCCI')
    for sx in (-1, 1):
        fluff(tube('Fork', [(0, 0, 1.5), (sx * 0.35, 0, 2.1), (sx * 0.55, 0, 2.9), (sx * 0.58, 0, 3.3)], 0.12, wood), 0.025, 0.08, 'STUCCI')
        for k in range(5):
            torus('Wrap', (sx * 0.555, 0, 2.85 + k * 0.06), 0.125, 0.025, rope, rot=(0, sx * 0.05, 0))
        cyl('Cap', (sx * 0.58, 0, 3.32), 0.13, 0.08, iron)
        e = bpy.data.objects.new('ForkL' if sx < 0 else 'ForkR', None); e.location = (sx * 0.58, 0, 3.15)
        bpy.context.collection.objects.link(e)
    for k in range(6):
        torus('BaseWrap', (0, 0, 1.4 + k * 0.05), 0.18, 0.025, rope)
    stone = mat('BaseStone', (0.32, 0.31, 0.3), 0.85)
    for i in range(7):
        a = i / 7 * math.tau
        ico('BaseRock', (math.cos(a) * 0.38, math.sin(a) * 0.38, 0.05), (0.22, 0.18, 0.14), stone, 2, False)
    export('slingshot')

def beacon():
    reset()
    stone = mat('BeaconStone', (0.36, 0.35, 0.33), 0.85)
    iron = mat('Iron', (0.12, 0.12, 0.13), 0.5, metal=1.0)
    for i in range(4):
        cube('Tier', (0, 0, 0.3 + i * 0.6), (1.6 - i * 0.25, 1.6 - i * 0.25, 0.6), stone, bevel=0.06)
    cyl('Pillar', (0, 0, 3.0), 0.3, 1.2, stone, verts=16)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=0.75, location=(0, 0, 4.0))
    bowl = bpy.context.active_object; bowl.name = 'Brazier'; bowl.scale = (1, 1, 0.55)
    bm = bmesh.new(); bm.from_mesh(bowl.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > 0.05], context='VERTS'); bm.to_mesh(bowl.data); bm.free()
    md = bowl.modifiers.new('solid', 'SOLIDIFY'); md.thickness = 0.06
    finish(bowl, iron)
    for i in range(4):
        a = i / 4 * math.tau + math.pi / 4
        tube('Strut', [(math.cos(a) * 0.3, math.sin(a) * 0.3, 3.5), (math.cos(a) * 0.6, math.sin(a) * 0.6, 3.75), (math.cos(a) * 0.78, math.sin(a) * 0.78, 4.05)], 0.04, iron)
    e = bpy.data.objects.new('FireAnchor', None); e.location = (0, 0, 4.05); bpy.context.collection.objects.link(e)
    export('beacon')

def solstice_star():
    reset()
    m = mat('Star', (1.0, 0.82, 0.45), 0.15, emit=(1.0, 0.78, 0.4), strength=30)
    core = ico('Glow', (0, 0, 0), (0.3,) * 3, m, 2)
    for i in range(14):
        a = i / 14 * math.tau
        cone('Ray', (math.cos(a) * 0.45, 0, math.sin(a) * 0.45), 0.07, 0.0, 0.5 if i % 2 == 0 else 0.3, m, rot=(0, -a + math.pi / 2, 0), verts=8)
    export('solstice_star')

_ONLY = [n for n in os.environ.get('BUILD_ONLY', '').split(',') if n]
for fn in (santa, elf, reindeer, gingerbread, snowman, shade, frost_golem, perchta, slingshot, beacon, solstice_star):
    if _ONLY and fn.__name__ not in _ONLY: continue
    try:
        fn()
    except Exception as ex:
        import traceback; traceback.print_exc(); print('FAILED', fn.__name__)
print('ALL DONE')
