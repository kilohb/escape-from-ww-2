"""Blender 4.2 LTS: blender -b --factory-startup --python art/tank.py
A fictional two-man training tank. +Y is forward (-Z in Godot), origin between tracks.
The .blend preserves logical assemblies. The GLB is a single vertex-painted draw.
"""
from math import pi, sin, cos, radians
from pathlib import Path
import json
import struct

import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

ROOT = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.context.scene.unit_settings.system = 'METRIC'

# One dry paint material. Colours authored in sRGB, stored as linear per-corner tint.
paint = bpy.data.materials.new('Field paint')
paint.use_nodes = True
shader = paint.node_tree.nodes.get('Principled BSDF')
shader.inputs['Roughness'].default_value = .78
tint = paint.node_tree.nodes.new('ShaderNodeVertexColor')
tint.layer_name = 'Color'
tint.location = (-430, 280)
paint.node_tree.links.new(tint.outputs['Color'], shader.inputs['Base Color'])

armor, moss, shade, sun, edge = '687346', '7b854f', '445037', '909957', 'a8ac72'
chain, black, steel, alloy, soot = '414342', '212829', '62635b', '919284', '343734'
white, brown, red, canvas, lamp, glass = 'f9e9b6','674333','a6422c','b88e5f','ffcf71','80b3ba'
X,Y,Z = (pi/2,0,0), (0,pi/2,0), (0,0,pi/2)
parts = []
positions, polygons, colors = [], [], []
frame = Matrix.Identity(4)


def add(vertices, faces, color, bevel=0):
    """Apply small edge chamfers where the silhouette benefits, before batching."""
    if bevel:
        bm = bmesh.new()
        nodes = [bm.verts.new(p) for p in vertices]
        for f in faces:
            bm.faces.new([nodes[i] for i in f])
        bm.normal_update()
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect='EDGES')
        bm.verts.index_update()
        vertices = [v.co.copy() for v in bm.verts]
        faces = [[v.index for v in f.verts] for f in bm.faces]
        bm.free()
    offset = len(positions)
    positions.extend(frame @ Vector(v) for v in vertices)
    polygons.extend(tuple(i+offset for i in f) for f in faces)
    colors.extend([color]*len(faces))


def finish(label):
    mesh = bpy.data.meshes.new(label)
    mesh.from_pydata(positions, [], polygons)
    mesh.update()
    attr = mesh.color_attributes.new(name='Color', type='BYTE_COLOR', domain='CORNER')
    for face, code in zip(mesh.polygons, colors):
        rgba = [c/255 for c in bytes.fromhex(code)] + [1]
        for idx in face.loop_indices:
            attr.data[idx].color_srgb = rgba
    mesh.materials.append(paint)
    obj = bpy.data.objects.new(label, mesh)
    bpy.context.collection.objects.link(obj)
    parts.append(obj)
    positions.clear()
    polygons.clear()
    colors.clear()


def loft(loops, color, bevel=0, location=(0,0,0), rotation=(0,0,0)):
    """Connect CCW rings from bottom to top."""
    n = len(loops[0])
    r = Euler(rotation).to_matrix()
    vertices = [Vector(location)+r@Vector(v) for ring in loops for v in ring]
    faces = [tuple(reversed(range(n))), tuple(range(len(vertices)-n, len(vertices)))]
    for row in range(len(loops)-1):
        for i in range(n):
            a = i+n*row
            b = (i+1)%n+n*row
            faces.append((a,b,b+n,a+n))
    add(vertices,faces,color,bevel)


def box(p,size,col, bevel=0, rot=(0,0,0)):
    a,b,c = [v*.5 for v in size]
    loft([[(-a,-b,z),(a,-b,z),(a,b,z),(-a,b,z)] for z in (-c,c)], col, bevel, p, rot)


def tube(p,r,length,col,rot=(0,0,0),n=12,bevel=0):
    loft([[(r*cos(i*2*pi/n),r*sin(i*2*pi/n),z) for i in range(n)]
          for z in (-length*.5,length*.5)],col,bevel,p,rot)


def plate(z, half, rear, front, cut):
    return [(x,y,z) for x,y in ((-half+cut,rear),(half-cut,rear),(half,rear+cut),
            (half,front-cut),(half-cut,front),(-half+cut,front),(-half,front-cut),(-half,rear+cut))]


def bar(a,b,w,h,col):
    a,b = Vector(a),Vector(b)
    v = b-a
    rot = v.to_track_quat('Y','Z').to_euler()
    box((a+b)/2,(w,v.length,h),col,0,rot)


# Continuous belts and individual raised grousers. Circular idlers at either end.
for side in (-1,1):
    x = .87*side
    box((x,0,.52),(.4,3.34,.83),soot,.065)
    for j,y in enumerate((-1.625,-.96,-.32,.32,.96,1.625)):
        z = .51 if j in (0,5) else .392
        r = .397 if j in (0,5) else .306
        tube((x,y,z),r,.39,black,Y,16,.024)
        tube((x+.20*side,y,z),r*.79,.04,shade,Y,14,.015)
        tube((x+.225*side,y,z),r*.61,.028,armor,Y)
        tube((x+.248*side,y,z),r*.31,.046,steel if j in (0,5) else moss,Y,10,.01)
        for k in range(6):
            a = k*pi/3
            tube((x+.246*side,y+r*.47*cos(a),z+r*.47*sin(a)),.019,.015,alloy,Y,6)
    for k in range(20):
        y = (k-9.5)*.164
        for z,sign in ((.047,-1),(.972,1)):
            box((x,y,z),(.466,.152,.072),chain if k%3 else steel)
            box((x,y,z+.041*sign),(.472,.041,.014),steel)
    for sign in (-1,1):
        for k in range(10):
            a = (k+.5)*pi/10
            y,z = sign*(1.64+.46*sin(a)),.51+.46*cos(a)
            box((x,y,z),(.466,.141,.08),chain if k%2 else soot,rot=(-a*sign,0,0))
            box((x,y+.044*sign*sin(a),z+.044*cos(a)),(.477,.045,.022),steel,rot=(-a*sign,0,0))
    finish('Port track' if side<0 else 'Starboard track')

# Tapered chassis, steel deck and distinctive paired bands on the glacis.
box((0,0,.705),(1.40,3.77,.74),shade,.125)
loft([plate(.879,.75,-1.91,2.04,.13),plate(1.055,.815,-1.93,2.04,.095),
      plate(1.347,.73,-1.81,1.34,.105)],armor,.025)
for s in (-1,1):
    box((s*.894,-.01,1.076),(.485,4.095,.10),moss,.023)
    for y in (-1.87,-.79,.40,1.55):
        box((s*.946,y,1.142),(.351,.069,.037),shade,.009)
    # Headlamp, bolts and towing hook
    box((s*.88,1.82,1.157),(.18,.13,.112),shade,.022)
    tube((s*.88,1.84,1.236),.109,.17,soot,X,10,.015)
    tube((s*.88,1.935,1.236),.08,.035,lamp,X,10)
    tube((s*.49,2.029,.921),.086,.092,steel,X,10)
    tube((s*.49,2.08,.921),.045,.02,black,X,8)
    for y in (-1.74,-1.38,-.96,1.14,1.29):
        tube((s*.647,y,1.36),.03,.021,edge,n=6)
    box((s*.37,1.688,1.209),(.158,.738,.018),white,rot=(-.3952,0,0))
    box((s*.37,2.044,.967),(.158,.018,.153),white)
    box((s*.37,1.055,1.354),(.158,.56,.012),white)
    box((s*.37,-1.26,1.355),(.158,1.045,.012),white)
    # Rear stop lamp
    box((s*.955,-2.039,1.091),(.163,.075,.085),red,.017)
# Driver visor, inset dark viewing slit
box((0,1.285,1.404),(.427,.199,.135),moss,.032)
box((0,1.388,1.412),(.298,.025,.051),black)
box((0,1.402,1.418),(.19,.008,.018),glass)
finish('Hull and fenders')

# Engine grille and port-side muffler. Keep raised rack and bedroll clear of turret.
box((0,-1.262,1.382),(.787,.815,.049),shade,.018)
box((0,-1.27,1.404),(.66,.694,.029),black)
for i in range(7):
    box((0,-.981-.096*i,1.43),(.65,.043,.043),armor,rot=(.18,0,0))
for s in (-1,1):
    box((.447*s,-1.297,1.417),(.106,.12,.088),steel,.018)
tube((-.928,-.88,1.26),.113,1.18,'784932',X,10,.013)
for y in (-1.29,-.45):
    box((-.931,y,1.244),(.284,.066,.257),steel,.024)
tube((-.928,-1.60,1.26),.063,.30,soot,X,10)
tube((-.928,-1.712,1.348),.065,.205,steel,n=10)
tube((-.928,-1.712,1.451),.045,.008,black,n=10)
# Stowage box with leather straps, handle and two clasps
box((.923,-.977,1.29),(.37,1.18,.325),shade,.037)
box((.923,-.977,1.458),(.384,1.20,.075),armor,.023)
for y in (-1.33,-.63):
    box((.923,y,1.48),(.398,.09,.055),brown,.011)
    box((1.112,y,1.334),(.031,.085,.297),brown)
    box((1.129,y,1.36),(.02,.064,.068),alloy)
box((.923,-.977,1.531),(.066,.291,.067),soot,.014)
# Tarpaulin, leather retainers and tiny rolled end.
tube((0,-1.821,1.496),.139,1.245,canvas,Y,10,.02)
for s in (-1,1):
    tube((s*.401,-1.821,1.496),.149,.097,brown,Y,10)
    tube((s*.626,-1.821,1.496),.084,.013,'936e46',Y,10)
    tube((s*.634,-1.821,1.496),.048,.014,canvas,Y,8)
# Accessible grab rails on forward fenders.
for s in (-1,1):
    for y in (.26,1.168):
        box((s*.99,y,1.174),(.04,.045,.13),shade)
    box((s*.99,.714,1.249),(.045,.96,.055),steel,.009)
finish('Stowage and engine')

# Welded turret rotated 19 degrees to starboard.
frame = Matrix.Translation((0,.154,0)) @ Matrix.Rotation(radians(-19),4,'Z')
tube((0,0,1.369),.802,.098,soot,n=20,bevel=.016)
tube((0,0,1.414),.762,.099,shade,n=20,bevel=.012)
loft([plate(1.455,.838,-.879,.842,.30),plate(1.595,.84,-.879,.862,.32),
      plate(1.937,.725,-.779,.754,.265)],moss,.027)
loft([plate(1.928,.709,-.761,.739,.25),plate(1.959,.707,-.758,.737,.248)],'869052',.011)
for s in (-1,1):
    box((s*.841,-.106,1.57),(.026,.196,.147),white)
    box((s*.842,-.106,1.706),(.024,.196,.166),white,rot=(0,-.324*s,0))
    for y in (-.43,.058,.430):
        tube((s*.653,y,1.964),.029,.023,edge,n=6)
# Cupola and periscope
tube((-.298,-.21,1.97),.334,.058,shade,n=12,bevel=.014)
tube((-.298,-.21,2.007),.293,.049,armor,n=12,bevel=.009)
tube((-.298,-.21,2.038),.246,.023,moss,n=12)
box((-.298,-.23,2.065),(.237,.058,.05),soot,.008)
for xx in (-.41,-.18):
    box((xx,-.496,2.022),(.083,.124,.05),steel,.008)
box((-.304,.193,1.994),(.314,.144,.098),shade,.016)
box((-.304,.263,2.004),(.26,.025,.054),black)
box((-.304,.276,2.01),(.201,.011,.026),glass)
# Rear deck sight and signal pennant folded flat.
box((.29,-.541,1.992),(.355,.125,.071),shade,.012)
box((.3,-.545,2.028),(.241,.095,.028),red,.005)
for x in (-.34,.34):
    box((x,.575,1.983),(.2,.074,.055),armor,.012)
# Hand-cut turret number 27, tape breaks divide the strokes.
def mark(x1,y1,x2,y2):
    bar((x1,y1,1.966),(x2,y2,1.966),.084,.009,white)
for y in (-.269,.039,.347):
    mark(.032,y,.267,y)
mark(.235,.109,.235,.33)
mark(.064,-.252,.064,-.030)
mark(.329,.347,.592,.347)
mark(.559,.313,.485,.102)
mark(.458,.043,.347,-.298)
finish('Cupola and turret 27')

# Mask, elevating collar, cannon and banded muzzle.
box((0,.811,1.719),(.788,.278,.436),shade,.064)
box((0,.966,1.72),(.627,.225,.354),armor,.057)
for s in (-1,1):
    tube((s*.319,.966,1.72),.123,.078,steel,Y,10,.014)
    tube((s*.359,.966,1.72),.071,.013,shade,Y,8)
tube((0,1.149,1.72),.173,.428,shade,X,12,.027)
tube((0,1.323,1.72),.141,.222,steel,X,12,.01)
tube((0,1.913,1.72),.103,1.094,armor,X,12)
tube((0,2.226,1.72),.108,.097,white,X,12)
tube((0,2.435,1.72),.132,.244,soot,X,12,.019)
tube((0,2.546,1.72),.113,.033,steel,X,12)
tube((0,2.565,1.72),.078,.013,black,X,12)
finish('Main gun')

# Save editable source first, then flatten draw calls in the runtime model.
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'tank.blend'), compress=True)
for obj in parts:
    obj.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
bpy.context.active_object.name='Training tank 27'
glb = ROOT.parent / 'assets' / 'tank.glb'
bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',export_yup=True,
                          export_animations=False, export_vertex_color='MATERIAL')
raw = glb.read_bytes()
length = struct.unpack_from('<I', raw, 12)[0]
doc = json.loads(raw[20:20+length])
draws = doc['meshes'][0]['primitives']
assert len(draws)==1 and 'COLOR_0' in draws[0]['attributes']
pos = doc['accessors'][draws[0]['attributes']['POSITION']]
print('GLB bounds',pos['min'],pos['max'],'triangles',doc['accessors'][draws[0]['indices']]['count']//3)
