"""Probe (30 Dec 2026): a wood put together from a sheet of trees rendered once. 1 of 3: the sheet: every form in 16 turns, alone, in the light of a kept scene.blend.
    <python with bpy> trees_sheet.py <folder with tp/scene.blend> <samples>   (big trees: FORMS at 7 m, saved as big.*)"""
import bpy,sys,os,json,math,time,numpy as np
open('/proc/self/oom_score_adj','w').write('1000')
S=sys.argv[1]; SPP=int(sys.argv[2]); T0=time.time()
out=S+'/tp/'
SP,CP=.573576436,.819152044
FORMS={'broadleaf0':(3.5,3.0),'broadleaf1':(3.5,3.0),'broadleaf2':(3.5,3.0),'broadleaf3':(3.5,3.0),'fir0':(2.2,4.9),'fir1':(2.2,4.9),'fir2':(2.2,4.9),
 'spruce0':(2.1,5.8),'spruce1':(2.1,5.8),'spruce2':(2.1,5.8),'spruce3':(2.1,5.8),'shrub0':(1.8,2.0),'shrub1':(1.8,2.0),'shrub2':(1.8,2.0),'shrub3':(1.8,2.0),'pine2':(2.2,2.5)}
COL={'broadleaf':(.129,.201,.042),'fir':(.106,.195,.054),'spruce':(.082,.166,.044),'shrub':(.062,.093,.025),'pine':(.129,.225,.064)}
ROT,DOT=16,.07
bpy.ops.wm.open_mainfile(filepath=out+'scene.blend')
sc=bpy.context.scene
keep=set()
u,v=0.0,0.0; cells=[]; pts={}
W=0
for f,(r,a) in FORMS.items():
    h=r*a; w=math.ceil((2*r*1.35)/DOT)+4; hh=math.ceil((h*CP*1.04+2*r*SP*1.3)/DOT)+4
    v-=hh*DOT
    for k in range(ROT):
        cells.append((f,k,k*w,None,w,hh,r,h))
        bu=(k*w+w/2)*DOT; bv=v+(r*SP*1.3)+2*DOT        # the foot's place on the picture
        e=40.0*k
        P=np.array([bu,0,0])+bv*np.array([0,SP,CP])+e*np.array([0,CP,-SP])
        pts.setdefault(f,[]).append((P,(r,r,h),COL[f.rstrip('0123456789')],2*math.pi*k/ROT))
        cells[-1]=(f,k,k*w,round(-(v+hh*DOT)/DOT),w,hh,r,h,bu,bv,e)
    W=max(W,ROT*w)
H=round(-v/DOT)
for f,q in pts.items():
    o=bpy.data.objects['pts_'+f]; keep.add(o)
    m=bpy.data.meshes.new('s_'+f); n=len(q); m.vertices.add(n)
    m.vertices.foreach_set('co',np.array([x[0] for x in q],np.float32).ravel())
    m.attributes.new('scl','FLOAT_VECTOR','POINT').data.foreach_set('vector',np.array([x[1] for x in q],np.float32).ravel())
    m.attributes.new('col','FLOAT_COLOR','POINT').data.foreach_set('color',np.array([(*x[2],1) for x in q],np.float32).ravel())
    m.attributes.new('rz','FLOAT','POINT').data.foreach_set('value',np.array([x[3] for x in q],np.float32))
    o.data=m; o.matrix_world.identity()
    ng=[x for x in o.modifiers if x.type=='NODES'][0].node_group
    iop=[x for x in ng.nodes if x.bl_idname=='GeometryNodeInstanceOnPoints'][0]; gi=[x for x in ng.nodes if x.bl_idname=='NodeGroupInput'][0]
    for l in list(iop.inputs['Points'].links): ng.links.remove(l)
    ng.links.new(gi.outputs[0],iop.inputs['Points'])
    keep.add([x.inputs['Object'].default_value for x in ng.nodes if x.bl_idname=='GeometryNodeObjectInfo'][0])
for o in list(bpy.data.objects):
    if o not in keep and o.type not in('LIGHT','CAMERA'): bpy.data.objects.remove(o)
bpy.ops.outliner.orphans_purge(do_recursive=True)
nt=sc.world.node_tree; wo=[x for x in nt.nodes if x.bl_idname=='ShaderNodeOutputWorld'][0]
was=wo.inputs['Surface'].links[0].from_socket
tc,sx,lt,bg,mx=[nt.nodes.new(k) for k in('ShaderNodeTexCoord','ShaderNodeSeparateXYZ','ShaderNodeMath','ShaderNodeBackground','ShaderNodeMixShader')]
lt.operation='LESS_THAN'; lt.inputs[1].default_value=0
bg.inputs['Color'].default_value=(.06,.08,.03,1)            # (the ground there is not: what it throws back, in a wood)
nt.links.new(tc.outputs['Generated'],sx.inputs[0]); nt.links.new(sx.outputs['Z'],lt.inputs[0]); nt.links.new(lt.outputs[0],mx.inputs[0])
nt.links.new(was,mx.inputs[1]); nt.links.new(bg.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],wo.inputs['Surface'])
cam=sc.camera; r=sc.render
mid=np.array([W*DOT/2,0,0])+(v/2)*np.array([0,SP,CP])-1500*np.array([0,CP,-SP])
cam.location=mid; cam.data.type='ORTHO'; cam.data.shift_x=cam.data.shift_y=0; cam.data.sensor_fit='AUTO'
cam.data.ortho_scale=max(W,H)*DOT; cam.data.clip_start=1; cam.data.clip_end=5000
r.resolution_x,r.resolution_y,r.resolution_percentage=W,H,100; r.pixel_aspect_x=r.pixel_aspect_y=1
r.use_border=False; r.film_transparent=True
r.image_settings.color_mode='RGBA'; r.image_settings.color_depth='8'
sc.cycles.samples=SPP; sc.cycles.use_denoising=True
sc.view_layers[0].use_pass_position=True
ng=sc.compositing_node_group
for n_ in ng.nodes: print('comp',n_.bl_idname,n_.name,[ (l.from_node.name,l.to_node.name) for l in ng.links][:4])
rl,fo=ng.nodes.new('CompositorNodeRLayers'),ng.nodes.new('CompositorNodeOutputFile')
fo.format.media_type,fo.format.file_format,fo.format.color_mode,fo.format.color_depth='IMAGE','OPEN_EXR','RGB','32'
fo.file_output_items.new('RGBA','pos'); ng.links.new(rl.outputs['Position'],fo.inputs['pos'])
fo.directory,fo.file_name=out,'spos_'
r.filepath=out+'sheet.png'
json.dump(dict(W=W,H=H,rot=ROT,dot=DOT,cells=cells),open(out+'sheet.json','w'))
print('SHEET',W,H,'%.0f s'%(time.time()-T0),flush=True)
bpy.ops.render.render(write_still=True)
ex=[q for q in os.listdir(out) if q.startswith('spos_')]
e=bpy.data.images.load(out+ex[0]); y=np.empty(e.size[0]*e.size[1]*e.channels,np.float32); e.pixels.foreach_get(y)
y=y.reshape(e.size[1],e.size[0],e.channels)[::-1]; np.save(out+'sheet_d.npy',(y[...,1]*CP-y[...,2]*SP).astype(np.float32)); os.remove(out+ex[0])
print('SHEET done %.0f s'%(time.time()-T0),flush=True); os._exit(0)
