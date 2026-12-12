"""Decimate heavy Poly Haven scans to game budgets. blender -b -P tools/blender_decimate.py -- <in.gltf> <out.glb> <target_tris>"""
import bpy, sys
a = sys.argv[sys.argv.index('--') + 1:]
src, dst, target = a[0], a[1], int(a[2])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
total = sum(len(o.data.polygons) for o in meshes)
print('source polys', total)
ratio = min(1.0, target / max(total, 1))
for o in meshes:
    if ratio < 1.0:
        m = o.modifiers.new('dec', 'DECIMATE'); m.ratio = ratio; m.use_collapse_triangulate = True
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', use_selection=True, export_apply=True, export_image_format='JPEG', export_jpeg_quality=88)
print('ratio', ratio, 'exported', dst)
