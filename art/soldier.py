"""Regenerate the range infantryman with Blender 4.2 --background --factory-startup -P art/soldier.py."""
from pathlib import Path
from math import sin, cos, pi, tau, radians, acos, atan2, hypot
import bpy
from mathutils import Vector, Euler, Matrix

root = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
mat = bpy.data.materials.new("Cloth, leather and paint")
mat.use_nodes = True
palette = mat.node_tree.nodes.new('ShaderNodeVertexColor')
palette.layer_name = 'Pigment'
shader = mat.node_tree.nodes['Principled BSDF']
shader.inputs['Roughness'].default_value = 0.78
mat.node_tree.links.new(palette.outputs[0], shader.inputs['Base Color'])

def linear(hexcode):
    def channel(v):
        a = int(v,16)/255.
        return a/12.92 if a <= .04045 else ((a+.055)/1.055)**2.4
    return tuple(channel(hexcode[i:i+2]) for i in range(0,6,2)) + (1.,)

coords, faces, colors, origins, parts = [], [], [], {}, {}
def finish(name, pivot, parent=None):
    origin = Vector(pivot)
    geo = bpy.data.meshes.new(name)
    geo.from_pydata([v-origin for v in coords], [], faces)
    geo.materials.append(mat)
    attr = geo.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
    attr.data.foreach_set('color', [k for color in colors for k in color])
    geo.update()
    obj = bpy.data.objects.new(name, geo)
    scene.collection.objects.link(obj)
    if parent:
        obj.parent = parts[parent]
    obj.location = origin - origins.get(parent, Vector())
    origins[name], parts[name] = origin, obj
    coords.clear()
    faces.clear()
    colors.clear()
    return obj

def lathe(pos, rings, color, count=12, rot=None, cut=None):
    """Revolve a profile, or stack octagonal chamfered sections."""
    offset = len(coords)
    transform = Matrix.Identity(3) if rot is None else rot
    for z,w,d in rings:
        if cut is None:
            profile = [(w*cos(i*tau/count), d*sin(i*tau/count)) for i in range(count)]
        else:
            b = min(cut, w*.7, d*.7)
            profile = [(w-b,d),(-w+b,d),(-w,d-b),(-w,-d+b),(-w+b,-d),(w-b,-d),(w,-d+b),(w,d-b)]
            count = 8
        for x,y in profile:
            coords.append(Vector(pos)+transform @ Vector((x,y,z)))
            colors.append(linear(color))
    faces.append(tuple(reversed(range(offset,offset+count))))
    for layer in range(len(rings)-1):
        for i in range(count):
            a=offset + layer*count+i
            b=offset + layer*count+(i+1)%count
            faces.append((a,b,b+count,a+count))
    faces.append(tuple(range(len(coords)-count,len(coords))))

def box(pos, dims, color, b=.008, angles=(0,0,0)):
    x,y,z=(d*.5 for d in dims)
    b=min(b,x*.55,y*.55,z*.55)
    lathe(pos,[(-z,x-b,y-b),(-z+b,x,y),(z-b,x,y),(z,x-b,y-b)],color,
          rot=Euler(angles).to_matrix(),cut=b)

def span(start,end,w,d,color,bevel=.018, round=False):
    vec = Vector(end)-Vector(start)
    r = vec.length*.5
    rot = vec.to_track_quat('Z','Y').to_matrix()
    lathe((Vector(start)+Vector(end))*.5, [(-r,w*.43,d*.43),(-r+bevel,w*.5,d*.5),(r-bevel,w*.5,d*.5),(r,w*.43,d*.43)],color,10,rot,None if round else bevel)

coat,trim,shade = "4F6973","69848A","344B54"
hide,flap,belt = "81472D","B66F3B","53382C"
shadow,steel,glint = "202A30","3A4953","72878A"
brass,cream,stripe = "D59A46","FFE8B2","2DE8CC"
skin,lip,hair = "DFA075","BA6948","432D28"

# Seamed field blouse, scarf, straps and a backpack with a rolled blanket.
lathe((0,0,0),[(.67,.26,.18),(.705,.295,.21),(.94,.25,.182),(1.22,.307,.226),(1.32,.275,.197),(1.38,.185,.15)],coat,cut=.074)
lathe((0,0,0),[(.799,.3,.218),(.895,.294,.211)],belt,cut=.09)
box((0,.224,.848),(.141,.035,.08),brass)
box((0,.05,1.37),(.29,.25,.22),skin,.045)
lathe((0,.019,0),[(1.31,.262,.217),(1.38,.255,.212),(1.41,.224,.202)],"A4623D")
for i in [-1,1]:
    span((.155*i,.21,.865),(.213*i,.184,1.334),.075,.055,hide)
    box((.188*i,.234,1.178),(.087,.035,.052),brass)
    box((.196*i,.216,.89),(.145,.09,.17),hide,.017)
    box((.196*i,.26,.935),(.155,.038,.082),flap)
    box((.196*i,.283,.912),(.025,.018,.025),brass)
    box((.314*i,.0,.841),(.106,.17,.18),hide,.013)
    box((.334*i,.0,.895),(.1,.186,.072),flap)
box((0,-.258,1.063),(.546,.26,.503),"584B34",.048)
box((0,-.311,1.049),(.507,.248,.455),"A28751",.051)
box((0,-.408,1.125),(.51,.076,.162),"D1AC6E",.025)
span((-.322,-.301,1.284),(.322,-.301,1.284),.16,.165,"85856B",.013,True)
for i in [-1,1]:
    box((.14*i,-.451,1.046),(.052,.04,.345),hide)
    box((.14*i,-.478,1.019),(.065,.027,.055),brass)
    span((.14*i-.027,-.30,1.284),(.14*i+.027,-.30,1.284),.178,.178,belt,.008,True)
finish("Blouse",(0,0,.76))

# Head and flared enamel helmet. A painted chevron identifies the player from above.
box((-.035,.069,1.594),(.469,.46,.439),skin,.082)
for i in [-1,1]:
    x=-.035+.108*i
    box((x,.304,1.59),(.044,.025,.072),hair,.012)
    box((x-.006,.316,1.604),(.014,.008,.016),cream,.002)
    box((x,.306,1.658),(.106,.023,.027),hair,.006,(0,-i*.13,0))
    box((-.035+.236*i,.05,1.559),(.074,.107,.132),skin,.026)
    span((-.035+.228*i,.145,1.699),(-.035+.192*i,.191,1.391),.052,.051,belt,.01)
    box((-.035+.218*i,.142,1.507),(.043,.034,.044),brass)
box((-.035,.306,1.535),(.066,.057,.061),"DF8B5A",.014)
box((-.035,.299,1.467),(.084,.018,.017),lip,.004)
box((-.035,-.114,1.571),(.46,.173,.189),hair,.042)
helm=(-.035,.052,0)
lathe(helm,[(1.661,.352,.391),(1.682,.375,.413),(1.704,.351,.386)],shadow,16)
lathe(helm,[(1.682,.378,.414),(1.707,.369,.409),(1.741,.324,.35)],"557267",16)
lathe(helm,[(1.726,.331,.363),(1.807,.314,.346),(1.90,.267,.289),(1.967,.176,.179),(1.995,.099,.107)],"47675E",16)
lathe(helm,[(1.724,.338,.369),(1.774,.328,.36)],stripe,16)
lathe(helm,[(1.77,.329,.358),(1.788,.325,.356)],"264F50",16)
for i in [-1,1]:
    # A short cream arrow across the top panels.
    span((-.035,.156,1.982),(-.035+i*.13,.002,1.992),.048,.029,cream,.007)
    box((-.035+i*.315,.047,1.806),(.03,.059,.036),shadow,.01)
box((-.035,.371,1.82),(.073,.029,.092),cream,.011,(-.392,0,0))
finish("Helmet",(0,0,1.38))

# Separate articulated thighs, calves and boots.
for i,side in [(-1,'L'),(1,'R')]:
    x=i*.151
    box((x,.005,.595),(.246,.294,.418),shade,.047)
    box((x+i*.102,-.005,.583),(.074,.217,.197),coat,.018)
    box((x+i*.13,-.005,.634),(.039,.227,.076),trim)
    finish("Thigh"+side,(x,0,.76))
    box((x,0,.304),(.226,.24,.282),coat,.037)
    box((x,0,.238),(.233,.25,.202),belt,.029)
    box((x,0,.302),(.24,.255,.052),hide,.014)
    finish("Shin"+side,(x,0,.406),"Thigh"+side)
    box((x,.072,.109),(.237,.377,.188),belt,.051)
    box((x,.177,.085),(.232,.207,.133),hide,.035)
    box((x,.071,.034),(.25,.407,.067),shadow,.018)
    finish("Boot"+side,(x,0,.052),"Shin"+side)

# Bent sleeves, leather gloves and unit markings at the shoulder.
for sign in [-1,1]:
    e=(.44,.013,1.015) if sign==1 else (-.305,.32,1.045)
    h=(.13,.271,1.24) if sign==1 else (.113,.558,1.242)
    shoulder=(sign*.302,-.01,1.282)
    span(shoulder,e,.217,.217,coat,.03)
    box(shoulder,(.224,.258,.208),trim,.048)
    box((sign*.302,-.017,1.383),(.166,.083,.03),stripe,.009)
    arm=Vector(h)-Vector(e)
    span(e,Vector(e)+arm*.825,.18,.18,trim,.027)
    span(Vector(e)+arm*.677,Vector(e)+arm*.842,.196,.196,shade,.015)
    box(h,(.144,.16,.158),hide,.035)
    box((h[0]-.045,h[1],h[2]+.045),(.077,.128,.085),flap,.02)
finish("Arms",(0,0,1.32))

# Interchangeable rifle and box-magazine SMG. Origins at the chamber.
x=.13
for smg in [False,True]:
    wood = 'AB5B2D' if not smg else '685145'
    end=.96 if smg else 1.20
    box((x,.155,1.284),(.124,.299,.128),wood,.019,(.132,0,0))
    box((x,.025,1.264),(.132,.046,.146),shadow)
    box((x,.371,1.313),(.123,.316,.126),steel,.013)
    box((x,.335,1.386),(.085,.098,.038),shadow)
    box((x,.421,1.378),(.07,.081,.016),glint)
    span((x,.465,1.32),(x,end,1.32),.071,.071,steel,.008,True)
    box((x,.275,1.215),(.064,.081,.158),wood,.011,(.23,0,0))
    if smg:
        box((x,.441,1.126),(.09,.108,.327),steel,.008,(-.115,0,0))
        box((x,.46,.987),(.094,.117,.04),shadow)
        span((x,.475,1.32),(x,.82,1.32),.111,.111,shadow,.01,True)
        for y in [.53,.613,.712,.795]:
            span((x,y,1.32),(x,y+.017,1.32),.12,.12,glint,.004,True)
    else:
        box((x,.696,1.295),(.109,.534,.101),wood,.015)
        for y in [.647,.9]:
            box((x,y,1.304),(.118,.047,.122),shadow)
        span((x,.335,1.32),(x+.118,.318,1.356),.026,.026,glint,.005,True)
        box((x+.121,.314,1.362),(.054,.054,.052),steel,.014)
    box((x,end-.093,1.368),(.032,.044,.061),shadow)
    span((x,end-.068,1.32),(x,end,1.32),.088,.088,shadow,.006,True)
    gun=finish('Smg' if smg else 'Rifle',(x,.271,1.32),"Arms")
    socket=bpy.data.objects.new(gun.name+"Muzzle",None)
    scene.collection.objects.link(socket)
    socket.parent=gun
    socket.empty_display_size=.025
    socket.location=(0,end-.271,0)
    socket.empty_display_type='ARROWS'

out=root.parent/'assets'/'soldier.glb'
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_vertex_color='ACTIVE',export_animations=False,export_cameras=False,export_lights=False)
print("Export:",out,"parts:",len(parts),"triangles:",sum(len(p.vertices)-2 for o in parts.values() for p in o.data.polygons))

# Source includes a walk cycle preview. Godot poses these same pivots using its
# physics speed, so the weapon keeps facing the cursor even when strafing.
parts['Smg'].hide_render=True
parts['Smg'].hide_set(True)
scene.frame_start,scene.frame_end=1,24
scene.render.fps=30
for frame in range(1,26):
    phase=tau*(frame-1)/24
    bounce=-.015-.063*abs(sin(phase))
    for k in ('Blouse','Helmet','Arms'):
        p=parts[k]
        p.location.z=origins[k].z+bounce
        p.keyframe_insert('location',frame=frame)
    for i,s in [(-1,'L'),(1,'R')]:
        u=i*sin(phase)*.29
        v=.7075+bounce-max(i*cos(phase),0)*.152
        bend=acos(min(1,hypot(u,v)/.708))
        angle=atan2(u,v)+bend
        thigh=parts['Thigh'+s]
        thigh.location.z=.76+bounce
        thigh.keyframe_insert('location',frame=frame)
        for name,ax in [('Thigh',angle),('Shin',-bend*2),('Boot',2*bend-angle)]:
            p=parts[name+s]
            p.rotation_euler.x=ax
            p.keyframe_insert('rotation_euler',frame=frame)
scene.frame_set(1)
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        area.spaces.active.shading.color_type='VERTEX'
        area.spaces.active.region_3d.view_distance=3.79
        area.spaces.active.region_3d.view_location=(0,.15,1.)
        area.spaces.active.region_3d.view_rotation=(Vector((0,.15,1))-Vector((3,5,3.65))).to_track_quat('-Z','Y')
bpy.ops.wm.save_as_mainfile(filepath=str(root/'soldier.blend'))
