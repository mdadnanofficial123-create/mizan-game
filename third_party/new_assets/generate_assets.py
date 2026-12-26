import bpy, bmesh, math, random, numpy as np
from mathutils import Vector
from PIL import Image
random.seed(7); rng=np.random.default_rng(7)
OUT='/home/claude/godot_assets'
def noise(h,w,sh,sw):
    a=Image.fromarray((rng.random((sh,sw))*255).astype(np.uint8)).resize((w,h),Image.BICUBIC)
    return np.asarray(a,float)/255
def save(n,a):
    p=f'{OUT}/textures/{n}.png'; Image.fromarray(np.clip(a,0,255).astype(np.uint8)).save(p); return p
def col(base,v): return np.array(base,float)[None,None,:]*v[...,None]
S=1024
# wood: grain runs along U
g=noise(S,S,180,6)*.5+noise(S,S,500,12)*.3+noise(S,S,8,8)*.2
wood=save('wood_albedo',col((150,92,50),0.45+g*1.05))
m=noise(S,S,16,16)*.6+noise(S,S,256,256)*.4
metal=save('metal_dark_albedo',col((52,56,58),.75+m*.5))
paint=save('bin_green_albedo',col((42,98,62),.75+m*.4+noise(S,S,200,10)*.1))
y=np.linspace(0,1,S)[:,None]*np.ones((1,S))
gr=col((45,82,22),np.ones((S,S)))*y[...,None]+col((142,176,66),np.ones((S,S)))*(1-y[...,None])
gr*=(.8+noise(S,S,4,90)*.4)[...,None]
grass=save('grass_albedo',gr)
def height_normal(n,h,k):
    dx=np.roll(h,-1,1)-np.roll(h,1,1); dy=np.roll(h,1,0)-np.roll(h,-1,0)
    v=np.dstack([-dx*k,-dy*k,np.ones_like(h)]); v/=np.linalg.norm(v,axis=2,keepdims=True)
    return save(n,(v*.5+.5)*255)
woodn=height_normal('wood_normal',g,6); metaln=height_normal('metal_normal',m,2)

def mat(name,tex,rough,metallic=0,normal=None,double=False):
    M=bpy.data.materials.new(name); M.use_nodes=True; nt=M.node_tree
    b=nt.nodes['Principled BSDF']; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(tex)
    nt.links.new(t.outputs['Color'],b.inputs['Base Color'])
    b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metallic
    if normal:
        n=nt.nodes.new('ShaderNodeTexImage'); n.image=bpy.data.images.load(normal); n.image.colorspace_settings.name='Non-Color'
        nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs['Color'],nm.inputs['Color']); nt.links.new(nm.outputs['Normal'],b.inputs['Normal'])
    M.use_backface_culling=not double
    return M
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def link(o):
    bpy.context.collection.objects.link(o); return o
def box(name,size,loc,M,rx=0,bev=.008):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts: v.co=Vector((v.co.x*size[0],v.co.y*size[1],v.co.z*size[2]))
    bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=2,affect='EDGES',profile=.7)
    uv=bm.loops.layers.uv.new()
    off=random.random()
    for f in bm.faces:
        n=f.normal
        for l in f.loops:
            c=l.vert.co
            if abs(n.x)>.7: l[uv].uv=(c.y+off,c.z*3+off)
            elif abs(n.y)>.7: l[uv].uv=(c.x+off,c.z*3+off)
            else: l[uv].uv=(c.x+off,c.y*3+off)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(M)
    o=bpy.data.objects.new(name,me); o.location=loc; o.rotation_euler.x=rx; return link(o)
def lathe(name,profile,M,seg=48,ribs=0,depth=0):
    bm=bmesh.new(); uv=bm.loops.layers.uv.new(); rings=[]
    for r,z in profile:
        ring=[]
        for i in range(seg):
            a=math.tau*i/seg; rr=r-(depth if ribs and i%ribs==0 else 0)
            ring.append(bm.verts.new((rr*math.cos(a),rr*math.sin(a),z)))
        rings.append(ring)
    for j in range(len(rings)-1):
        for i in range(seg):
            f=bm.faces.new((rings[j][i],rings[j][(i+1)%seg],rings[j+1][(i+1)%seg],rings[j+1][i])); f.smooth=True
            for l,(u,v) in zip(f.loops,[(i,j),(i+1,j),(i+1,j+1),(i,j+1)]): l[uv].uv=(u/seg*2,profile[v][1])
    bm.normal_update()
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(M)
    me.set_sharp_from_angle(angle=math.radians(35))
    return link(bpy.data.objects.new(name,me))
def join(name):
    obs=list(bpy.context.scene.objects)
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.object.join(); o=bpy.context.view_layer.objects.active; o.name=name; o.data.name=name; return o

def bench():
    W=mat('wood',wood,.6,0,woodn); I=mat('iron',metal,.45,.8,metaln)
    for i in range(4): box(f'seat{i}',(1.8,.095,.04),(0,-.17+i*.115,.45),W)
    for i in range(3): box(f'back{i}',(1.8,.035,.095),(0,.27+i*.022,.60+i*.115),W,rx=-.19)
    for x in (-.78,.78):
        box('fl',(.055,.06,.43),(x,-.18,.215),I)
        box('bl',(.055,.06,.90),(x,.27,.44),I,rx=-.11)
        box('rail',(.055,.48,.045),(x,.035,.41),I)
        box('arm',(.075,.52,.04),(x,.02,.65),I,bev=.015)
        box('armpost',(.04,.04,.22),(x,-.17,.54),I)
        for yy in (-.18,.31): box('foot',(.09,.11,.02),(x,yy,.01),I)
    box('brace',(1.56,.035,.035),(0,.04,.2),I)
def dustbin():
    P=mat('paint',paint,.4,.35,metaln); I=mat('iron',metal,.4,.8,metaln)
    lathe('body',[(0,.04),(.22,.04),(.23,.08),(.27,.86),(.255,.86),(.215,.09),(0,.09)],P,seg=72,ribs=6,depth=.012)
    for z,r in ((.12,.24),(.83,.275)):
        lathe('band',[(r-.015,z-.025),(r+.006,z-.02),(r+.006,z+.02),(r-.015,z+.025)],I)
    lathe('base',[(0,0),(.2,0),(.2,.045),(0,.045)],I)
    for a in range(3):
        t=math.tau*a/3; box('post',(.025,.025,.16),(.255*math.cos(t),.255*math.sin(t),.93),I)
    lathe('lid',[(0,.99),(.29,.99),(.30,1.01),(.24,1.06),(.12,1.095),(0,1.105)],P)
def clump(name,blades,radius,hmin,hmax):
    M=mat('grass',grass,.75,0,None,True)
    bm=bmesh.new(); uv=bm.loops.layers.uv.new()
    for _ in range(blades):
        r=radius*math.sqrt(random.random()); a=random.random()*math.tau
        base=Vector((r*math.cos(a),r*math.sin(a),0))
        h=random.uniform(hmin,hmax); w=random.uniform(.007,.013)
        d=a+random.uniform(-1,1); lean=Vector((math.cos(d),math.sin(d),0))*random.uniform(.15,.55)*h
        side=Vector((-math.sin(d),math.cos(d),0))
        rows=[]; N=5
        for i in range(N+1):
            t=i/N; c=base+lean*t*t+Vector((0,0,h*(t-.18*t*t)))
            ww=w*(1-t**1.6)+.0006
            rows.append((bm.verts.new(c-side*ww),bm.verts.new(c+side*ww),t))
        u=random.random()*.9
        for i in range(N):
            a0,b0,t0=rows[i]; a1,b1,t1=rows[i+1]
            f=bm.faces.new((a0,b0,b1,a1)); f.smooth=True
            for l,q in zip(f.loops,[(u,t0),(u+.08,t0),(u+.08,t1),(u,t1)]): l[uv].uv=q
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(M); link(bpy.data.objects.new(name,me))

def export(name):
    o=join(name)
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb',export_format='GLB',export_yup=True)
    o.data.calc_loop_triangles(); print(name,len(o.data.loop_triangles),'tris',[round(d,2) for d in o.dimensions])
for n,fn in [('park_bench',bench),('dustbin',dustbin),('grass_clump',lambda:clump('g',140,.14,.18,.42))]:
    reset(); fn(); export(n)
# preview render
reset()
def imp(n,loc):
    bpy.ops.import_scene.gltf(filepath=f'{OUT}/{n}.glb')
    o=bpy.context.selected_objects[0]; o.location=loc; return o
imp('park_bench',(-.35,0,0)); imp('dustbin',(1.05,.05,0))
g0=imp('grass_clump',(0,0,-5))
for i in range(170):
    c=g0.copy(); link(c); c.location=(random.uniform(-1.9,1.9),random.uniform(-.75,1.1),0)
    if -1.3<c.location.x<.6 and -.3<c.location.y<.4: c.scale=(.5,.5,.35)
    else: c.scale=(.8,.8,random.uniform(.35,.75))
    c.rotation_mode='XYZ'; c.rotation_euler=(0,0,random.random()*6.28)
bpy.ops.mesh.primitive_plane_add(size=40)
gm=bpy.data.materials.new('soil'); gm.use_nodes=True; gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.07,.075,.025,1)
bpy.context.object.data.materials.append(gm)
sc=bpy.context.scene
cam=link(bpy.data.objects.new('c',bpy.data.cameras.new('c'))); cam.location=(1.5,-3.6,1.7); cam.data.lens=50
cam.rotation_euler=(Vector((.1,0,.45))-cam.location).to_track_quat('-Z','Y').to_euler(); sc.camera=cam
sun=link(bpy.data.objects.new('s',bpy.data.lights.new('s','SUN'))); sun.data.energy=4; sun.data.angle=.05; sun.rotation_euler=(.8,.2,-.6)
sc.world=bpy.data.worlds.new('w'); sc.world.use_nodes=True
bg=sc.world.node_tree.nodes['Background']; bg.inputs[0].default_value=(.45,.6,.85,1); bg.inputs[1].default_value=.8
sc.render.engine='CYCLES'; sc.cycles.samples=64; sc.cycles.use_denoising=True
sc.render.resolution_x=1400; sc.render.resolution_y=900; sc.render.filepath=f'{OUT}/preview.png'
bpy.ops.render.render(write_still=True)
