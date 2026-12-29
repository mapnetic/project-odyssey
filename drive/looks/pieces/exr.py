import bpy,numpy as np
S=__import__('os').environ['PIECES']+'/'
def load(p):
    i=bpy.data.images.load(p);w,h=i.size;a=np.empty(w*h*4,np.float32);i.pixels.foreach_get(a);bpy.data.images.remove(i);return a.reshape(h,w,4)[::-1]
def show(rgb,p):          # linear -> as the scene's own view shows it
    if bpy.context.scene.view_settings.view_transform!='AgX' or not bpy.data.filepath: bpy.ops.wm.open_mainfile(filepath=S+'n2/south/scene.blend')
    h,w=rgb.shape[:2];i=bpy.data.images.new('o',w,h,float_buffer=True,alpha=True);i.colorspace_settings.name='Linear Rec.709'
    a=np.ones((h,w,4),np.float32);a[...,:3]=rgb;i.pixels.foreach_set(a[::-1].ravel())
    sc=bpy.context.scene;f=sc.render.image_settings;f.file_format='PNG';f.color_mode='RGB';f.color_depth='8'
    i.save_render(p,scene=sc);bpy.data.images.remove(i)
