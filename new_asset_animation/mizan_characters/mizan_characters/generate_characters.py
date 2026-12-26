import bpy, bmesh, math, os
from mathutils import Vector, Matrix, Quaternion
OUT=os.path.dirname(os.path.abspath(__file__))
V=Vector
def srgb(h):
    f=lambda c: c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
    return tuple(f(int(h[i:i+2],16)/255) for i in (0,2,4))+(1,)
def mat(name,h):
    M=bpy.data.materials.get(name)
    if M: return M
    M=bpy.data.materials.new(name); M.use_nodes=True
    b=M.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=srgb(h); b.inputs['Roughness'].default_value=.85
    return M
parts=[]
def finish(bm,m,bone,name='p'):
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(m)
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    o.vertex_groups.new(name=bone).add(range(len(me.vertices)),1,'REPLACE'); parts.append(o); return o
def ball(c,s,m,bone,sub=2,cut=None,rx=0):
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1)
    if cut: bmesh.ops.delete(bm,geom=[v for v in bm.verts if not cut(v.co)],context='VERTS')
    R=Matrix.Rotation(rx,3,'X')
    for v in bm.verts: v.co=R@V((v.co.x*s[0],v.co.y*s[1],v.co.z*s[2]))+V(c)
    finish(bm,m,bone)
def tube(a,b,ra,rb,m,bone,seg=8,flat=1.0):
    a,b=V(a),V(b); d=(b-a).normalized()
    x=V((1,0,0)); x=(x-d*x.dot(d)).normalized(); y=d.cross(x)
    bm=bmesh.new(); R=[]
    for p,r in ((a,ra),(b,rb)):
        R.append([bm.verts.new(p+x*math.cos(math.tau*i/seg)*r+y*math.sin(math.tau*i/seg)*r*flat) for i in range(seg)])
    for i in range(seg): bm.faces.new((R[0][i],R[0][(i+1)%seg],R[1][(i+1)%seg],R[1][i]))
    bm.faces.new(R[0][::-1]); bm.faces.new(R[1])
    finish(bm,m,bone)
def limb(a,b,ra,rb,m,bone):
    tube(a,b,ra,rb,m,bone); ball(a,(ra,)*3,m,bone,1); ball(b,(rb,)*3,m,bone,1)

SPEC={
 'child':dict(H=1.30,heads=4.8,sh=.135,hip=.085,th=.050,arm=.036,depth=.70,stoop=0,
   skin='C98A62',hair='2B1B14',top='F2A93B',trim='2F8F9D',pants='35618E',shoe='B4463C'),
 'young_adult':dict(H=1.72,heads=6.8,sh=.185,hip=.095,th=.064,arm=.043,depth=.64,stoop=0,
   skin='C08360',hair='241711',top='3E6FA3',trim='E6E2D8',pants='30343F',shoe='E9E7E2'),
 'adult':dict(H=1.78,heads=6.7,sh=.232,hip=.110,th=.078,arm=.055,depth=.66,stoop=0,
   skin='B87C5A',hair='1F1713',top='6B5A45',trim='CBBB98',pants='45443A',shoe='3A2A20'),
 'elder':dict(H=1.68,heads=6.3,sh=.180,hip=.100,th=.064,arm=.043,depth=.70,stoop=.11,
   skin='B98468',hair='C9C7C2',top='D8CDB5',trim='7A4E45',pants='8A8272',shoe='4E3B30'),
}
def build(age,p):
    bpy.ops.wm.read_factory_settings(use_empty=True); parts.clear()
    H=p['H']; hh=H/p['heads']; S=p['stoop']
    skin,hair,top,trim,pants,shoe=[mat(k,p[k]) for k in ('skin','hair','top','trim','pants','shoe')]
    dark=mat('eyes','1C1412')
    hipz=H*(.43 if age=='child' else .48); neck=H-hh*1.04; chest=hipz+(neck-hipz)*.5
    lean=lambda z: -S*max(0,(z-hipz)/(neck-hipz))**1.6   # forward is -Y
    P=lambda x,z,y=0: V((x,y+lean(z),z))
    sh,hw,d=p['sh'],p['hip'],p['depth']; shz=neck-H*.035
    J={'hips':(P(0,hipz),P(0,hipz+.08),None),'spine':(P(0,hipz+.08),P(0,chest),'hips'),
       'chest':(P(0,chest),P(0,neck),'spine'),'head':(P(0,neck),P(0,H),'chest')}
    for s,k in ((1,'.L'),(-1,'.R')):
        a=P(s*(sh+p['arm']*.35),shz-p['arm']*.7); e=P(s*(sh+p['arm']*1.5),shz-H*.165); w=P(s*(sh+p['arm']*1.9),shz-H*.31,-.02)
        J['upper_arm'+k]=(a,e,'chest'); J['forearm'+k]=(e,w,'upper_arm'+k)
        t=V((s*hw,0,hipz)); kn=V((s*hw,-.012,hipz*.52)); an=V((s*hw,0,H*.045))
        J['thigh'+k]=(t,kn,'hips'); J['shin'+k]=(kn,an,'thigh'+k); J['foot'+k]=(an,an+V((0,-H*.08,-H*.02)),'shin'+k)
    # legs and shoes
    th=p['th']
    for k in ('.L','.R'):
        t,kn,_=J['thigh'+k]; _,an,_=J['shin'+k]
        limb(t,kn,th,th*.78,pants,'thigh'+k)
        if age=='child': limb(kn,an,th*.62,th*.5,skin,'shin'+k)
        else: limb(kn,an,th*.76,th*.6,pants,'shin'+k)
        ball((an.x,-H*.028,H*.028),(th*.82,H*.075,H*.03),shoe,'foot'+k)
    # torso
    waist=sh*(.82 if age=='adult' else .72)
    ball(P(0,hipz),(hw+th*.4,(hw+th*.4)*d*.85,H*.045),pants,'hips')
    tube(P(0,hipz),P(0,chest),waist,waist*1.02,top,'spine',10,d)
    tube(P(0,chest),P(0,shz),waist*1.02,sh,top,'chest',10,d)
    tube(P(0,shz),P(0,neck),sh,sh*.45,top,'chest',10,d)
    ball(P(0,chest),(waist*1.01,waist*d,H*.04),top,'spine')
    # hems: child tunic, adult coat, elder long tunic
    hem={'child':.62,'young_adult':.96,'adult':.72,'elder':.56}[age]*hipz
    tube((0,0,hem),P(0,hipz+.06),(hw+th)*1.24,max(waist*1.05,hw+th*.95),top,'hips',10,d+.08)
    tube((0,0,hem),(0,0,hem+.03),(hw+th)*1.26,(hw+th)*1.25,trim,'hips',10,d+.09)
    # neck and arms
    tube(P(0,neck-.02),P(0,neck+hh*.18),hh*.17,hh*.16,skin,'head')
    for s,k in ((1,'.L'),(-1,'.R')):
        a,e,_=J['upper_arm'+k]; _,w,_=J['forearm'+k]; r=p['arm']
        limb(a,e,r*1.05,r*.88,top,'upper_arm'+k); ball(P(s*sh*.9,shz-r*.6),(r*1.25,r*1.15,r*1.1),top,'chest',2)
        if age=='child': limb(e,w,r*.75,r*.6,skin,'forearm'+k)
        else: limb(e,w,r*.9,r*.7,top,'forearm'+k); tube(w.lerp(e,.1),w,r*.76,r*.74,trim,'forearm'+k)
        ball(w+V((0,0,-r*.8)),(r*.7,r*.8,r*1.15),skin,'forearm'+k)
    # head
    c=P(0,H-hh*.5); hx,hy,hz=hh*.41,hh*.43,hh*.5
    ball(c,(hx,hy,hz),skin,'head')
    for s in (1,-1):
        ball(c+V((s*hx*.38,-hy*.93,hz*.02)),(hh*.04,hh*.025,hh*.055),dark,'head',1)
        ball(c+V((s*hx*.4,-hy*.92,hz*.22)),(hh*.09,hh*.025,hh*.022),hair,'head',1)
        ball(c+V((s*hx*.98,0,-hz*.05)),(hh*.055,hh*.07,hh*.11),skin,'head',1)
    ball(c+V((0,-hy*.98,-hz*.16)),(hh*.055,hh*.07,hh*.08),skin,'head',1)
    ball(c,(hx*1.09,hy*1.09,hz*1.07),hair,'head',3,cut=lambda v: v.z>.5 or (v.y>-.25 and v.z>-.3))
    front=-hy*1.0
    if age=='child':
        for x,a in ((-.5,-.3),(0,0),(.5,.3)):
            ball(c+V((x*hx,-hy*.55,hz*.9)),(hh*.17,hh*.2,hh*.13),hair,'head',1)
    if age=='young_adult':
        ball(c+V((0,-hy*.35,hz*.93)),(hx*.82,hy*.72,hz*.28),hair,'head',2,rx=-.25)
        # open jacket, shirt, backpack
        tube(P(0,hipz+.07,-waist*d*1.09),P(0,chest,-waist*d*1.09),.038,.052,trim,'spine',4,.2); tube(P(0,chest,-waist*d*1.09),P(0,shz-.01,-sh*d*1.04),.052,.06,trim,'chest',4,.2)
        b=P(0,chest+.02,sh*d+.075)
        ball(b,(sh*.78,.095,(neck-hipz)*.36),mat('bag','C4623A'),'chest')
        ball(b+V((0,.07,-.07)),(sh*.55,.05,.09),mat('bag2','8E432A'),'chest')
        for s in (1,-1): tube(P(s*sh*.62,chest-.05,-waist*d*.95),P(s*sh*.55,neck-.02,-sh*d*.55),.022,.022,mat('bag2','8E432A'),'chest',4,.4)
    if age in ('adult','elder'):
        long=age=='elder'
        ball(c+V((0,-hy*.62,-hz*.56)),(hx*.7,hy*.42,hz*(.55 if long else .34)),hair,'head',2)
        ball(c+V((0,front*.99,-hz*.34)),(hx*.34,hh*.04,hh*.045),hair,'head',1)
    if age=='adult':
        for s in (1,-1):   # collar and lapels
            tube(P(s*.03,neck+.005,-sh*d*.5),P(s*.11,neck-.075,-sh*d*.82),.032,.008,trim,'chest',4,.4)
            tube(P(s*.10,neck-.07,-sh*d*.86),P(0,chest-.02,-waist*d*1.02),.022,.012,mat('lapel','554633'),'chest',4,.5)
        tube(P(0,hipz+.06),P(0,hipz+.11),waist*1.05,waist*1.05,mat('belt','2E221A'),'spine',10,d+.03)
    if age=='elder':
        for s in (1,-1):   # shawl
            tube(P(s*sh*.82,neck-.03,0),P(s*sh*.3,chest-.06,-waist*d*1.08),.065,.035,trim,'chest',6,.45)
        tube(P(0,shz-.02),P(0,neck+.02),sh*1.06,sh*.5,trim,'chest',10,d+.08)
        ball(P(0,shz-.07,sh*d*.72),(sh*.9,.05,.17),trim,'chest')
        w=J['forearm.R'][1]+V((0,0,-.05)); wood=mat('stick','5A3A22')
        tube((w.x-.03,w.y-.09,0),(w.x,w.y,w.z+.02),.014,.018,wood,'forearm.R',6)
        tube((w.x,w.y,w.z+.02),(w.x,w.y+.07,w.z+.02),.018,.018,wood,'forearm.R',6)
    # rig
    arm=bpy.data.armatures.new('Skeleton'); rig=bpy.data.objects.new('Skeleton',arm)
    bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    arm.edit_bones.new('root').tail=(0,0,.1)
    for n,(h,t,par) in J.items():
        b=arm.edit_bones.new(n); b.head=h; b.tail=t; b.parent=arm.edit_bones[par or 'root']
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]; bpy.ops.object.join()
    body=bpy.context.view_layer.objects.active; body.name=age; body.parent=rig
    body.modifiers.new('rig','ARMATURE').object=rig
    animate(rig,age,H)
    return rig,body
def animate(rig,age,H):
    rig.animation_data_create(); bpy.context.scene.render.fps=30
    amp={'child':1.15,'young_adult':1.0,'adult':.85,'elder':.5}[age]
    cyc={'child':22,'young_adult':30,'adult':34,'elder':46}[age]
    def rot(n,a,f):
        pb=rig.pose.bones[n]; R=pb.bone.matrix_local.to_quaternion()
        pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=R.inverted()@Quaternion((1,0,0),a)@R
        pb.keyframe_insert('rotation_quaternion',frame=f)
    def bob(z,f):
        pb=rig.pose.bones['hips']; pb.location=pb.bone.matrix_local.to_3x3().inverted()@V((0,0,z)); pb.keyframe_insert('location',frame=f)
    for name,length in (('idle_loop',90),('walk_loop',cyc)):
        act=bpy.data.actions.new(name); rig.animation_data.action=act
        for i in range(17):
            f=1+length*i/16; t=math.tau*i/16
            for pb in rig.pose.bones: pb.location=(0,0,0); pb.rotation_quaternion=(1,0,0,0)
            walk=name=='walk_loop'
            bob((abs(math.cos(t))-.6)*H*.018*amp if walk else math.sin(t)*H*.003,f)
            rot('chest',math.sin(t)*(.01 if walk else .018),f); rot('head',-math.sin(t)*.012,f); rot('spine',.03*amp if walk else 0,f)
            for s,k in ((1,'.L'),(-1,'.R')):
                sw=math.sin(t)*s if walk else 0
                stick=age=='elder' and k=='.R'
                rot('thigh'+k,-sw*.5*amp,f)                       # negative X swings forward
                knee=max(0,math.cos(t)*s)*.9*amp if walk else 0
                rot('shin'+k,knee,f); rot('foot'+k,0,f)
                rot('upper_arm'+k,sw*.45*amp*(.15 if stick else 1),f)
                rot('forearm'+k,-(.2*amp if walk and not stick else .03),f)
        tr=rig.animation_data.nla_tracks.new(); tr.name=name; st=tr.strips.new(name,1,act)
        rig.animation_data.action=None; tr.mute=True

    # action clips: (time in seconds, pose). Angles in radians; negative swings a limb forward
    L=J_len=H*(.43 if age=='child' else .48)-H*.045
    def pose(crouch=0,bend=0,head=0,la=0,le=0,ra=0,re=0,lt=None,ls=None,rt=None,rs=None):
        d=dict(crouch=crouch,bend=bend,head=head,la=la,le=le,ra=ra,re=re)
        d.update(lt=-crouch if lt is None else lt, ls=2*crouch if ls is None else ls,
                 rt=-crouch if rt is None else rt, rs=2*crouch if rs is None else rs)
        return d
    old=age=='elder'
    def clip(name,keys):
        act=bpy.data.actions.new(name); rig.animation_data.action=act
        for sec,q in keys:
            f=1+round(sec*30)
            for pb in rig.pose.bones: pb.location=(0,0,0); pb.rotation_quaternion=(1,0,0,0)
            c=q['crouch']; air=q['lt']!=-c
            bob(0 if air else -L*(1-math.cos(c)),f)
            rot('spine',q['bend']*.6,f); rot('chest',q['bend']*.4,f); rot('head',q['head'],f)
            rot('upper_arm.L',q['la'],f); rot('forearm.L',q['le'],f)
            # the elder's right hand keeps the stick upright
            rot('upper_arm.R',-q['bend'] if old else q['ra'],f); rot('forearm.R',0 if old else q['re'],f)
            for k,a,b in (('.L',q['lt'],q['ls']),('.R',q['rt'],q['rs'])):
                rot('thigh'+k,a,f); rot('shin'+k,b,f); rot('foot'+k,0 if air else -c,f)
        tr=rig.animation_data.nla_tracks.new(); tr.name=name; tr.strips.new(name,1,act); tr.mute=True
        rig.animation_data.action=None
    k=.45 if old else 1.0
    clip('jump',[(0,pose()),(.08,pose(crouch=.45*k,bend=.2,la=.5,ra=.5)),
        (.22,pose(la=-2.2*k,ra=-2.2*k,le=-.3,re=-.3)),
        (.45,pose(la=-1.2*k,ra=-1.2*k,le=-.6,re=-.6,lt=-.8*k,ls=1.3*k,rt=-.3*k,rs=.9*k))])
    clip('land',[(0,pose(crouch=.2)),(.1,pose(crouch=.7*k,bend=.3*k,la=-.4,ra=-.4)),(.35,pose())])
    clip('interact',[(0,pose()),(.3,pose(bend=.15,la=-1.35,le=-.15)),(.45,pose(bend=.2,la=-1.2,le=-.35)),
        (.6,pose(bend=.15,la=-1.35,le=-.15)),(.95,pose())])
    low=pose(crouch=1.15 if not old else .6,bend=.75 if not old else .9,head=-.35,la=-1.1,le=-.15,ra=-.3,re=-.3)
    clip('pick_up',[(0,pose()),(.5,low),(.75,low),(1.3,pose())])
    clip('talk_loop',[(0,pose(la=-.2,le=-.9)),(.5,pose(head=.08,la=-.45,le=-1.2,ra=-.1,re=-.4)),
        (1.0,pose(head=-.03,la=-.15,le=-.8,ra=-.35,re=-1.0)),(1.5,pose(head=.07,la=-.3,le=-1.0)),(2.0,pose(la=-.2,le=-.9))])
    # run cycle
    act=bpy.data.actions.new('run_loop'); rig.animation_data.action=act
    length=round(cyc*.7)
    for i in range(17):
        f=1+length*i/16; t=math.tau*i/16
        for pb in rig.pose.bones: pb.location=(0,0,0); pb.rotation_quaternion=(1,0,0,0)
        bob((abs(math.sin(t))-.5)*H*.04*k,f)
        rot('spine',.22*k,f); rot('chest',.05,f); rot('head',-.12*k,f)
        for s,n in ((1,'.L'),(-1,'.R')):
            sw=math.sin(t)*s; stick=old and n=='.R'
            rot('thigh'+n,-(sw*.85+.1)*k,f); rot('shin'+n,(.25+1.4*max(0,math.cos(t)*s))*k,f); rot('foot'+n,0,f)
            rot('upper_arm'+n,(-.2 if stick else sw*.9*k),f); rot('forearm'+n,(0 if stick else -1.4*k),f)
    tr=rig.animation_data.nla_tracks.new(); tr.name='run_loop'; tr.strips.new('run_loop',1,act); tr.mute=True
    rig.animation_data.action=None
    for tr in rig.animation_data.nla_tracks: tr.mute=False
    for pb in rig.pose.bones: pb.location=(0,0,0); pb.rotation_quaternion=(1,0,0,0)

for age,p in SPEC.items():
    rig,body=build(age,p)
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{age}.glb',export_format='GLB',export_yup=True,export_animation_mode='NLA_TRACKS')
    body.data.calc_loop_triangles()
    print('RESULT',age,len(body.data.loop_triangles),'tris',round(max(v.co.z for v in body.data.vertices),2),'m')

def render(path,anim,frame,yaw):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
    for i,age in enumerate(SPEC):
        bpy.ops.import_scene.gltf(filepath=f'{OUT}/{age}.glb')
        rig=[o for o in bpy.context.selected_objects if o.type=='ARMATURE'][0]
        rig.rotation_mode='XYZ'; rig.location=((i-1.5)*.95,0,0); rig.rotation_euler=(0,0,yaw)
        ad=rig.animation_data; ad.action=None
        for tr in ad.nla_tracks: tr.mute=not tr.name.startswith(anim)
        for o in bpy.context.selected_objects:
            if o.name.startswith('Icosphere'): o.hide_render=True
    sc.frame_set(frame)
    bpy.ops.mesh.primitive_plane_add(size=40); bpy.context.object.data.materials.append(mat('floor','CDB694'))
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam
    cam.location=(0,-7,1.6); cam.data.lens=62; cam.rotation_euler=(V((0,0,.85))-cam.location).to_track_quat('-Z','Y').to_euler()
    sun=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); sc.collection.objects.link(sun); sun.data.energy=3; sun.rotation_euler=(.8,.1,-.5)
    sc.world=bpy.data.worlds.new('w'); sc.world.use_nodes=True
    bg=sc.world.node_tree.nodes['Background']; bg.inputs[0].default_value=(.75,.7,.65,1); bg.inputs[1].default_value=.7
    sc.render.engine='CYCLES'; sc.cycles.samples=40; sc.cycles.use_denoising=True
    sc.view_settings.view_transform='Standard'
    sc.render.resolution_x=1400; sc.render.resolution_y=800; sc.render.filepath=path
    bpy.ops.render.render(write_still=True)
render(f'{OUT}/lineup.png','idle',1,.3)
for n,fr in (('run',5),('jump',15),('interact',10),('pick_up',20)):
    render(f'/tmp/pose_{n}.png',n,fr,1.1)
