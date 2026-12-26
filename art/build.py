"""Generate the Ninth Floor in Blender 4.5: blender -b -P build.py"""
import bpy as b, math, os, random, sys
from mathutils import Vector
from math import pi, sin, cos
random.seed(91)
r=random.uniform
pick=random.choice
root=os.path.dirname(os.path.abspath(__file__))
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
def group(name):
    global col
    col=b.data.collections.new(name)
    sc.collection.children.link(col)
def obj(name,data,p):
    o=b.data.objects.new(name,data)
    col.objects.link(o)
    o.location=p
    return o
def rgb(h):
    return tuple((v/255)**2.2 for v in bytes.fromhex(h))+(1,)
def mat(name,h,rough=.7,metal=0,emit=0,texture=None,scale=3,bump=.015,stretch=(1,1,1),wet=False):
    m=b.data.materials.new(name)
    m.diffuse_color=rgb(h)
    m.use_nodes=True
    t=m.node_tree
    def node(typ,x,y):
        n=t.nodes.new('ShaderNode'+typ)
        n.location=(x,y)
        return n
    link=t.links.new
    bs=t.nodes.get('Principled BSDF')
    def inp(key,val):
        bs.inputs[key].default_value=val
    inp('Base Color',rgb(h))
    inp('Metallic',metal)
    inp('Roughness',rough)
    if emit:
        inp('Emission Color',rgb(h))
        inp('Emission Strength',emit)
    if texture:
        pos=node('NewGeometry',-1400,0)
        mult=node('VectorMath',-1200,0)
        mult.operation='MULTIPLY'
        mult.inputs[1].default_value=stretch
        link(pos.outputs['Position'],mult.inputs[0])
        def noise(s,y,vector):
            n=node('TexNoise',-970,y)
            link(vector,n.inputs[0])
            for k,v in [('Scale',s),('Detail',8),('Roughness',.73)]:
                n.inputs[k].default_value=v
            return n.outputs[0]
        val=noise(scale,150,mult.outputs[0])
        fine=noise(65,-300,pos.outputs['Position'])
        def ramp(v,colors,x,y):
            n=node('ValToRGB',x,y)
            a=n.color_ramp.elements
            a.remove(a[1])
            for i,(pt,color) in enumerate(colors):
                e=a.new(pt) if i else a[0]
                e.position=pt
                e.color=rgb(color)
            link(v,n.inputs[0])
            return n.outputs[0]
        link(ramp(val,texture,-640,350),bs.inputs['Base Color'])
        last=None
        for i,(v,d) in enumerate([(fine,.002),(ramp(val,[(.412,'101010'),(.425,'dddddd'),(.68,'ffffff')],-640,-50),bump)]):
            n=node('Bump',-610+i*230,-355)
            n.inputs['Distance'].default_value=d
            n.inputs['Strength'].default_value=.55
            link(v,n.inputs['Height'])
            if last: link(last,n.inputs['Normal'])
            last=n.outputs[0]
        link(last,bs.inputs['Normal'])
        if wet:
            link(ramp(noise(.96,-670,pos.outputs['Position']),[(.46,'bdbdbd'),(.51,'484848')],-650,-690),bs.inputs['Roughness'])
    return m
def old(name,h,dark,light,scale=3,**kw):
    return mat(name,h,texture=[(.28,dark),(.47,h),(.68,light)],scale=scale,**kw)
def paint(name,h,light):
    return mat(name,h,texture=[(.26,'100f0d'),(.364,'453831'),(.408,'948471'),(.418,'b2a488'),(.424,'2a2821'),(.5,h),(.64,light)],scale=1.65,stretch=(1.65,1.65,.76))
plaster=paint('Damp limewash','b4a88c','e2d9be')
green=paint('Peeling institutional enamel','305551','649080')
roof=old('Mildew','736e61','171815','c3bda5',1.25)
iron=old('Oxidized steel','393632','120f0b','956643',6,metal=.65,rough=.43)
black=mat('Bakelite','141616',.42)
brass=old('Tarnished brass','997040','352719','dbbb76',10,metal=.72,rough=.32)
white=old('Chalk','d4cbae','847966','eee8d8')
wood=[old('Veneer',h,'100c09','976345',4,stretch=(6,6,.45),rough=.46) for h in ['492720','38221c','58352a']]
red=old('Oxblood','75221b','2b100d','a94227')
tile=[old('Wet terrazzo',h,'27231e',l,7,wet=True,bump=.001) for h,l in [('736d60','aba38e'),('484942','686457'),('605c52','999283')]]
def mesh(name,verts,faces,p,m):
    data=b.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    data.materials.append(m)
    return obj(name,data,p)
def box(name,p,size,m,bev=0,ang=0):
    x,y,z=[v/2 for v in size]
    o=mesh(name,[(a*x,d*y,c*z) for c in (-1,1) for d in (-1,1) for a in (-1,1)],[(0,2,3,1),(4,5,7,6),(0,1,5,4),(1,3,7,5),(3,2,6,7),(2,0,4,6)],p,m)
    o.rotation_euler.z=ang
    if bev:
        mod=o.modifiers.new('Worn edges','BEVEL')
        mod.width=bev
        mod.segments=2
        mod.harden_normals=True
    return o
def line(name,pts,rad,m,sag=False):
    c=b.data.curves.new(name,'CURVE')
    c.dimensions='3D'
    c.bevel_depth=rad
    c.bevel_resolution=2
    c.use_fill_caps=True
    s=c.splines.new('BEZIER' if sag else 'POLY')
    a=s.bezier_points if sag else s.points
    a.add(len(pts)-1)
    for v,p in zip(a,pts):
        if sag:
            v.co=p
            v.handle_left_type=v.handle_right_type='AUTO'
        else: v.co=(*p,1)
    c.materials.append(m)
    return obj(name,c,(0,0,0))
font=b.data.fonts.load('C:/Windows/Fonts/arialbd.ttf')
def label(body,p,size,m,ang=0):
    c=b.data.curves.new(body,'FONT')
    c.font=font
    c.body=body
    c.align_x=c.align_y='CENTER'
    c.size=size
    c.extrude=.001
    c.materials.append(m)
    o=obj(body,c,p)
    o.rotation_euler=(pi/2,0,ang)
    return o
def light(name,p,color,w,size,target=None):
    l=b.data.lights.new(name,'AREA' if target else 'POINT')
    l.energy=w
    l.color=rgb(color)[:3]
    o=obj(name,l,p)
    if target:
        l.shape='DISK'
        l.size=size
        o.rotation_euler=(Vector(target)-Vector(p)).to_track_quat('-Z','Y').to_euler()
    else: l.shadow_soft_size=size
    return o
group('01   |   Terrazzo and shell')
box('Slab',(0,11,-.11),(14,26,.19),roof)
for i in range(-4,4):
    for j in range(-4,52):
        box('Terrazzo',((i+.5)*.45,(j+.5)*.45,-.021),(.447,.447,.042),tile[1 if i in (-4,3) else pick([0,2,0])],.003)
box('Ceiling',(0,11,3.21),(14,26,.22),roof)
def wall(x,y,w,d):
    for z,h,m,extra in [(.65,1.33,green,0),(2.21,1.8,plaster,0),(1.32,.045,iron,.008),(.065,.13,iron,.048),(3.04,.12,roof,.055)]:
        box('Masonry',(x,y,z),(w+extra,d+extra,h),m,.004)
wall(-1.51,2.4,1.34,.38)
wall(-2.11,1,.22,2.5)
wall(0,-1.7,4,.2)
label('9',(-1.42,2.201,1.91),1.39,red)
label('Э Т А Ж',(-1.42,2.2,1.475),.119,iron)
for s in [-1,1]:
    last=-1.8
    for j,y in enumerate([3.65,7,12.9,16.9,20.65] if s==1 else [4.6,7.5,10,14,17.9,21.6]):
        stair=s==-1 and j==2
        half=1.5 if stair else .55
        wall(1.92*s,(last+y-half)/2,.24,y-half-last)
        last=y+half
        box('Lintel',(1.92*s,y,2.7),(.24,2*half,.82),plaster)
    wall(1.92*s,(last+23.4)/2,.24,23.4-last)
for y in [2.4,8.35,11.65,18.9]:
    box('Beam',(0,y,2.97),(3.64,.32,.27),roof,.016)
for s in [-1,1]: wall(1.45*s,23.31,.92,.22)
box('Parapet',(0,23.32,.43),(2,.24,.86),green)
group('02   |   Flats 91 - 100')
for s in (1,-1):
    for j,y in enumerate([3.65,7,12.9,16.9,20.65] if s==1 else [4.6,7.5,14,17.9,21.6]):
        num=91+2*j+(s<0)
        m=wood[(j+s)%3]
        for k in (-1,1):
            box('Door jamb',(s*1.9,y+k*.536,1.14),(.32,.115,2.28),wood[1],.012)
            box('Trim',(s*1.73,y+k*.558,1.15),(.046,.048,2.3),iron,.008)
        box('Trim',(s*1.87,y,2.255),(.3,1.2,.116),wood[1],.012)
        box('Threshold',(s*1.9,y,.014),(.34,1.06,.028),iron,.006)
        angle={92:1.04,95:.22,98:1.35}.get(num,0)*s
        def at(x,u,z):
            return (s*1.875+x*cos(angle)-(u-.49)*sin(angle),y+.49+(u-.49)*cos(angle)+x*sin(angle),z)
        def door(n,x,u,z,a,d,h,ma,be=.006):
            return box(n,at(-s*x,u,z),(a,d,h),ma,be,angle)
        door('Flat '+str(num),0,0,1.11,.085,.982,2.19,m)
        for z,h in [(.58,.8),(1.6,.89)]:
            door('Raised panel',.048,0,z,.024,.76,h,wood[1])
            door('Inset',.062,0,z,.022,.7,h-.065,m)
        door('Enamel plate',.082,0,1.808,.024,.254,.14,black)
        label(str(num),at(-s*.099,0,1.808),.146,white,angle-s*pi/2)
        for z,rad,ma in [(1.48,.026,brass),(1.48,.015,black),(.99,.034,brass)]:
            u=0 if z>1 else -.395
            line('Hardware',[at(-s*.063,u,z),at(-s*(.113 if ma==black else .106),u,z)],rad,ma)
        door('Lock',.069,-.392,.95,.038,.075,.225,iron)
        door('Lever',.122,-.335,.99,.04,.16,.03,brass)
        box('Bell',(s*1.77,y-.7,1.465),(.065,.08,.113),black,.01)
        line('Push',[(s*1.76,y-.7,1.465),(s*1.723,y-.7,1.465)],.023,white)
        if angle:
            wall(5.85*s,y,.21,3.3)
            for k in (-1,1): wall(3.91*s,y+1.6*k,3.8,.2)
            box('Interior floor',(s*3.86,y,-.04),(3.72,3.2,.076),m)
        if j%2==0: box('Doormat',(1.41*s,y,.013),(.54,.91,.023),iron,.009,r(-.14,.14))
group('03   |   Stair landing and winter windows')
glass=mat('Winter sky','97dfff',emit=1.35)
def window(x,y,z):
    box('Frost',(x,y,z),(2,.04,2.25),glass)
    for k in (-1,-.33,.33,1): box('Mullion',(x+k,y-.069,z),(.068,.14,2.25),iron,.009)
    for k in [-1.12,-.38,.54,1.12]: box('Transom',(x,y-.08,z+k),(2.12,.15,.062),iron,.006)
    box('Sill',(x,y-.146,z-1.11),(2.33,.4,.09),white,.012)
    light('Moon',(x,y-.23,z+.13),'88ccff',85,1.9,(x,y-4,.3))
window(0,23.36,1.98)
window(-3.16,11.86,1.95)
wall(-3.65,8.27,3.54,.21)
wall(-5.4,10,.21,3.65)
wall(-3.7,11.99,3.5,.18)
for i in range(10):
    box('Concrete steps',(-4.64,11.3-i*.286,.085+i*.085),(1.22,.294,.17+i*.17),roof,.011)
    line('Spindle',[(-4.05,11.3-i*.286,.16+i*.17),(-4.05,11.3-i*.286,1.1+i*.17)],.019,iron)
line('Banister',[(-4.05,11.3,1.1),(-4.05,8.73,2.63)],.046,wood[0])
light('Stair spill',(-2.43,10,1.92),'85caff',77,1.65,(1,10,.24))
for i in range(5):
    for j in range(8):
        box('Landing tile',(-2.025-i*.45,8.425+j*.45,-.02),(.447,.447,.04),tile[pick([0,2])],.003)
for i in range(5):
    z=1.38+i*.36
    plank=box('Condemned',(-4.65,9.69+i*.022,z),(1.54,.065,.216),wood[i%3],.005)
    plank.rotation_euler.y=r(-.22,.22)
for x in [-5.21,-4.12]:
    box('Post',(x,9.58,2.1),(.1,.14,2),iron,.009)
for x,y in [(0,23.36),(-3.16,11.86)]:
    for i in range(6):
        u=x-.86+.345*i
        line('Security bars',[(u,y-.18,.87),(u,y-.18,3.06)],.012,iron)
    for z in [1.12,2.79]:
        box('Tie bar',(x,y-.19,z),(2,.03,.044),iron)
group('04   |   District heating and wiring')
for i,x in enumerate([1.13,1.36,1.55,-.84]):
    rad=[.077,.057,.032,.024][i]
    line('Steam main',[(x,-1.7,2.68),(x,23.24,2.68)],rad,iron)
    for j in range(13):
        y=j*1.84
        line('Collar',[(x,y,2.68),(x,y+.067,2.68)],rad+.014,brass if i==2 else iron)
        if i==0: box('Bracket',(1.34,y,2.584),(.91,.047,.046),iron)
for s,y in [(1,2.51),(-1,3.14),(-1,11.91),(1,15.5),(-1,19.65)]:
    for x in [1.53,1.68]:
        line('Riser',[(x*s,y,0),(x*s,y,3.09)],.047,iron)
        for z in [.26,1.72,2.52]:
            line('Coupling',[(x*s,y,z),(x*s,y,z+.092)],.062,iron)
for i in range(5):
    x=-.59-i*.046
    line('Loose cable',[(x,j*1.18,2.77 if j%2==0 else r(2.42,2.69)) for j in range(21)],.012,black,True)
for x,y in [(-.59,6.99),(.58,14.7),(-1.28,3.1)]:
    line('Severed flex',[(x,y,3),(x+.23,y+.14,2.37),(x+.04,y+.17,2.05),(x+.05,y+.2,1.76)],.012,black,True)
for x in [-.73,.73]:
    line('Radiator',[(x,23,.12),(x,23,.77)],.04,iron)
for i in range(19): box('Cast iron fin',(-.72+i*.08,22.94,.449),(.068,.21,.65),white,.032)
group('05   |   Emergency circuit')
tube=mat('Fluorescent','daffeb',emit=7)
alarm=mat('Alarm lamp','ff330e',emit=8)
for j,y in enumerate([1,5.34,9.3,13.85,17.33,21.03]):
    box('Ballast',(0,y,3.028),(.39,1.42,.135),iron,.025)
    box('Reflector',(0,y,2.965),(.34,1.37,.038),white,.006)
    for x in [-.092,.092]:
        line('Tube',[(x,y-.62,2.91),(x,y+.62,2.91)],.024,tube if j in [1,4] else roof)
    if j in [1,4]: light('Sick fluorescent',(0,y,2.84),'caffdf',62,1.24,(0,y,0))
for s,y in [(1,12.9),(-1,21.6)]:
    box('Alarm housing',(s*1.72,y,2.46),(.17,.43,.21),iron,.04)
    box('Emergency glass',(s*1.613,y,2.46),(.11,.35,.15),alarm,.043)
    light('Alarm',(s*1.38,y,2.38),'ff3916',55,.21)
light('Elevator spill',(-.39,.16,2.08),'ffd198',23,1.52,(0,3.15,1.24))
light('Beyond 92',(-3,4.12,1.78),'ff9e50',41,.62)
light('Beyond 95',(2.82,12.81,1.28),'ff3212',56,.42)
group('06   |   Abandoned belongings')
for i in range(105):
    x=r(-1.67,1.67)
    y=r(2.75,22)
    a=r(0,pi)
    if i<32:
        box('Unclaimed post',(x,y,.005+i*.00025),(.158,.214,.002),white,.0005,a)
        for k in range(5):
            box('Print',(x-.014*k*sin(a),y+.014*k*cos(a),.0062+i*.00025),(.104,.003,.0003),roof,0,a)
    else: box('Spall',(x,y,.009),(r(.013,.079),r(.027,.128),r(.009,.028)),roof,.004,a)
for j in range(4):
    for k in range(3):
        y=5.32+k*.34
        z=.89+j*.269
        box('Mailbox',(1.668,y,z),(.26,.334,.264),green,.009)
        box('Slot',(1.53,y,z+.056),(.015,.237,.027),black)
        box('Name card',(1.529,y,z-.047),(.017,.116,.045),white)
for i in range(10):
    y=r(5,6)
    box('Eviction notice',(-1.789,y,r(1.38,1.96)),(.005,.213,.282),white).rotation_euler.x=r(-.3,.3)
# A little red tricycle
def bike(x,y,z): return (x*.92-y*.39-.42,6.08+y*.92+x*.39,z)
for x,y,rad in [(-.34,0,.235),(.28,.225,.139),(.28,-.225,.139)]:
    for radius,width,m in [(rad,.033,black),(rad-.033,.015,iron)]:
        line('Wheel',[bike(x+radius*cos(i*pi/24),y,rad+.033+radius*sin(i*pi/24)) for i in range(49)],width,m)
    for i in range(10):
        line('Spoke',[bike(x,y,rad+.033),bike(x+rad*cos(i*pi/5),y,rad+.033+rad*sin(i*pi/5))],.005,iron)
line('Axle',[bike(.28,y,.17) for y in [-.27,.27]],.025,iron)
line('Frame',[bike(.28,0,.17),bike(.13,0,.398),bike(-.12,0,.406),bike(-.28,0,.519)],.036,red,True)
for s in [-1,1]:
    line('Fork',[bike(-.34,s*.055,.26),bike(-.28,s*.055,.52),bike(-.26,0,.55),bike(-.23,0,.715)],.02,red)
    line('Grip',[bike(-.23,0,.715),bike(-.23,s*.2,.75),bike(-.13,s*.25,.75)],.019,iron)
    line('Rubber',[bike(-.23,s*.2,.75),bike(-.13,s*.25,.75)],.029,black)
box('Saddle',bike(.109,0,.461),(.21,.21,.074),red,.036,.4)
# Cold suspended dust
fog=b.data.materials.new('Dust')
fog.use_nodes=True
t=fog.node_tree
t.nodes.remove(t.nodes.get('Principled BSDF'))
v=t.nodes.new('ShaderNodeVolumeScatter')
v.inputs['Density'].default_value=.017
v.inputs['Anisotropy'].default_value=.32
t.links.new(v.outputs[0],t.nodes.get('Material Output').inputs['Volume'])
box('Haze',(0,11,1.52),(11.9,25.9,3.21),fog).display_type='WIRE'
group('07   |   Cameras')
def camera(name,p,target,lens):
    c=b.data.cameras.new(name)
    o=obj(name,c,p)
    o.rotation_euler=(Vector(target)-Vector(p)).to_track_quat('-Z','Y').to_euler()
    c.lens=lens
    return o
sc.camera=camera('Arrival',(0,.29,1.52),(-.18,8.5,1.35),20)
camera('Landing',(.61,7.88,1.53),(-2.32,10.38,1.37),21)
sc.world=b.data.worlds.new('Midnight')
sc.world.color=(.003,.005,.009)
sc.render.engine='CYCLES'
sc.cycles.samples=32
sc.cycles.max_bounces=4
sc.cycles.use_denoising=True
sc.render.resolution_x=1920
sc.render.resolution_y=1080
sc.render.resolution_percentage=100
sc.view_settings.look='AgX - High Contrast'
sc.view_settings.exposure=-.54
sc.render.filepath='//Arrival.png'
for area in b.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA'
        area.spaces.active.overlay.show_overlays=False
        area.spaces.active.shading.color_type='MATERIAL'
# Convert signs so the file needs no font installation
b.context.view_layer.update()
for o in list(sc.objects):
    if o.type=='FONT':
        geo=b.data.meshes.new_from_object(o.evaluated_get(b.context.evaluated_depsgraph_get()))
        sign=b.data.objects.new('Sign '+o.name,geo)
        sign.matrix_world=o.matrix_world.copy()
        o.users_collection[0].objects.link(sign)
        b.data.objects.remove(o,do_unlink=True)
b.data.fonts.remove(font)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=os.path.join(root,'Ninth Floor.blend'))
prefs=b.context.preferences.addons['cycles'].preferences
prefs.compute_device_type='CUDA'
prefs.get_devices()
for d in prefs.devices:
    d.use=d.type=='CUDA'
    if d.use: sc.cycles.device='GPU'
b.ops.render.render(write_still=True)

sc.camera=b.data.objects['Landing']
sc.render.filepath='//Landing.png'
b.ops.render.render(write_still=True)

