import bpy,math,time
S=__import__('os').environ['PIECES']+'/'
t=time.time();bpy.ops.wm.open_mainfile(filepath=S+'n2/south/scene.blend');sc=bpy.context.scene;r=sc.render;D=bpy.data;hid={o.name for o in D.collections['protos'].objects}
for o in list(D.objects):
    if o.type in('MESH','CURVE') and o.name not in hid and o.name.split('.')[0] not in('ground','rock','roadbed'): o.hide_render=True
    for m in o.modifiers:
        if m and m.type=='SUBSURF' and m.use_adaptive_subdivision: m.adaptive_pixel_size*=3
W=5400;H=round(W*r.resolution_y/r.resolution_x);r.resolution_x,r.resolution_y,r.resolution_percentage=W,H,100
hm=H*.05
r.use_border=True;r.use_crop_to_border=True
r.border_min_x,r.border_max_x=(-345+456)/270,(-232+456)/270
r.border_min_y,r.border_max_y=62/hm,104/hm
sc.cycles.samples=12;r.image_settings.file_format='OPEN_EXR';r.image_settings.color_depth='16'
r.filepath=S+'kit/soil.exr';bpy.ops.render.render(write_still=True);print('SOIL %.0f s'%(time.time()-t),r.resolution_x,H)
