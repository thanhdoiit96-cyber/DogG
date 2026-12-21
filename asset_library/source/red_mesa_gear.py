"""Blender 5.x: blender -b --factory-startup -P red_mesa_gear.py
Static props. Source coordinates in millimetres, exported in metres.
"""
import bpy, math, pathlib
from math import sin, cos, pi
from mathutils import Vector
root = pathlib.Path(__file__).resolve().parents[1]
ink, rubber, dark, olive, moss, sand, tan, metal, gold, blue = '171e23 253039 384449 556048 7b825c c69e68 937352 73838b e29a41 377389'.split()
def finish(obj, color, bevel=0):
    mat = bpy.data.materials.get(color)
    if not mat:
        mat = bpy.data.materials.new(color)
        mat.diffuse_color = [((int(color[k:k+2],16)/255+.055)/1.055)**2.4 for k in [0,2,4]]+[1]
        mat.roughness = .76
        if color in (metal,blue): mat.metallic=.42
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Base Color'].default_value = mat.diffuse_color
        shader.inputs['Roughness'].default_value = .76
        shader.inputs['Metallic'].default_value = .42 if color in (metal,blue) else 0
    obj.data.materials.append(mat)
    if bevel:
        mod=obj.modifiers.new('Edge','BEVEL')
        mod.width=bevel/1000
        mod.segments=1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj
def block(x,y,z,w,d,h,c,b=2,r=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=Vector((x,y,z))/1000)
    o=bpy.context.object
    o.dimensions=Vector((w,d,h))/1000
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler[1]=r
    return finish(o,c,b)
def pipe(x,y,z,r,d,c,axis='Y',n=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=r/1000,depth=d/1000,location=Vector((x,y,z))/1000,rotation=(pi/2 if axis=='Y' else 0,pi/2 if axis=='X' else 0,0))
    finish(bpy.context.object,c,1)
def clean():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
def export(name,folder='03_gear'):
    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active=next(iter(bpy.context.selected_objects))
    bpy.ops.object.join()
    o=bpy.context.object
    bpy.context.scene.cursor.location=(0,0,0)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.name=o.data.name=name
    path=root/folder/'Red_Mesa'/(name+'.glb')
    path.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_animations=False,export_cameras=False,export_lights=False)
    clean()
def clasp(x,y,z):
    block(x,y,z,30,9,36,ink,3)
    block(x,y-5,z,22,5,16,metal,2)
    block(x,y-8,z,12,3,9,rubber,1)
clean()
for i, (base,edge) in enumerate([(tan,sand),(olive,moss),(rubber,dark)]):
    h,w,d=370+60*i,276+25*i,148+25*i
    block(0,0,0,w,d,h,base,32)
    block(0,d*.44,0,w-40,44,h-32,rubber,19)
    block(0,0,h/2+27,94,24,17,ink,5)
    block(0,-d/2, h*.29,w-18,74,124,edge,18)
    block(0,-d/2-18,-56,w-42,91,h-186,edge,21)
    block(0,-d/2-63,11,w-62,8,12,ink)
    block(0,-d/2-42,h*.30,84,8,34,rubber)
    for j in range(i+1): block((j-i/2)*17,-d/2-47,h*.3,9,5,22,gold,1,.25)
    for s in [-1,1]:
        x=s*w*.28
        block(x,0,h/2+5,18,22,53,ink,5,s*.5)
        block(x,d/2+29,0,48,34,h-22,rubber,12,-s*.09)
        block(x,-d/2-39,h*.29,26,9,118,rubber)
        block(x,-d/2-66,-65,25,10,h-206,base)
        clasp(x,-d/2-73,-9)
        if i:
            block(s*w/2,-7,-76,68,122,172,base,14)
            block(s*w/2,-10,-21,75,130,58,edge,10)
            block(s*w/2,-73,-56,27,10,80,rubber)
    if i==2:
        pipe(0,0,-h/2-28,66,360,olive,'X')
        for s in (-1,1): pipe(112*s,0,-h/2-28,69,26,ink,'X')
        for z in [-75,-110,-145]: block(0,-d/2-67,z,124,12,15,base)
    export('pack'+str(i+1))
    for s in [-1,1]:
        block(0,128*s,0,316,38,350,base,17)
        block(0,150*s,12,252,24,262,edge,12)
        block(s*162,0,-82,25,246,114,base,10)
        block(s*162,0,-82,32,90,68,rubber,6)
        block(s*116,0,175,66,276,35,edge,14)
        block(s*116,-146,129,49,24,129,rubber,8)
        clasp(s*116,-164,117)
        if i==2:
            block(s*184,-12,134,83,218,72,base,21,.38*s)
            block(s*192,-12,143,82,126,57,dark,12,.38*s)
    for z in [-115,-77,-39,0]:
        block(0,-167,z,282,12,20,base)
        for x in range(-120,121,48): block(x,-174,z,6,4,22,rubber,1)
    block(0,-165,86,130,15,55,ink)
    for j in range(i+1): block((j-i/2)*21,-175,86,12,5,25,gold,1,.27)
    if i:
        for x in [-86,0,86]:
            block(x,-191,-74,76,55,146,base,8)
            block(x,-195,-25,80,59,59,edge,8)
            block(x,-224,-60,22,9,72,rubber)
            pipe(x,-230,-80,6,5,metal)
    if i==2:
        block(0,110,187,246,56,69,base,15)
        block(0,-127,-202,185,38,108,base,18)
    export(['vest','plate','titan'][i])
for i in [0,1]:
    N=16
    def dome(name, rings,c):
        verts=[(rx*sin(j*2*pi/N)/1000,-ry*cos(j*2*pi/N)/1000,(z+max(0,cos(j*2*pi/N))*lift)/1000) for z,rx,ry,lift in rings for j in range(N)]
        faces=[(k*N+j,k*N+(j+1)%N,(k+1)*N+(j+1)%N,(k+1)*N+j) for k in range(len(rings)-1) for j in range(N)]
        if rings[-1][1]<50: faces.append(tuple(range(len(verts)-N,len(verts))))
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(verts,[],faces)
        o=bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(o)
        finish(o,c)
    dome('Shell',[(-75,126,146,63),(7,128,147,18),(59,109,128,0),(96,74,91,0),(111,34,44,0)],rubber if i else olive)
    dome('Edge',[(-77,121,141,63),(-77,132,152,63),(-58,132,152,63),(-58,124,144,63)],ink)
    dome('Band',[(2,130,150,20),(27,125,146,14)],dark if i else moss)
    for s in [-1,1]:
        block(s*123,0,-21,21,118,41,ink,7)
        for y in [-38,38]: pipe(s*136,y,-22,8,6,metal,'X')
        if i:
            pipe(s*126,9,-63,48,33,dark,'X')
            pipe(s*145,9,-63,34,12,rubber,'X')
            block(s*94,-106,-34,30,46,58,ink,6)
    if i:
        block(0,-145,45,65,28,48,ink,7)
        block(0,-162,45,33,10,25,metal)
        block(0,-135,-39,200,33,72,ink,15)
        block(0,-150,-39,185,24,54,blue,11)
        block(0,-166,-60,39,14,19,ink,4)
    export(['helm','heavy'][i])
for key in ['large','fast']:
    h=204 if key=='large' else 147
    block(0,0,-h/2,28,67,h,dark,4)
    block(0,0,-h,35,75,17,rubber,3)
    for s in [-1,1]:
        for y in [-22,0,22]: block(s*14,y,-h/2,4,7,h-39,ink,1)
    if key=='fast':
        block(0,0,-105,34,71,30,tan)
        block(0,0,-166,17,60,10,rubber)
        for y in [-25,25]: block(0,y,-156,17,10,24,rubber)
    export(key,'02_attachments')
for key in ['brake','choke']:
    pipe(0,-23,0,15,46,dark)
    pipe(0,-47,0,16,6,rubber)
    pipe(0,-50,0,10,2,ink)
    for y in [-11,-23,-35]:
        if key=='brake':
            for s in [-1,1]: block(s*14,y,0,4,7,14,ink,1)
        else: pipe(0,y,0,16,5,metal)
    export(key,'02_attachments')
pipe(0,90,0,17,180,rubber)
block(0,147,0,53,146,54,dark,8)
block(0,209,-38,58,26,134,ink,6)
block(0,148,-43,35,116,23,dark,4,-.1).rotation_euler[0]=-.47
for y in [104,125,146,167]: block(0,y,0,55,9,38,rubber)
export('stock','02_attachments')

