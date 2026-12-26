"""Run Blender 4.5 in the project directory with -b -P art/build_caretaker.py.

Godot uses the object pivots for the charge and the Drawn blend shape for the jaw.
Texture files live next to the GLB and are shared by all four instances.
"""
import math
import os
import random
from math import cos, exp, pi, sin, sqrt, tau

import bpy
from mathutils import Euler, Vector, noise

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(72)
noise.seed_set(72)
rand = random.uniform
parts = {}
materials = {}


def material(name, color, roughness, texture=None, metallic=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    base = tuple((int(color[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
    shader.inputs['Base Color'].default_value = base
    shader.inputs['Roughness'].default_value = roughness
    shader.inputs['Metallic'].default_value = metallic
    if texture:
        tex = mat.node_tree.nodes.new('ShaderNodeTexImage')
        tex.image = bpy.data.images.load(os.path.abspath(texture), check_existing=True)
        tex.location = (-300, 240)
        mat.node_tree.links.new(tex.outputs['Color'], shader.inputs['Base Color'])
    if name == 'glint':
        shader.inputs['Emission Color'].default_value = base
        shader.inputs['Emission Strength'].default_value = 1.65
    materials[name] = mat


material('canvas', 'ffffff', .83, 'caretaker_canvas.png')
material('mask', 'ffffff', .63, 'caretaker_mask.png')
material('hem', '665a45', .82)
material('leather', '523c31', .57)
material('iron', 'ac885f', .40, metallic=.68)
material('black', '231c1b', .62)
material('hide', 'b79f91', .51)
material('nail', '534039', .34)
material('throat', '100406', .87)
material('gum', '8b3532', .34)
material('bone', 'ecd6ab', .31)
material('glint', 'fff3d7', .25)
material('film', '967a69', .18)
material('band', '832e24', .7)


def part(name, origin, parent=None):
    global pivot, verts, faces, slots, texcoords, tints
    pivot = Vector(origin)
    verts, faces, slots, texcoords, tints = [], [], [], [], []
    parts[name] = pivot, parent, verts, faces, slots, texcoords, tints


def grid(rows, mat, wrap=True, uv=None, tint=None, flip=False):
    """Stitch adjacent rings or open strips. UVs on loops keep the seam smooth."""
    n = len(rows[0])
    for i, row in enumerate(rows):
        offset = len(verts)
        verts.extend(Vector(p) - pivot for p in row)
        tints.extend(tint(i, j) if tint else 1.0 for j in range(n))
        if not i:
            continue
        for j in range(n if wrap else n - 1):
            a, b = offset + j, offset + (j + 1) % n
            face = (a - n, b - n, b, a)
            uvs = [uv(k, l) for k, l in ((i-1, j), (i-1, j+1), (i, j+1), (i, j))] if uv else [(0, 0)] * 4
            faces.append(face[::-1] if flip else face)
            texcoords.extend(uvs[::-1] if flip else uvs)
            slots.append(mat)


def ball(center, size, mat, rot=(0, 0, 0), n=16):
    basis = Euler(rot).to_matrix()
    rows = []
    for i in range(n // 2 + 1):
        lat = pi * (i / (n // 2) - .5)
        rows.append([Vector(center) + basis @ Vector((size[0] * cos(lat) * cos(a),
                     size[1] * cos(lat) * sin(a), size[2] * sin(lat))) for a in angles(n)])
    grid(rows, mat, uv=lambda i, j: (j/n, 2*i/n))


def angles(n):
    return [tau * j / n for j in range(n)]


def tube(points, radii, mat, n=10, tint=None, fold=0):
    path = list(map(Vector, points))
    rows, axis = [], None
    for i, p in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        axis = d.orthogonal().normalized() if axis is None else (axis - d * axis.dot(d)).normalized()
        side = d.cross(axis)
        radius = radii[i] if isinstance(radii, list) else radii
        rows.append([p + radius * (cos(a) * axis + sin(a) * side) *
                     (1 + fold * (sin(7*a + i*.63) + .53*cos(11*a - i))) for a in angles(n)])
    grid([[path[0]] * n] + rows + [[path[-1]] * n], mat, uv=lambda i, j: (j/n, i/len(path)),
         tint=(lambda i, j: tint[max(0, min(len(tint)-1, i-1))]) if tint else None)


def interpolate(keys, value):
    for (a, left), (b, right) in zip(keys, keys[1:]):
        if value <= b:
            return left + (right-left) * (value-a) / (b-a)
    return keys[-1][1]


# Face coordinates are in pixels of the flat hide scan. Each half curls under
# the hood at the temple and turns inward again at the exposed gum.
head = Vector((0, -.26, 1.97))
part('Mask', head, 'Torso')
outline = [(12, 38), (30, 138), (80, 233), (180, 321), (270, 364), (360, 373),
           (454, 358), (520, 368), (611, 351), (670, 315), (780, 300),
           (900, 260), (1050, 228), (1200, 194), (1320, 162),
           (1410, 136), (1480, 93), (1510, 60), (1524, 10)]
opening = [(0, 0), (742, 0), (754, 30), (780, 54), (845, 85), (918, 101),
           (1040, 112), (1160, 104), (1270, 84), (1345, 65), (1390, 37),
           (1416, 0), (1536, 0)]


def face(u, v):
    x = (u - 510) * .000447
    z = (748 - v) * .000405
    def mound(x0, z0, w, h):
        return exp(-((abs(x)-x0)/w)**2 - ((z-z0)/h)**2)
    # Sockets, orbital ridges, zygomatic arch, nasal bridge and hollows.
    f = .217 - (.62 * x*x + .04 * (z/.31)**2)
    f -= .072 * mound(.083, .116, .049, .030)
    f += .029 * mound(.067, .147 + abs(x)*.16, .064, .029)
    f += .026 * mound(.112, .073, .045, .032)
    f += .043 * mound(0, .057, .026, .063)
    f -= .025 * mound(.101, -.032, .046, .078)
    f += .025 * mound(.036, -.13, .049, .128)
    edge = abs(u-510) / interpolate(outline, v)
    f -= .116 * edge**4 + .045 * edge**12
    f -= .13 * max(0, 1 - v/200)**2
    f += .002 * sin(89*x + 7*z) * sin(72*z) + .0013 * cos(95*x - 59*z)
    # Fan the jaw open while preserving the thickness of the cheek wall.
    spread = min(1, max(0, (v-605)/180)) * min(1, max(0, (1510-v)/170))
    x += .034 * spread * math.tanh(35*x)
    return head + Vector((x + .004*sin(21*z), -f, z))


lines = sorted(set(list(range(12, 1525, 9)) + [k for k, _ in opening if 12 < k < 1525] + [1524]))
for sign in (-1, 1):
    def pixel(i, j):
        v = lines[i]
        start = interpolate(opening, v)
        return 510 + sign * (start + (interpolate(outline, v) - start)*j/46), v
    grid([[face(*pixel(i, j)) for j in range(47)] for i in range(len(lines))], 'mask', False,
         uv=lambda i, j: (pixel(i, j)[0]/1024, 1-lines[i]/1536), flip=sign > 0)

    # A tiny, recessed, cloudy iris in the dark of each socket.
    eye = face(510 + sign*184, 459)
    eye.y = -.26 - .187
    ball(eye, (.009, .006, .008), 'throat', n=20)
    ball(eye + Vector((0,-.005,0)), (.006,.002,.006), 'bone', n=20)
    ball(eye + Vector((0,-.007,0)), (.0035,.0015,.005), 'throat')
    ball(eye + Vector((-.002,-.008,.002)), (.0017,.001,.0017), 'glint', n=12)

# Raise the stitches across the bridge so that they catch the side light.
for u, v, slope in [(512,212,-9),(510,271,-5),(500,335,-1),(504,433,2),
                    (510,489,6),(512,541,3),(511,607,-5),(507,651,7),(506,713,1)]:
    thread = []
    for i in range(-4,5):
        p = face(u+i*4.6, v+slope*i/4)
        p.y += .005*(i/4)**2-.0035
        thread.append(p)
    tube(thread, .0013, 'leather', 6)

# Carry the rim back into the throat. No convex black cap under the teeth.
rim = []
for sign in (-1, 1):
    for j in range(53):
        v = 1079 - 337*cos((j/53 + (sign+1)/2)*pi)
        rim.append(face(510+sign*interpolate(opening, v), v))
centre = head + Vector((0,-.097,-.128))
grid([[p.lerp(centre, k) for p in rim] for k in (0, .10, .25, .6, .84, 1)], 'throat',
     tint=lambda i, j: (1.3,1,.65,.25,.08,.04)[i])
tube(rim+[rim[0]], [rand(.002,.006) for _ in range(len(rim)+1)], 'gum', n=9, fold=.15)
for i in range(21):
    p = random.choice(rim)
    tube([p.lerp(centre,k) + Vector((.007*sin(i+11*k),0,.004*sin(12*k))) for k in (.03,.11,.21,.39,.61)],
         [.004,.007,.005,.004,.001], 'gum', 7, [.54,.32,.16,.07,.02])


def fang(p, length, width, direction, inward):
    tilt = rand(-.22,.22)
    points = []
    for t in (0, .12, .32, .55, .8, 1):
        x = tilt*t*length - (p.x-head.x)*inward*t*t
        points.append(p + Vector((x, length*(.41*t*t-.49*t), direction*length*t)))
    tube(points, [r*width for r in (.65,1,.86,.61,.32,.022)], 'bone', 11,
         [.20,.45,.75,1,1.08,.72], .036)
    ball(p, (width*1.23,width*.92,width*1.36), 'gum', n=10)


# Two offset sets of hooked teeth. Unequal roots leave a channel for the tongues.
for jaw in (-1, 1):
    for j in range(-10, 11, 2):
        idx = (0 if jaw == -1 else 53) + j
        p = rim[idx] + Vector((0,.002,0))
        length = rand(.024,.049) + (.031 if abs(j) == 6 else 0)
        fang(p, length, rand(.006,.009), jaw, .19)
        if j % 4:
            fang(p.lerp(centre,.22), rand(.021,.044), .0055, jaw, .32)
for sign in (-1, 1):
    for v in (859,912,964,1195,1250,1290):
        p = face(510 + sign*interpolate(opening,v), v)
        fang(p, rand(.018,.035), .006, -1 if v<1000 else 1, .17)
    for i in range(5):
        v = rand(789,936)
        end = rand(1130,1360)
        a = face(510 + sign*interpolate(opening,v), v)
        b = face(510 + sign*interpolate(opening,end), end)
        mid = a.lerp(b,.74) + Vector((-sign*.006,-.007,0))
        tube([a,a.lerp(mid,.12),mid,mid.lerp(b,.85),b],
             [.0023,.00065,.00049,.00086,.0021], 'film', 7)
        if i%2 == 0:
            ball(mid,(.0012,.0012,.0027),'film',n=8)

# Hood: a rolled edge standing proud of the forehead, slack folds down the
# temples and a second shadowed lining so the profile also reads from the side.
hood = []
for k, (depth, width, height) in enumerate([
        (.09,.16,.24), (.14,.177,.263), (.157,.189,.276), (.145,.198,.285),
        (.113,.206,.296), (.074,.211,.3), (.016,.225,.303),
        (-.05,.242,.303), (-.12,.236,.297), (-.195,.221,.275),
        (-.246,.173,.21), (-.29,.109,.16), (-.317,.007,.012)]):
    row = []
    for a in angles(100):
        up = sin(a)
        fold = .012*sin(9*a + .23*k) + .008*cos(14*a - .4*k) + .004*sin(26*a+.61*k)
        push = (.087*up + .014*cos(5*a) + .005*sin(11*a))*max(0,1-k/10)
        fold *= .45 + .55*(1-max(0, up))
        row.append(head + Vector(((width+fold)*cos(a)*(1-.11*up), -depth-push,
                       .020+(height+fold)*up + .009*cos(3*a+k*.23) - .064*max(0,up)**2*max(0,1-k/7))))
    hood.append(row)
grid(hood, 'canvas', uv=lambda i,j: (2*j/100, i/14), flip=True,
     tint=lambda i,j: [.18,.33,.72,1.15,1,.95,1,1,1,.86,.75,.66,.55][i])
tube(hood[2]+[hood[2][0]], .003, 'leather', 8)
for i in range(0, 100, 2):
    p = hood[2][i]
    q = hood[2][i+1]
    tube([p, p.lerp(q,.5) + Vector((0,-.004,0)), q], .0014, 'hem', 6)
    if i%6 == 2:
        tube([p,p+Vector((.003,-.012,-.009)),p+Vector((-.006,-.009,-.026))],
             [.0014,.0008,.0002], 'hem', 5)
ball((0,-.216,2.035), (.200,.158,.268), 'throat', n=30)


def shell(levels, mat, fold=0, torn=0, twist=0, n=96):
    rows = []
    fray = [rand(.01,.13) for _ in range(n)]
    for i, (z, rx, ry, offset) in enumerate(levels):
        row = []
        t = i/(len(levels)-1)
        for j, a in enumerate(angles(n)):
            p = a + .04*sin(z*9 + 2*a) + twist*t
            f = 1 + fold*(sin(11*p+2*z) + .54*sin(21*p-3*z) + .39*sin(7*p+17*z))
            rip = torn*(1-t)**3*(fray[j] + .105*cos(5*p) + .065*sin(9*p+z))
            hem = z - rip + .012*sin(5*p+z*11) + .016*sin(a+1.6)
            row.append(Vector((rx*cos(a)*f, offset + ry*sin(a)*f, hem)))
        rows.append(row)
    grid(rows, mat, uv=lambda i,j: (j/n*2, levels[i][0]*1.3))
    if torn:
        tube(rows[0] + [rows[0][0]], .0025, 'hem', 5)
        for j in range(0,n,3):
            p = rows[0][j]
            tube([p, p+Vector((.004,0,-.025)), p+Vector((rand(-.03,.03),.02,-rand(.03,.11)))],
                 [.0024,.0015,.0002], 'hem', 5)


def buckle(p, w, h):
    x,y,z = p
    points = [(x+w*a,y,z+h*b) for a,b in
              [(-.8,1),(.8,1),(1,.7),(1,-.7),(.8,-1),(-.8,-1),(-1,-.7),(-1,.7),(-.8,1)]]
    tube(points,.0055,'iron',7)
    tube([(x-w,y,z),(x+.012,y-.008,z)],.0045,'iron',7)


part('Torso', (0,0,1.09))
shell([(1.02,.16,.14,0), (1.21,.19,.15,0), (1.27,.196,.15,0), (1.30,.19,.15,.01),
       (1.355,.216,.152,.026), (1.41,.204,.163,.028), (1.5,.236,.176,.03),
       (1.62,.29,.202,.04), (1.74,.349,.221,.052), (1.85,.392,.237,.054),
       (1.94,.37,.242,.063), (2.03,.324,.22,.076), (2.12,.205,.18,.015),
       (2.165,.115,.13,-.062), (2.14,.005,.006,-.074)], 'canvas', .066)
# A doubled, frayed shoulder cape, hanging in a shallow V.
shell([(1.803,.436,.267,.02), (1.895,.424,.265,.017), (1.948,.411,.27,.005),
       (2.019,.351,.257,-.01), (2.075,.328,.258,-.019), (2.12,.274,.25,-.04),
       (2.145,.172,.181,-.115)], 'canvas', .069, .81, .085)
for s in (-1,1):
    tube([(s*.095,-.16,1.23),(s*.143,-.147,1.41),(s*.192,-.158,1.59),
          (s*.225,-.194,1.78),(s*.26,-.175,1.956),(s*.27,.06,2.033),
          (s*.19,.256,1.867),(s*.14,.215,1.48),(0,.14,1.24)],
         [.026,.033,.029,.035,.037,.03,.037,.031,.026], 'leather', 12)
    for i in range(4):
        z = 1.32 + .128*i
        buckle((s*(.12+i*.031), -.18-.013*i, z), .035,.025)
# Filter line from under the hood into a battered canister.
hose = [(.185+.112*sin(i*pi/74), -.249-.081*cos(i*pi/74), 1.93-.50*i/74) for i in range(75)]
tube(hose, [.028+.0042*cos(pi*i) for i in range(75)], 'black', 18)
tube([(.188,-.196,1.27),(.177,-.2,1.30),(.18,-.204,1.412),(.185,-.198,1.443)],
     [.073,.076,.077,.034], 'canvas', 24)
for z in (1.274,1.316,1.41):
    tube([(.18,-.204,z),(.18,-.204,z+.009)], .079,'iron',24)
shell([(1.156,.22,.166,0),(1.17,.23,.184,0),(1.244,.227,.184,0),
       (1.261,.219,.164,0)], 'leather', .011)
buckle((-.037,-.192,1.219),.067,.046)
for i in range(5):
    ball((.05+.03*i,-.181+.009*i,1.21),(.007,.005,.007),'iron',n=8)
part('Skirt', (0,0,1.19))
shell([(.67,.337,.245,.042),(.76,.331,.236,.061),(.82,.34,.23,.04),
       (.92,.303,.213,.03),(1.04,.267,.202,.009),(1.115,.246,.196,.01),
       (1.21,.215,.162,0)], 'canvas', .106, 1.29, .13)
for s,label in ((-1,'L'),(1,'R')):
    x = s*.132
    y = s*.105
    part('Leg'+label,(x,0,1.08))
    tube([(x,y,.11),(x,y,.31),(x*1.12,y-.042,.46),(x*1.16,y-.078,.529),
          (x*1.18,y-.065,.588),(x*1.16,y-.033,.685),(x,0,.91),(x,0,1.09)],
         [.046,.057,.066,.059,.074,.068,.096,.083], 'hide', 18, fold=.043)
    tube([(x,y,.048),(x,y,.135),(x,y,.191),(x,y,.23),(x,y,.303),(x,y,.348)],
         [.082,.082,.073,.077,.072,.089], 'leather', 20, fold=.045)
    ball((x,y-.054,.079),(.084,.161,.072),'leather')
    ball((x,y-.055,.035),(.087,.166,.034),'black')
    for j in range(7):
        z = .115+.031*j
        for k in (-1,1):
            tube([(x+k*.041,y-.065,z),(x-k*.041,y-.065,z+.027)],.004,'hem',6)


    def arm(d, z, y=0):
        return Vector((s*d,y,z))

    # The shoulders sit at different heights. Torn sleeves run past the elbows.
    shoulder = arm(.332,1.88 + .037*s,.026)
    part('Arm'+label, shoulder, 'Torso')
    sleeve = [shoulder+Vector((0,0,.123)),arm(.366,1.95),arm(.396,1.869),
              arm(.412,1.826),arm(.435,1.77),arm(.46,1.689),arm(.481,1.654),
              arm(.494,1.601),arm(.501,1.574),arm(.525,1.491),arm(.55,1.437)]
    tube(sleeve, [.068,.127,.148,.141,.129,.125,.132,.118,.128,.108,.125],
         'canvas', 44, fold=.081)
    if s == 1:
        tube([arm(.422,1.813),arm(.446,1.747),arm(.468,1.68)], [.15,.144,.141],
             'band', 36, fold=.037)
        for k in range(5):
            a = tau*k/5
            tube([arm(.451+.04*sin(t),1.75+.04*cos(t),-.145) for t in (a,a+4*pi/5)],.004,'hem',6)
    scraps = []
    for i in range(6):
        row = []
        t = i/5
        for a in angles(48):
            length = .232 + .115*sin(3*a) + .046*cos(9*a) + rand(-.048,.048)
            r = .12 + .013*sin(9*a+t) + t*.014
            row.append(arm(.505+.083*t+r*cos(a),1.541-t*length,r*sin(a)+t*.066))
        scraps.append(row)
    grid(scraps,'canvas',uv=lambda i,j: (j/48, i/11),flip=s>0)
    tube(scraps[-1]+[scraps[-1][0]], .0025,'hem',5)
    for j in range(0,48,2):
        p = scraps[-1][j]
        tube([p, p+Vector((.005,0,-.018)), p+Vector((.011*cos(j),.014,-.058-.025*sin(j)))],
             [.003,.0014,.0002], 'hem', 5)
    elbow = arm(.665,1.194,.024)
    tube([arm(.514,1.55),arm(.571,1.373),arm(.626,1.241),elbow],
         [.088,.072,.062,.066], 'hide', 16, fold=.04)
    part('Fore'+label, elbow, 'Arm'+label)
    wrist = arm(.583,.776-.063*s,-.165)
    ball(elbow,(.067,.07,.07),'hide')
    tube([elbow,arm(.658,1.155,-.026),arm(.642,1.093,-.061),arm(.618,.986,-.109),
          wrist+Vector((0,.027,.063)),wrist],
         [.064,.078,.073,.054,.035,.043], 'hide', 22, fold=.054)
    for k in (-1,1):
        tube([arm(.656+k*.039,1.171,-.028),arm(.639+k*.036,1.089,-.118),
              arm(.618+k*.03,.986,-.15),wrist+Vector((k*.022,-.032,0))],
             [.012,.014,.009,.006], 'hide')
    part('Hand'+label,wrist,'Fore'+label)
    ball(wrist, (.046,.042,.044), 'hide')
    def digit(x, y, z):
        return wrist + Vector((s*x,y,z))
    palm = []
    for w,h,y,z in [(.038,.041,0,0),(.049,.039,-.021,-.04),(.073,.043,-.044,-.088),
                    (.084,.041,-.052,-.128),(.072,.033,-.061,-.151),(.045,.018,-.063,-.164)]:
        palm.append([digit(w*cos(a),y+h*sin(a),z+.009*sin(3*a)) for a in angles(24)])
    grid(palm,'hide',uv=lambda i,j: (j/24,i/6),flip=s>0)
    for j in range(5):
        k = j-1.6
        length = [.185,.215,.222,.168,.146][j]
        end_x = .047*k
        drop = .161-.011*k*k
        if j==4:
            end_x,drop = -.115,.092
        x = end_x
        points = [digit(.008*k,-.011,-.01),digit(.57*x,-.068,-drop*.62),digit(x,-.084,-drop),
                  digit(1.37*x,-.107,-drop-.44*length),digit(1.58*x,-.156,-drop-.72*length),
                  digit(1.65*x,-.211,-drop-.86*length),digit(1.57*x,-.251,-drop-length)]
        path, radii = [points[0]], [.009]
        for idx in range(1,len(points)):
            path.extend([points[idx-1].lerp(points[idx],.62),points[idx]])
            radius = [.009,.019,.024,.016,.02,.014,.016][idx]
            radii.extend([min(radius,radii[-1])*.94,radius])
        tube(path,radii,'hide',14,fold=.043)
        tip = points[-1]
        curve = [tip+Vector((-s*x*t*t, -.07*sin(2.6*t), -.134*t)) for t in (0,.18,.38,.56,.74,.92,1)]
        tube(curve,[.014,.016,.013,.011,.007,.003,.0004], 'nail',10,[2,1.6,1,.75,.56,.32,.13])


objects = {}
for name, (origin, parent, verts, faces, slots, texcoords, tints) in parts.items():
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    obj = bpy.data.objects.new(name,mesh)
    objects[name] = obj
    bpy.context.collection.objects.link(obj)
    obj.location = origin - (parts[parent][0] if parent else Vector())
    keys = sorted(set(slots))
    for k in keys:
        mesh.materials.append(materials[k])
    for f, m in zip(mesh.polygons,slots):
        f.material_index = keys.index(m)
        f.use_smooth = True
    uv = mesh.uv_layers.new(name='Surface')
    uv.data.foreach_set('uv', [component for pair in texcoords for component in pair])
    colors = mesh.color_attributes.new(name='Wear',type='FLOAT_COLOR',domain='POINT')
    for v in mesh.vertices:
        p = v.co+origin
        a = min(1,max(.21,.82+.41*noise.noise(p*13)+.29*noise.noise(p*72)+rand(-.07,.07)))
        a *= tints[v.index]
        colors.data[v.index].color = (a,a,a,1)
    mesh.update()
    if name == 'Mask':
        obj.shape_key_add(name='Basis')
        drawn = obj.shape_key_add(name='Drawn')
        for v in drawn.data:
            x,y,z = v.co
            # Close around the gums, scaling the lower teeth and membranes with
            # the jaw. Keep the cloth and back of the head outside this region.
            weight = min(1,max(0,(-y-.04)/.065))*min(1,max(0,(.19-abs(x))/.059))
            if z<0:
                v.co.z -= .415*z*weight
                v.co.x *= 1-.182*weight*min(1,-z/.087)
                v.co.y -= .16*z*weight

for name, (_, parent, *_) in parts.items():
    if parent:
        objects[name].parent=objects[parent]
for image in bpy.data.images:
    if image.source == 'FILE':
        image.filepath = '//' + os.path.relpath(image.filepath,os.path.abspath('art'))
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath('art/Caretaker.blend'), relative_remap=False)
bpy.ops.export_scene.gltf(filepath=os.path.abspath('caretaker_3d.glb'), export_vertex_color='ACTIVE',
                          export_format='GLB', export_image_format='NONE', export_morph=True)


