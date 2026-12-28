import bpy,math,random,os,sys,json
# Run: blender -b -P scenes3d.py -- <clay|desa|voksel|balon|neon> <dark|light> <output folder>
name,mode,out=sys.argv[-3:]
LIGHT={'clay':{'#0c2434':'#efdfc9','#0a1c29':'#e6d0b2','#0d2230':'#d8bb96'},
 'voksel':{'#141d38':'#cbe2f9','#0c1226':'#a9cdf0','#101831':'#b8d6f3'},
 'desa':{'#0d3045':'#c4e6f7','#0c2a1c':'#b2dc99'},
 'balon':{'#380a25':'#fbd5e3','#2c081c':'#f7bcd2'},
 'neon':{'#241a2b':'#e2d6ea','#33232f':'#d9cbe4','#291d2c':'#cfbfdd','#120d16':'#b5a2c6','#0e0a14':'#c3b0d6'}}[name] if mode=='light' else {}
random.seed(11)
groups=[]; seen=set()
def mark(n,*anims,pivot=None):
    '''Everything created since the last mark belongs to the moving part n, or to the still picture (None).'''
    new=[o for o in sc.objects if o.name not in seen]; seen.update(o.name for o in new)
    new=[o for o in new if o.type in('MESH','CURVE')]
    if n: groups.append((n,new,anims,pivot))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
def P(x,y,z=0): return ((x-178)/100,z,(113-y)/100)   # widget pixels -> scene, z<0 is nearer
def lin(h): 
    h=LIGHT.get(h,h)
    c=[int(h[i:i+2],16)/255 for i in(1,3,5)]; return [v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in c]+[1]
def mat(h,r=.55):
    m=bpy.data.materials.new(h); m.use_nodes=True; n=m.node_tree; b=n.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=lin(h); b.inputs['Roughness'].default_value=r
    t=n.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=9; u=n.nodes.new('ShaderNodeBump'); u.inputs['Strength'].default_value=.12; u.inputs['Distance'].default_value=.03
    n.links.new(t.outputs['Fac'],u.inputs['Height']); n.links.new(u.outputs['Normal'],b.inputs['Normal']); return m
def fin(h,smooth=True,sub=0,bev=0):
    o=bpy.context.object; o.data.materials.append(mat(h))
    if bev: b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=5
    if sub: s=o.modifiers.new('s','SUBSURF'); s.levels=s.render_levels=sub
    if smooth: bpy.ops.object.shade_smooth()
    return o
def ball(x,y,r,h,z=0,s=(1,1,1),rot=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=24,radius=r/100,location=P(x,y,z)); o=fin(h); o.scale=s; o.rotation_euler=(0,rot,0); return o
def box(x,y,w,hh,d,h,z=0,bev=.03,rot=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=P(x,y,z)); o=bpy.context.object; o.scale=(w/100,d/100,hh/100); bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); fin(h,bev=bev); o.rotation_euler=(0,rot,0); return o
def tor(x,y,R,r,h,z=0,rot=(math.pi/2,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=72,minor_segments=20,major_radius=R/100,minor_radius=r/100,location=P(x,y,z),rotation=rot); return fin(h)
def cone(x,y,r,l,h,z=0,rot=(0,0,0),v=48,r2=0):
    bpy.ops.mesh.primitive_cone_add(vertices=v,radius1=r/100,radius2=r2/100,depth=l/100,location=P(x,y,z),rotation=rot); return fin(h,bev=.02)
def area(loc,size,e,col=(1,1,1)):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=size; l.color=col; o=bpy.data.objects.new('l',l); o.location=loc; sc.collection.objects.link(o)
    d=o.constraints.new('TRACK_TO'); t=bpy.data.objects.new('t',None); sc.collection.objects.link(t); d.target=t; d.track_axis='TRACK_NEGATIVE_Z'; d.up_axis='UP_Y'

def gloss(o,r=.12,metal=0,coat=1):
    b=o.data.materials[0].node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=r; b.inputs['Metallic'].default_value=metal; b.inputs['Clearcoat'].default_value=coat
    for n in list(o.data.materials[0].node_tree.nodes):
        if n.type=='BUMP': n.inputs['Strength'].default_value=0
    return o
def prism(x,y,w,h,d,c,z=0):
    me=bpy.data.meshes.new('p'); a,b,e=w/200,h/100,d/200
    me.from_pydata([(-a,-e,0),(a,-e,0),(0,-e,b),(-a,e,0),(a,e,0),(0,e,b)],[],[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)]); o=bpy.data.objects.new('p',me); o.location=P(x,y,z); sc.collection.objects.link(o); bpy.context.view_layer.objects.active=o; return fin(c,smooth=False,bev=.025)
def curve(polys,x,y,s,c,z=0,ext=.02,bev=.07,rot=0,cyc=True,fill='BOTH'):
    cu=bpy.data.curves.new('c','CURVE'); cu.dimensions='2D' if fill else '3D'
    if fill: cu.fill_mode=fill
    cu.bevel_depth=bev; cu.bevel_resolution=8; cu.extrude=ext; cu.resolution_u=24
    for p in polys:
        sp=cu.splines.new('BEZIER'); sp.bezier_points.add(len(p)-1); sp.use_cyclic_u=cyc
        for b,q in zip(sp.bezier_points,p): b.co=(q[0]*s/100,-q[1]*s/100,0); b.handle_left_type=b.handle_right_type='AUTO' if len(q)<3 else 'VECTOR'
    o=bpy.data.objects.new('c',cu); o.location=P(x,y,z); o.rotation_euler=(math.pi/2,rot,0); sc.collection.objects.link(o); cu.materials.append(mat(c)); return o
HEART=[[(0,-10),(12,-20),(25,-8),(16,10),(0,26,1),(-16,10),(-25,-8),(-12,-20)]]
FISH=[[(26,0),(12,-12),(-8,-10),(-18,-2),(-32,-13),(-27,0),(-32,13),(-18,2),(-8,10),(12,12)]]
STAR=[[(math.sin(i*math.pi/5)*(24 if i%2==0 else 12.5),-math.cos(i*math.pi/5)*(24 if i%2==0 else 12.5)) for i in range(10)]]
if name=='clay':
    box(178,113,760,400,10,'#0c2434',z=.75,bev=0)                       # wall
    box(178,226,700,92,150,'#0a1c29',z=0,bev=.05)                       # shelf
    # padded ring behind the cat
    tor(62,48,46,12,'#f08a86',z=.35); ball(62,48,40,'#f7d9a8',z=.55,s=(1,.35,1))
    box(50,92,176,19,60,'#0d2230',z=.25,bev=.06)                      # mound under the cat
    mark(None)
    ball(170,157,20,'#ef6a4c',z=-.1)
    random.seed(3)
    for i in range(15): tor(170,157,19.4,1.9,'#f58467' if i%2 else '#e2583b',z=-.1,rot=(random.uniform(0,3.1),random.uniform(0,3.1),random.uniform(0,3.1)))
    mark('yarn','sway 16 4.4','bob 4 0 4.4')
    ball(224,140,21,'#f6b93f',z=-.05,s=(1.12,.55,.78),rot=-.12)
    cone(197,143,12,15,'#ee8f2d',z=-.05,rot=(0,math.pi/2-.12,0)).scale=(1,.4,1)
    cone(222,122,8,13,'#ee8f2d',z=-.05,rot=(0,.5,0)).scale=(1,.4,1)
    ball(222,144,7,'#ffd27a',z=-.13,s=(1.2,.5,.8),rot=.3)
    ball(237,135,4.6,'#ffffff',z=-.15); ball(238.3,135,2.7,'#1c2430',z=-.18)
    for x in(214,232): cone(x,171,2.2,28,'#8b5a3c',z=0,r2=2.2)
    box(223,176,36,5,30,'#8b5a3c',bev=.02)
    mark('fish','sway 4 2.6',pivot=(223,178))
    box(274,157,28,38,26,'#f4f1e8',z=-.05,bev=.03); 
    bpy.ops.mesh.primitive_cylinder_add(vertices=3,radius=.175,depth=.26,location=P(274,133,-.05),rotation=(math.pi/2,0,0)); o=fin('#4aa7d8',smooth=False,bev=.015); o.scale=(1,1.0,1); o.rotation_euler=(math.pi/2,math.pi/2*0,0)
    box(274,122,20,6,5,'#f4f1e8',z=-.05,bev=.015); box(274,164,28.6,10,26.6,'#4aa7d8',z=-.05,bev=.02)
    ball(274,150,4.6,'#f08a86',z=-.18,s=(1.1,.4,.9))
    for dx,dy in((-5,-5),(0,-7.5),(5,-5)): ball(274+dx,150+dy,2,'#f08a86',z=-.18,s=(1,.5,1))
    mark(None)
    cone(304,171,8,15,'#ef6a4c',z=-.1,r2=10); ball(304,150,8,'#4fae78',z=-.1,s=(1,1,1.6)); ball(295,150,3.6,'#4fae78',z=-.1,s=(1,1,1.6)); ball(312,146,3.6,'#4fae78',z=-.1,s=(1,1,1.6)); ball(304,136,3.4,'#f7a6b4',z=-.12)
    mark('cactus','sway 4 3.2',pivot=(304,176))
    area((-2.4,-3.4,3),1.6,250,(1,.93,.84)); area((3,-3.5,.6),3,60,(.75,.88,1))
    amb=.45
warm=(1,.93,.84); cool=(.75,.88,1)
if name=='desa':
    box(178,113,760,400,10,'#0d3045',z=.95,bev=0); box(178,227,700,92,190,'#0c2a1c',z=0,bev=.08)
    mark(None); ball(62,46,45,'#ffc44d',z=.5,s=(1,.3,1)); mark('sun','beat 1.05 5')
    for x,y,r in((8,64,17),(24,54,16),(4,48,12)): ball(x,y,r,'#fff1dc',z=.2,s=(1,.7,1))
    mark('c1','bob 5 0 6')
    for x,y,r in((106,62,17),(122,68,13),(118,54,12)): ball(x,y,r,'#fff1dc',z=.2,s=(1,.7,1))
    mark('c2','bob -5 0 7')
    box(50,93,178,20,70,'#0c2a1c',z=.2,bev=.08)
    ball(180,190,46,'#3f9a55',z=.3,s=(1.1,.7,.8)); ball(262,192,52,'#56b266',z=.35,s=(1.1,.7,.8)); ball(222,190,34,'#74c66f',z=.1,s=(1.5,.7,.62))
    def house(x,y,w,h,wall,roof,z):
        box(x,y,w,h,26,wall,z=z,bev=.025); prism(x,y-h/2+1,w+10,h*.72,34,roof,z=z); box(x-w*.2,y+h*.2,w*.26,h*.58,4,'#7a4a2c',z=z-.13,bev=.015); box(x+w*.22,y,w*.26,w*.26,4,'#ffe08a',z=z-.13,bev=.012)
    house(212,157,30,24,'#fff1dc','#e4573d',-.12); house(262,146,24,20,'#ffd9b8','#3a86b8',.0); box(222,131,6,12,6,'#c9573f',z=-.02,bev=.015)
    for x,y,r,c in((168,146,12,'#2f8a55'),(182,152,8,'#4fae62'),(288,146,11,'#2f8a55'),(240,161,7,'#ef7f8e'),(302,158,8,'#4fae62')): 
        cone(x,y+r+5,2.4,14,'#8b5a3c',z=.02,r2=2); ball(x,y,r,c,z=0,s=(1,.8,1.15))
    mark(None)
    for x,y,r in((226,113,6),(234,110,8),(243,113,6)): ball(x,y,r,'#fff1dc',z=.1)
    mark('c3','bob 12 0 9')
    for x,y,r in((290,120,5),(297,118,6.5),(305,121,5)): ball(x,y,r,'#fff1dc',z=.1)
    mark('c4','bob -13 0 8')
    ball(188,170,5.5,'#fff8ec',z=-.35,s=(1.3,1,1)); ball(195,167.5,3,'#3b2a24',z=-.4); mark('sheep','path 3 0 0 4 -7 8 0 8 0 4 -5')
    area((-2.4,-3.6,3),1.4,230,warm); area((3,-3.5,.8),3,55,cool); amb=.4
if name=='voksel':
    box(178,113,760,400,10,'#141d38',z=1.6,bev=0); box(178,227,700,92,120,'#0c1226',z=0,bev=.03)
    q=9.6
    for i in range(-5,6):
        for j in range(-5,6):
            if i*i+j*j<27: box(62+i*q,48+j*q,q-.5,q-.5,q,'#ff8f5a' if (i+j)%5==0 else '#ffb84d' if j<1 else '#ff7a5c',z=.55-random.random()*.09,bev=.008)
    for i in range(-6,14):
        box(i*q+3,92,q-.4,18,40,'#0c1226' if i%2 else '#101831',z=.2,bev=.008)
    mark(None)
    root=bpy.data.objects.new('r',None); sc.collection.objects.link(root); g=.077
    def v(i,j,k,c,s=1):
        bpy.ops.mesh.primitive_cube_add(size=g*s*.985,location=(i*g,j*g,k*g)); o=fin(c,smooth=False,bev=.006); o.parent=root
    for i in range(-6,7):
        for j in range(-6,7):
            if abs(i)+abs(j)>10: continue
            w=(i>1 and j<0 and i+(-j)>4)
            v(i,j,0,'#39b7d8' if w else random.choice(['#5cc45a','#6ad062','#52b653'])); 
            if abs(i)+abs(j)<9 : v(i,j,-1,'#9a5f38')
            if abs(i)+abs(j)<5 : v(i,j,-2,'#7f4b2c')
    for i in range(-1,3):
        for j in range(1,5):
            for k in range(1,4):
                if i in(-1,2) or j in(1,4): v(i,j,k,'#ffd36b' if (k==2 and ((j==1 and i==1)or(i==-1 and j==3))) else '#7a4a2c' if (j==1 and i==0 and k<3) else '#fff0d8')
    for l in range(3):
        for i in range(-2+l,4-l):
            for j in range(0,6): v(i,j,4+l,'#e8503f' if (i+l)%2 else '#d64436')
    for k in range(1,4): v(-4,-1,k,'#7a4a2c')
    for i in range(-6,-1):
        for j in range(-3,2):
            for k in range(4,7):
                if abs(i+4)+abs(j+1)+max(0,k-5)<4 and not(k==6 and abs(i+4)+abs(j+1)>1): v(i,j,k,random.choice(['#2f9e5a','#3fb56a']))
    for i,j,c in((-1,-3,'#ff6f91'),(1,-5,'#ffd23f'),(-3,-5,'#ff6f91'),(5,3,'#ffd23f')): v(i,j,1,c,.6)
    for i,j,k,c in((3,-3,1,'#fff'),(4,-3,1,'#fff'),(4,-3,2,'#fff'),(5,-3,2,'#ff9a3c')): v(i,j,k,c+'fff' if len(c)==4 else c,.8)
    root.location=P(228,146,-.2); root.rotation_euler=(math.radians(28),0,0); root.rotation_mode='XYZ'
    piv=bpy.data.objects.new('t',None); sc.collection.objects.link(piv)
    root.rotation_euler=(0,0,math.radians(40)); piv.location=root.location; root.location=(0,0,0); root.parent=piv; piv.rotation_euler=(math.radians(30),0,0); mark('island','bob 0 -5 4.6','sway 1.5 6')
    area((-2.4,-3.4,3),1.2,210,warm); area((3,-3.2,1),2.5,60,cool); amb=.5
if name=='balon':
    box(178,113,760,400,10,'#380a25',z=.9,bev=0); box(178,227,700,92,150,'#2c081c',z=0,bev=.08); box(50,93,178,20,60,'#2c081c',z=.25,bev=.08)
    mark(None)
    gloss(curve(HEART,62,42,1.85,'#ff5f8f',z=.6,bev=.15,ext=.03)); mark('love','beat 1.06 1.3')
    gloss(curve(HEART,161,138,.5,'#ff5f8f',z=-.1,bev=.07,rot=-.25)); mark('heart','beat 1.12 1.3','bob 0 -3 3.4'); gloss(curve(FISH,214,140,.86,'#ffb52e',z=-.15,bev=.075,rot=-.12)); gloss(ball(228,135,3.2,'#2a1020',z=-.32)); mark('fish','bob 4 -3 3.8','sway 4 2.4')
    gloss(curve(STAR,264,132,.62,'#48d1c0',z=-.1,bev=.07,rot=.25)); mark('star','sway 14 3.6')
    gloss(ball(296,157,11.5,'#fff0e0',z=-.1,s=(1.15,.7,.95)))
    for dx,dy in((-13,-11),(-5,-18),(6,-18),(14,-11)): gloss(ball(296+dx,155+dy,5,'#fff0e0',z=-.1,s=(1,.8,1.2)))
    mark('paw','bob 0 -4 3','sway 5 4')
    for x,y,r,c in((184,167,8,'#48d1c0'),(243,166,10,'#ff5f8f'),(262,170,6,'#ffb52e'),(153,168,7,'#ffb52e'),(238,113,4,'#fff0e0'),(190,116,4.5,'#ffb52e'),(290,114,4,'#ff5f8f'),(10,20,6,'#48d1c0'),(114,22,7,'#ffb52e'),(8,68,8,'#ffb52e'),(118,66,6,'#48d1c0')): gloss(ball(x,y,r,c,z=.05))
    mark(None)
    area((-2.2,-3.2,2.6),.9,190,(1,1,1)); area((2.6,-3,1.8),.7,80,(1,.85,.9)); area((0,-3.5,-2),2.5,25,cool); amb=.45
if name=='neon':
    box(178,113,760,400,10,'#241a2b',z=.3,bev=0); m=bpy.context.object.data.materials[0]; n=m.node_tree; b=n.nodes['Principled BSDF']
    br=n.nodes.new('ShaderNodeTexBrick'); tc=n.nodes.new('ShaderNodeTexCoord'); mp=n.nodes.new('ShaderNodeMapping'); mp.inputs['Rotation'].default_value=(math.pi/2,0,0); n.links.new(tc.outputs['Object'],mp.inputs['Vector']); n.links.new(mp.outputs['Vector'],br.inputs['Vector'])
    br.inputs['Scale'].default_value=2.6; br.inputs['Mortar Size'].default_value=.018; br.inputs['Color1'].default_value=lin('#33232f'); br.inputs['Color2'].default_value=lin('#291d2c'); br.inputs['Mortar'].default_value=lin('#120d16'); n.links.new(br.outputs['Color'],b.inputs['Base Color'])
    bu=n.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=.5; bu.inputs['Distance'].default_value=.03; bu.invert=True; n.links.new(br.outputs['Fac'],bu.inputs['Height']); n.links.new(bu.outputs['Normal'],b.inputs['Normal'])
    box(178,227,700,92,60,'#0e0a14',z=.2,bev=.02); box(50,93,176,20,40,'#0e0a14',z=.1,bev=.03)
    def em(o,c,e):
        m=o.data.materials[0]; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(0,0,0,1); b.inputs['Emission'].default_value=lin(c); b.inputs['Emission Strength'].default_value=e; return o
    def tube(p,x,y,s,c,e=2.6,w=.016,cyc=True,rot=0): return em(curve(p,x,y,s,'#ffffff',z=.12,ext=0,bev=w,cyc=cyc,fill=None,rot=rot),c,e)
    mark(None); em(tor(62,48,52,2,'#ffffff',z=.18),'#ff3d81',2.6); mark('ring1','flicker 7'); em(tor(62,48,45,1.4,'#ffffff',z=.18),'#ffb23d',2.2); mark('ring2','blink .35 3.2')
    tube(FISH,198,140,1.05,'#27d9f5'); tube([[(6,-11),(2,0),(6,11)]],198,140,1.05,'#27d9f5',cyc=False,w=.012); em(ball(213,136,2.4,'#ffffff',z=.1),'#ffffff',3); mark('fish','flicker 9@2','bob 3 0 5')
    for k,dx in enumerate((0,9)): tube([[(0,-4),(4,0),(0,4),(-4,0)]],236+dx,128-k*8,.7,'#ffffff',w=.01,e=2); mark(f'b{k}',f'blink 0 1.8@{k*.6}')
    tube([[(0,-7),(10,3),(9,11),(0,9),(-9,11),(-10,3)]],280,152,1.15,'#ff3d81')
    for dx,dy in((-17,-5),(-7,-16),(7,-16),(17,-5)): tube([[(0,-5),(4,0),(0,5),(-4,0)]],280+dx,150+dy,1.05,'#ffb23d',w=.013)
    mark('paw','blink .25 2.6')
    tube([[(-80,0),(80,0)]],226,172,.98,'#ffb23d',cyc=False,w=.012,e=2); mark('line','flicker 11@5')
    area((-1,-4,3),2,14 if mode=='dark' else 60,cool); amb=.12 if mode=='dark' else .5
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.6,.75,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=amb
if mode=='light' and name!='neon':
    # Daylight: soft light from everywhere, so the wall behind the text stays bright and even.
    w.node_tree.nodes['Background'].inputs[0].default_value=(.95,.97,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.95
    for l in bpy.data.lights: l.energy*=.4
c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=3.82; o=bpy.data.objects.new('c',c); o.location=(.13,-6,0); o.rotation_euler=(math.pi/2,0,0); sc.collection.objects.link(o); sc.camera=o
sc.render.engine='CYCLES'; sc.cycles.samples=40; sc.cycles.use_denoising=True
try: sc.cycles.denoiser='OPENIMAGEDENOISE'
except Exception as e: print(e)
sc.render.resolution_x=1146; sc.render.resolution_y=678; sc.view_settings.view_transform='Standard'
moving={o.name for _,obs,_,_ in groups for o in obs}
shapes=[o for o in sc.objects if o.type in('MESH','CURVE')]
def render(file,visible):
    # Hidden parts still cast light and shadow, so each picture fits the others.
    for o in shapes: o.visible_camera=o.name in visible
    sc.render.filepath=os.path.join(out,file); bpy.ops.render.render(write_still=True)
render(f'{name}-{mode}.png',{o.name for o in shapes}-moving)
sc.render.film_transparent=True; sc.render.image_settings.color_mode='RGBA'
for n,obs,_,_ in groups: render(f'{name}-{mode}-{n}.png',{o.name for o in obs})
json.dump([[n,a,p] for n,_,a,p in groups],open(os.path.join(out,name+'.json'),'w'))
