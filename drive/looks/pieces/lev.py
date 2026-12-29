import sys,numpy as np,pickle
sys.path[:0]=['/home/user/painted-map/engine','/home/user/painted-map/map3d/diorama']
import ortho
from PIL import Image
st=ortho.load('neudorf2_0p05m');im=np.asarray(Image.open(__import__('os').environ['PIECES']+'/n2/p/all_raw.png').convert('RGB'))
o,l=ortho.finish(im,dict(st,settings=dict(st['settings'],mpp=.05)));pickle.dump(l,open('lev.pkl','wb'));print(l)
