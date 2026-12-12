"""Render the game icon: Santa beneath the Solstice Star on a night-blue disc.
blender -b --factory-startup -P tools/blender_make_icon.py -- <out.png>"""
import bpy, sys, os, math
from mathutils import Vector

out = sys.argv[sys.argv.index('--') + 1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def imp(name, loc, scale, rotz=0.0):
    before = set(sc.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(root, 'assets', 'characters', name + '.glb'))
    for o in sc.objects:
        if o not in before and o.parent is None:
            o.location = loc; o.scale = (scale,) * 3; o.rotation_euler.z = rotz

imp('santa', (-0.1, 0, -1.55), 1.55, math.radians(-18))
imp('solstice_star', (0.85, 0.3, 1.05), 0.6)

# backdrop disc with a radial night gradient
bpy.ops.mesh.primitive_circle_add(vertices=96, radius=2.0, fill_type='NGON', location=(0, 1.5, 0), rotation=(math.radians(90), 0, 0))
disc = bpy.context.active_object
m = bpy.data.materials.new('Night'); m.use_nodes = True
nt = m.node_tree; nt.nodes.clear()
o = nt.nodes.new('ShaderNodeOutputMaterial'); em = nt.nodes.new('ShaderNodeEmission')
grad = nt.nodes.new('ShaderNodeTexGradient'); grad.gradient_type = 'SPHERICAL'
tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping')
mp.inputs['Scale'].default_value = (0.5, 0.5, 0.5)
ramp = nt.nodes.new('ShaderNodeValToRGB')
ramp.color_ramp.elements[0].color = (0.01, 0.015, 0.05, 1)
ramp.color_ramp.elements[1].color = (0.12, 0.2, 0.45, 1)
nt.links.new(tc.outputs['Object'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], grad.inputs['Vector'])
nt.links.new(grad.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], em.inputs['Color'])
nt.links.new(em.outputs['Emission'], o.inputs['Surface'])
disc.data.materials.append(m)
# ring
bpy.ops.mesh.primitive_torus_add(major_radius=1.97, minor_radius=0.06, location=(0, 1.45, 0), rotation=(math.radians(90), 0, 0))
ring = bpy.context.active_object
gm = bpy.data.materials.new('Gold'); gm.use_nodes = True
b = next(n for n in gm.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
b.inputs['Base Color'].default_value = (1.0, 0.72, 0.3, 1); b.inputs['Metallic'].default_value = 1.0; b.inputs['Roughness'].default_value = 0.25
ring.data.materials.append(gm)

for name, loc, e, col in (('Key', (-2.5, -4, 3), 900, (1, 0.9, 0.8)), ('Rim', (2.5, 2, 2.5), 700, (0.5, 0.7, 1.0)), ('Star', (0.55, -0.4, 1.2), 250, (1, 0.75, 0.4))):
    l = bpy.data.objects.new(name, bpy.data.lights.new(name, 'AREA')); sc.collection.objects.link(l)
    l.location = loc; l.data.energy = e; l.data.color = col; l.data.size = 2
    l.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()

cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam)
cam.location = (0, -9, 0.1); cam.rotation_euler = (math.radians(90), 0, 0)
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 4.2
sc.camera = cam
sc.render.resolution_x = sc.render.resolution_y = 512
sc.render.film_transparent = True
try:
    sc.render.engine = 'BLENDER_EEVEE_NEXT'
except TypeError:
    sc.render.engine = 'BLENDER_EEVEE'
sc.view_settings.view_transform = 'AgX' if 'AgX' in [i.identifier for i in bpy.types.ColorManagedViewSettings.bl_rna.properties['view_transform'].enum_items] else 'Filmic'
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND').inputs[1].default_value = 0.3
sc.view_settings.exposure = -0.8
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print('icon saved', out)
