import bpy,bmesh,json,math,sys,time
import numpy as np
from mathutils import Matrix
S=__import__('os').environ['PIECES']+'/'
test=len(sys.argv)>1 and sys.argv[1]=='test'
t0=time.time()
z=np.load('/home/user/painted-map/projects/neudorf2_0p05m/maptiles/chunks/0_0/scene.npz')
bpy.ops.wm.open_mainfile(filepath=S+'n2/south/scene.blend')
D=bpy.data;sc=bpy.context.scene
print('spaces',{n.transform_space for g in D.node_groups if g.name.startswith('inst_') for n in g.nodes if n.type=='OBJECT_INFO'})
hid=set(o.name for o in D.collections['protos'].objects)
obs=[o for o in D.objects if o.type=='MESH' and o.name not in hid]
co={}
for o in obs:
    c=np.zeros(len(o.data.vertices)*3,np.float32);o.data.vertices.foreach_get('co',c);co[o.name]=c.reshape(-1,3)
def faces_mid(o):
    n=len(o.data.polygons);c=np.zeros(n*3,np.float32);o.data.polygons.foreach_get('center',c);return c.reshape(-1,3)
fm={n:faces_mid(D.objects[n]) for n in('houses','fences')}
kit=[]
def inbox(p,x,y,a,l,w):
    c,s=math.cos(a),math.sin(a);X,Y=p[:,0]-x,p[:,1]-y
    return (np.abs(X*c+Y*s)<l)&(np.abs(-X*s+Y*c)<w)
def cut(o,keep,pts):             # a copy with those faces / points alone
    n=o.copy();n.data=o.data.copy();sc.collection.objects.link(n)
    bm=bmesh.new();bm.from_mesh(n.data)
    if pts:
        bm.verts.ensure_lookup_table();bmesh.ops.delete(bm,geom=[v for v in bm.verts if not keep[v.index]],context='VERTS')
    else:
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if not keep[f.index]],context='FACES')
    bm.to_mesh(n.data);bm.free();return n
def piece(name,parts,x,y,zz,turn,w,h,up,**k):
    kit.append(dict(name=name,parts=parts,src=(x,y,zz),turn=turn,w=w,h=h,up=up,**k))
src={}
hs=json.load(open(S+'kit/houses.json'))
want=sorted({(o['donor'],o['ang']) for o in hs})
if test: want=want[:4]
base={}
for i,q in want:
    x,y,L,W,wall,rise,a=[float(v) for v in z['house'][i,:7]]
    x,y=float(z['house_x'][i]),float(z['house_y'][i])
    if i not in base:
        ps=[cut(D.objects['houses'],inbox(fm['houses'],x,y,a,L/2+1.2,W/2+1.2),False)]
        for o in obs:
            if o.modifiers and o.name.startswith('pts_') and not any(k in o.name for k in('broadleaf','poplar')):
                k=inbox(co[o.name],x,y,a,L/2+.8,W/2+.8)
                if k.any(): ps.append(cut(o,k,True))
        base[i]=ps
    else: ps=[]
    ps2=[]
    for p in base[i]:
        n=p.copy();sc.collection.objects.link(n);ps2.append(n)
    zz=float(z['house_zc'][i].mean());t=math.radians(q)-a
    H=wall+rise+2.0;c,s=abs(math.cos(math.radians(q))),abs(math.sin(math.radians(q)))
    piece('house_%d_%d'%(i,q),ps2,x,y,zz,t,L*c+W*s+3,L*s+W*c+3,H,donor=i,ang=q)
gone=[p for v in base.values() for p in v]
# trees: of each kind and model some sizes, spread over the heights
rng=np.random.default_rng(3)
for o in obs:
    if o.name.startswith(('pts_broadleaf','pts_poplar1')):
        a=np.zeros(len(co[o.name])*3,np.float32);at=o.data.attributes['scl'];print(o.name,at.data_type)
        v=np.zeros(len(co[o.name])*(3 if 'VECTOR' in at.data_type else 1),np.float32);at.data.foreach_get('vector' if 'VECTOR' in at.data_type else 'value',v)
        v=v.reshape(len(co[o.name]),-1);s=v[:,-1];r=v[:,0]
        want_=np.argsort(s)[np.linspace(.03,.93,4 if 'broad' in o.name else 1)*len(s)//1 .__int__() if False else (np.linspace(.03,.93,4 if 'broad' in o.name else 1)*len(s)).astype(int)]
        pr=D.objects[o.name[4:]];dim=pr.dimensions
        for j in want_[:1] if test else want_:
            k=np.zeros(len(s),bool);k[j]=True;x,y,zz=co[o.name][j]
            R=float(max(dim.x,dim.y)*r[j]);H=float(dim.z*s[j])
            piece('tree_%s_%d'%(o.name[4:],j),[cut(o,k,True)],float(x),float(y),float(zz),0.0,R+1.5,R+1.5,H+1,R=R,H=H)
# fences: 2.5 m of a straight one of each kind and colour, at each way it goes
fp,fl,fk,fc=z['fence_pts'],z['fence_line'],z['fence_kind'],z['fence_col'];don={}
for l in np.unique(fl):
    p=fp[fl==l];
    for a,b in zip(p[:-3],p[3:]):
        d=np.hypot(*(b-a)[:2]);k=int(fk[l])
        if d>2.93 and len(p)>6 and not(-520<a[0]<-340 and -300<a[1]<-20):
            nb=np.abs(np.hypot(*(fp[:,:2]-(a+b)[:2]/2).T)).min()
            if k not in don: don[k]=(d,a,b,l)
turns=[-5,80,85,90,175,0]
for k,(d,a,b,l) in don.items():
    m=(a+b)/2;w=math.atan2(b[1]-a[1],b[0]-a[0]);sel=inbox(fm['fences'],m[0],m[1],w,1.0+.01,.35)
    print('fence',k,'faces',sel.sum(),'len %.1f'%d,fc[l])
    b0=cut(D.objects['fences'],sel,False);gone.append(b0)
    for q in turns[:1] if test else [-5,0,80,85]:
        n=b0.copy();sc.collection.objects.link(n)
        piece('fence_%d_%d'%(k,q),[n],float(m[0]),float(m[1]),float(m[2]),math.radians(q)-w,4.5,4.5,3,kind=k,ang=q,len=2.0,H=float(z['fence_h'][l]))
# crops: 2.4 m of a bed of each
P=z['plant'].astype(float)
for c in range(14):
    q=P[P[:,7]==c]
    if len(q)<30: continue
    from scipy.spatial import cKDTree
    n=[len(v) for v in cKDTree(q[:,:2]).query_ball_point(q[:,:2],1.2)];
    n=np.array(n)-1e6*((q[:,0]>-520)&(q[:,0]<-340)&(q[:,1]>-300)&(q[:,1]<-20))
    x,y,zz=q[int(np.argmax(n)),:3]
    ps=[]
    for o in obs:
        if o.name.startswith('details.crop'):
            k=inbox(co[o.name],x,y,0,1.25,1.25)&(np.abs(co[o.name][:,2]-zz)<4)
            if k.any(): ps.append(cut(o,k,True))
    if ps: piece('crop_%d'%c,ps,x,y,zz,0.0,3.5,3.5,3,crop=c)
    if test: break
o=D.objects['details.yard_lamp_wood0'];k=np.zeros(len(co[o.name]),bool);k[5]=True;x,y,zz=map(float,co[o.name][5]);piece('lamp',[cut(o,k,True)],x,y,zz,0.0,6,6,10)
for o in list(sc.collection.all_objects):
    if o.type in('MESH','CURVE') and o.name not in hid and not any(o in k['parts'] for k in kit): o.hide_render=True
# laid out in rows on flat ground
SP,CP=math.sin(math.radians(35)),math.cos(math.radians(35))
kit.sort(key=lambda k:-(k['h']*SP+k['up']*CP))
WID=170.0;u=0.0;v=0.0;row=0.0;G=2.0
for k in kit:
    sh=k['up']*1.05                                  # its shade, to the west
    w=k['w']+sh+2*G;hh=k['h']*SP+k['up']*CP+2*G+k['up']*.32*SP
    if u+w>WID: u=0;v+=row;row=0
    row=max(row,hh)
    k['cell']=(u,v,w,hh);k['at']=(u+sh+G+k['w']/2, v+hh-G-k['up']*.32*SP-k['h']/2*SP)      # where its foot is on the sheet, from the top left
    u+=w
HT=v+row
print('sheet %.0f x %.0f m, %d pieces, %.0f s'%(WID,HT,len(kit),time.time()-t0))
for k in kit:
    X=k['at'][0]-WID/2;Y=-(k['at'][1]-HT/2)/SP
    M=Matrix.Translation((X,Y,0))@Matrix.Rotation(k['turn'],4,'Z')@Matrix.Translation(tuple(-v for v in k['src']))
    for p in k['parts']: p.matrix_world=M
bpy.ops.mesh.primitive_plane_add(size=3000);pl=bpy.context.object
m=D.materials.new('flat');b=m.node_tree.nodes['Principled BSDF'];b.inputs['Base Color'].default_value=(.13,.14,.075,1);b.inputs['Roughness'].default_value=1;b.inputs['Specular IOR Level'].default_value=0;pl.data.materials.append(m)
c=sc.camera;c.data.sensor_fit='HORIZONTAL';c.data.ortho_scale=WID;d=c.matrix_world.to_3x3()@__import__('mathutils').Vector((0,0,1))
c.location=d*400;c.data.shift_x=c.data.shift_y=0;c.data.clip_end=5000
print('cam',c.rotation_euler,c.data.clip_start)
px=float(sys.argv[2]) if len(sys.argv)>2 else .05
r=sc.render;r.use_border=False;r.resolution_x,r.resolution_y,r.resolution_percentage=round(WID/px),round(HT/px),100
r.image_settings.file_format='OPEN_EXR';r.image_settings.color_depth='16';r.image_settings.color_mode='RGBA'
sc.cycles.samples=12
if 1:
    for name in('body','shade'):
        r.film_transparent=name=='body';pl.is_holdout=name=='body'
        for k in kit:
            for p in k['parts']: p.visible_camera=name=='body'
        if name=='shade': 
            r.resolution_percentage=50
        r.filepath=S+'kit/%s%s.exr'%('t_' if test else '',name)
        bpy.ops.render.render(write_still=True);print(name,'%.0f s'%(time.time()-t0),flush=True)
json.dump(dict(px=px,wid=WID,ht=HT,kit=[{k:v for k,v in q.items() if k!='parts'} for q in kit]),open(S+'kit/%skit.json'%('t_' if test else ''),'w'),default=float)
