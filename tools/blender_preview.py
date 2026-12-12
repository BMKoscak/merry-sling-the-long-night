"""Render a contact sheet of GLBs: blender -b -P tools/blender_preview.py -- out.png a.glb b.glb ..."""
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index('--') + 1:]
out, files = a[0], a[1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
x = 0.0
for f in files:
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    new = [o for o in bpy.context.scene.objects if o not in before]
    roots = [o for o in new if o.parent is None]
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in new if o.type == 'MESH' for c in o.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    h = max(mx.z - mn.z, 0.01); s = 2.0 / h
    for r in roots:
        r.scale = r.scale * s
        r.location = (x - (mn.x + mx.x) / 2 * s, -(mn.y + mx.y) / 2 * s, -mn.z * s)
    x += 2.6
sc = bpy.context.scene
sc.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE_NEXT'
sc.render.resolution_x = 380 * len(files); sc.render.resolution_y = 480
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.25, 0.3, 0.4, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.8
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.6 * len(files) * 1.0
cam.location = ((x - 2.6) / 2, -12, 1.1); cam.rotation_euler = (math.radians(90), 0, 0)
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sun.data.energy = 4; sun.rotation_euler = (math.radians(50), 0, math.radians(-30)); sc.collection.objects.link(sun)
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print('rendered', out)
