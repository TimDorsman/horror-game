"""Run in Blender with Ninth Floor.blend open in background mode."""
import bpy, os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
scene = bpy.context.scene
objects = list(scene.objects)
parts = []
def box(x,y,z,w,d,h,angle=0):
    parts.append(((x,z,-y),(w,h,d),angle))

# A continuous walking surface spans the tile joints and door thresholds.
box(0,11,-.1,14,26,.2)
box(0,11,3.21,14,26,.22)
box(-.45,6.06,.38,1.02,.52,.76,.4)
box(0,22.94,.39,1.58,.23,.78)
for o in objects:
    name = o.name.split('.')[0]
    # Open the landing to the residential wing without changing the source render.
    if name in {'Concrete steps','Spindle','Banister','Condemned','Post'} or (
            name == 'Masonry' and abs(o.location.x+5.4)<.01):
        bpy.data.objects.remove(o,do_unlink=True)
        continue
    if name == 'Haze' or o.type not in {'MESH','CURVE'}:
        bpy.data.objects.remove(o,do_unlink=True)
        continue
    if (name=='Masonry' and o.location.z<1 and o.location.z>.5) or name in {'Door jamb','Parapet','Frost','Mailbox'} or name.startswith('Flat '):
        x,y,z = o.location
        w,d,h = [max(p[i] for p in o.bound_box)-min(p[i] for p in o.bound_box) for i in range(3)]
        if name=='Masonry': h,z=3.1,1.55
        box(x,y,z,w,d,h,o.rotation_euler.z)
    if name=='Riser':
        x,y,z=o.data.splines[0].points[0].co[:3]
        box(x,y,1.5,.112,.112,3)
with open(os.path.join(root,'collision.tscn'),'w') as f:
    print('[gd_scene format=3]',file=f)

    for i,(_,size,_) in enumerate(parts):
        print(f'\n[sub_resource type="BoxShape3D" id="Box{i}"]\nsize = Vector3{size}',file=f)
    print('\n[node name="Architecture" type="StaticBody3D"]',file=f)
    for i,(pos,_,a) in enumerate(parts):
        print(f'\n[node name="Solid{i}" type="CollisionShape3D" parent="."]\nposition = Vector3{pos}\nrotation = Vector3(0, {a}, 0)\nshape = SubResource("Box{i}")',file=f)
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = next(iter(scene.objects))
bpy.ops.object.convert(target='MESH')
bpy.ops.object.join()
bpy.context.object.name='Ninth Floor'
for m in bpy.context.object.data.materials:
    bs=m.node_tree.nodes.get('Principled BSDF')
    for socket in bs.inputs:
        for link in list(socket.links): m.node_tree.links.remove(link)
bpy.ops.export_scene.gltf(filepath=os.path.join(root,'ninth_floor.glb'),export_yup=True)

