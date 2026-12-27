"""Rebuild Lab 13 furniture with Blender 4.3: blender -b -P art/build_lab.py"""
import bpy
import math
from mathutils import Matrix, Vector
from pathlib import Path
from math import sin, cos, pi

bpy.ops.wm.read_factory_settings(use_empty=True)
mats = {}
def material(name, color, metal, rough):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.metallic = metal
    m.roughness = rough
    mats[name] = m
material('Hide', (.12, .056, .039), 0, .48)
material('Binding', (.038, .017, .011), 0, .43)
material('Harness', (.29, .094, .03), 0, .5)
material('Nickel', (.44, .44, .37), .72, .35)
material('Enamel', (.52,.55,.42), .29, .49)
material('Cast', (.053,.07,.07), .53, .5)
material('Brass', (.42,.24,.085), .68, .39)
material('Pad', (.59,.49,.30), 0, .58)

def finish(mat, bevel=0, segments=2):
    obj = bpy.context.object
    obj.data.materials.append(mats[mat])
    if bevel:
        b = obj.modifiers.new('Edges','BEVEL')
        b.width, b.segments = bevel, segments
        b.harden_normals = True
        obj.modifiers.new('Faces','WEIGHTED_NORMAL')
    return obj

def block(x,y,z,w,d,h,mat,bevel=.004,angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    obj = bpy.context.object
    obj.data.transform(Matrix.Diagonal((w,d,h,1)))
    obj.rotation_euler.x = angle
    return finish(mat,bevel,5 if bevel>.019 else 2)

def rod(a,b,r,mat='Nickel',sides=16):
    direction = Vector(b)-Vector(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides,radius=r,depth=direction.length,location=(Vector(a)+Vector(b))*.5)
    obj = finish(mat, min(r*.15,.004))
    obj.rotation_euler = direction.to_track_quat('Z','Y').to_euler()
    return obj

def pipe(pts,r,mat='Nickel',closed=False):
    data = bpy.data.curves.new('Piping','CURVE')
    data.dimensions = '3D'
    data.resolution_u = 4
    data.bevel_depth = r
    data.bevel_resolution = 2
    data.use_fill_caps = True
    b = data.splines.new('BEZIER')
    b.bezier_points.add(len(pts)-1)
    for pt, co in zip(b.bezier_points,pts):
        pt.co = co
        pt.handle_left_type = pt.handle_right_type = 'AUTO'
    b.use_cyclic_u=closed
    obj = bpy.data.objects.new('Piping', data)
    data.materials.append(mats[mat])
    bpy.context.collection.objects.link(obj)

# Pedestal, reclining frame and handle.
rod((0,0,.49),(0,0,.61),.18,'Cast',48)
rod((0,0,.54),(0,0,.56),.19,'Nickel',48)
block(0,0,.631,.677,.748,.073,'Enamel',.025)
block(0,0,.724,.713,.778,.157,'Hide',.069)
block(0,.388,1.103,.624,.134,.808,'Hide',.057,-.144)
block(0,.471,1.113,.556,.046,.73,'Enamel',.02,-.144)
for z in [.705,.76]:
    pts = []
    for x,y in [(1,1),(-1,1),(-1,-1),(1,-1)]:
        corners=[(.284*x,.381*y,z),(.342*x,.36*y,z),(.351*x,.319*y,z)]
        pts.extend(corners[::-1] if x*y>0 else corners)
    pipe(pts,.004,'Binding',True)
for i in range(7):
    z=.852+.091*i
    block(0,.307+.145*(z-1.11),z,.552,.062,.105,'Hide',.029,-.144)
for s in [-1,1]:
    pipe([(.23*s,.36,.63),(.24*s,.452,.86),(.235*s,.52,1.33),(.21*s,.536,1.43)],.024,'Nickel')
    rod((.095*s,.51,1.4),(.095*s,.54,1.711),.016)
    rod((.095*s,.493,1.38),(.095*s,.526,1.51),.027,'Cast')
    rod((.30*s,.318,.706),(.397*s,.318,.706),.067,'Nickel',32)
    rod((.397*s,.318,.706),(.406*s,.318,.706),.026,'Brass')
    # Tubular arm support, wrist band and buckle.
    x=.432*s
    pipe([(.27*s,.21,.617),(x,.21,.64),(x,.21,.945),(x,.15,.977),(x,-.27,.977),(x,-.307,.946),(x,-.307,.674),(.27*s,-.30,.612)],.021,'Enamel')
    block(x,-.06,.998,.142,.66,.035,'Nickel',.012)
    block(x,-.06,1.045,.159,.637,.086,'Hide',.037)
    for y in [-.239,.124]:
        block(x,y,1.054,.182,.084,.144,'Harness',.025)
        block(x,y,1.127,.086,.084,.008,'Binding',.003)
        for dy in [-.038,.038]:
            rod((x-.033,y+dy,1.135),(x+.033,y+dy,1.135),.005,'Brass')
        for dx in [-.033,.033]:
            rod((x+dx,y-.038,1.135),(x+dx,y+.038,1.135),.005,'Brass')
        rod((x,y,1.139),(x+.033,y,1.139),.003,'Brass')
        rod((x+.087*s,y,1.047),(x+.097*s,y,1.047),.012,'Brass')
    # Shin pads and individual ribbed footrests.
    x=.196*s
    rod((x,-.26,.622),(x,-.502,.192),.027,'Nickel')
    block(x,-.446,.456,.275,.104,.291,'Hide',.043,-.48)
    block(x,-.465,.487,.299,.127,.066,'Harness',.01,-.48)
    block(x,-.575,.21,.306,.279,.033,'Cast',.012,.094)
    for j in range(9):
        block(x,-.689+.028*j,.215+.00265*j,.266,.009,.012,'Nickel',.003,.094)
    for z in [.89,1.36]:
        rod((.235*s,.508+.145*(z-1.1),z),(.235*s,.548+.145*(z-1.1),z),.014,'Brass')
block(0,.46,1.65,.413,.094,.234,'Nickel',.036)
block(0,.396,1.65,.422,.146,.236,'Pad',.062)
block(0,.383,1.65,.078,.152,.246,'Harness',.028)
rod((.25,0,.628),(.51,-.034,.594),.011)
rod((.49,-.034,.594),(.554,-.04,.59),.022,'Binding')
def export(name):
    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.join()
    obj=bpy.context.object
    obj.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    out=Path(__file__).resolve().parents[1]/'lab_assets'/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB', export_yup=True)
    bpy.ops.object.delete()

export('treatment_chair')

material('Bakelite', (.027,.019,.016), .14,.33)
material('Olive', (.094,.153,.127), .36,.36)
material('Tape', (.124,.047,.021), .14,.47)
material('Rubber', (.011,.011,.011), .01,.68)
material('Scale', (.69,.644,.468), .18,.36)
material('Saline', (.13,.268,.214), .24,.19)
# The player can spin each reel independently of the transport.
def spindle(x,z,r,start,end,mat):
    return rod((x,-start,z),(x,-end,z),r,mat,48 if r>.045 else 20)

spindle(0,0,.209,-.033,-.027,'Cast')
spindle(0,0,.179,-.027,.023,'Tape')
for j in range(10):
    spindle(0,0,.057+.012*j,.023+j*.0001,.023+(j+1)*.0001,'Rubber' if j%2 else 'Tape')
# Machine six actual cutouts through the spool flange.
bpy.ops.mesh.primitive_cylinder_add(vertices=72,radius=.214,depth=.009,location=(0,-.031,0),rotation=(pi/2,0,0))
rim = finish('Nickel')
for i in range(6):
    a=2*pi*i/6
    bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=.049,depth=.04,location=(.132*cos(a),-.031,.132*sin(a)),rotation=(pi/2,0,0))
    cut=bpy.context.object
    mod=rim.modifiers.new('Cut','BOOLEAN')
    mod.operation='DIFFERENCE'
    mod.object=cut
    bpy.context.view_layer.objects.active=rim
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cut,do_unlink=True)
b=rim.modifiers.new('Rounded','BEVEL')
b.width=.0018
b.segments=2
rim.modifiers.new('Normals','WEIGHTED_NORMAL')
spindle(0,0,.066,.032,.041,'Cast')
spindle(0,0,.044,.04,.056,'Brass')
spindle(0,0,.028,.054,.072,'Bakelite')
for j in range(3):
    a=2*pi*j/3
    spindle(.055*cos(a),.055*sin(a),.006,.04,.045,'Nickel')
    bar=block(.102*cos(a),-.036,.102*sin(a),.078,.003,.009,'Cast',.001)
    bar.rotation_euler.y=-a
export('tape_reel')

# Lacquered case, mechanical keys, recessed lower transport and scale.
block(0,0,0,1.24,.54,.72,'Bakelite',.038)
block(0,-.267,0,1.189,.048,.678,'Nickel',.021)
block(0,-.285,0,1.16,.031,.645,'Olive',.015)
block(0,-.303,-.227,.646,.025,.129,'Cast',.01)
for j in range(1,6):
    block(.087*j-.22,-.329,-.23,.077,.066,.093,'Scale',.009)
    block(.087*j-.22,-.363,-.229,.029,.002,.006,'Bakelite',.001)
for s in [-1,1]:
    for j in range(15):
        a=(-.82+j/14*1.64)*pi
        tick=block(.401*s+.082*sin(a),-.302,-.224+.082*cos(a),.003,.003,.017 if j%2==0 else .009,'Scale',.001)
        tick.rotation_euler.y=a
    for j in range(16):
        block(s*.62,.155-j*.021,.105,.006,.012,.191,'Rubber',.002)
    for j in range(21):
        block(s*.52,-.303,-.151+j*.018,.047,.004,.007,'Rubber',.001)
    block(s*.37,.02,.387,.057,.086,.057,'Nickel',.009)
    spindle(s*.26,-.127,.026,.304,.354,'Brass')
    spindle(s*.26,-.127,.014,.353,.36,'Cast')
    rod((s*.26,-.335,-.148),(s*.342,-.335,-.087),.005,'Tape')
    for j in range(11):
        block(.066*j-.33,.253*s,.36,.034,.008,.003,'Rubber',.001)
pipe([(-.37,.02,.399),(-.32,.02,.443),(0,.02,.446),(.32,.02,.443),(.37,.02,.399)],.019,'Bakelite')
block(0,-.308,.213,.086,.021,.132,'Cast',.009)
block(0,-.322,.217,.071,.009,.097,'Scale',.003)
for i in range(6):
    block(0,-.328,.183+.012*i,.023 if i%2 else .041,.002,.003,'Rubber',.001)
export('recorder_body')

# Drip stand with a suspended glass bottle and a trailing rubber line.
rod((0,0,.12),(0,0,1.12),.026,'Enamel')
rod((0,0,1.05),(0,0,2.025),.014,'Nickel')
rod((0,0,1.02),(0,0,1.135),.034,'Cast')
rod((0,0,1.09),(0,-.078,1.09),.009,'Nickel')
spindle(0,1.09,.026,.064,.08,'Bakelite')
for i in range(4):
    a=i*pi/2
    x,y=.27*cos(a),.27*sin(a)
    rod((0,0,.135),(x,y,.088),.018,'Enamel')
    rod((x,y,.09),(x,y,.047),.012,'Cast')
    rod((x-.016,y,.045),(x+.016,y,.045),.045,'Rubber')
    rod((x-.019,y,.045),(x+.019,y,.045),.022,'Nickel')
for s in [-1,1]:
    pipe([(0,0,2),(.186*s,0,2),(.208*s,0,1.949),(.176*s,0,1.952)],.009,'Nickel')
x=.194
for s in [-1,1]:
    rod((x,0,1.955),(x+.066*s,0,1.88),.003,'Nickel')
    rod((x+.066*s,0,1.88),(x+.066*s,0,1.684),.003,'Nickel')
for z,h,r,mat in [(1.674,.205,.065,'Saline'),(1.694,.083,.066,'Pad'),(1.874,.016,.069,'Cast'),(1.672,.015,.069,'Cast'),(1.644,.034,.033,'Saline'),(1.626,.022,.035,'Nickel'),(1.58,.052,.013,'Pad')]:
    rod((x,0,z),(x,0,z+h),r,mat,32)
for i in range(4):
    block(x,-.067,1.71+i*.015,.058,.001,.004,'Cast',0)
pipe([(x,0,1.59),(.235,.012,1.19),(.17,.04,.89),(-.074,.042,.977),(-.025,-.03,1.108),(.076,.03,.77),(.03,.121,.46)],.005,'Rubber')
export('iv_stand')
