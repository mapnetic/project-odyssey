"""Probe, 2 of 3: the trees of the whole project (place, form, turn, size, colour), without Blender: python trees_list.py <folder>"""
# the trees of any square straight from the project (no Blender): checked against the scene's own
import numpy as np,glob,os,sys
from scipy.spatial import cKDTree
S=sys.argv[1]; o=S+'/tp/'
z=np.load('/home/user/painted-map/projects/magura_sat_0p05m/maptiles/chunks/0_0/scene.npz')
fam={'broadleaf':'broadleaf','oak':'broadleaf','willow':'broadleaf','birch':'birch','poplar':'poplar','spruce':'spruce','fir':'fir','larch':'larch','pine':'pine','bush':'shrub','juniper':'shrub'}
F=np.array(['dwarf' if n=='dwarf pine' else fam[k] for n,k in zip(z['sp_names'].astype(str),z['sp_kind'].astype(str))])
x,y,zz,r,h,sp=[z['tree_'+k] for k in('x','y','z','r','h','sp')]; sp=sp.astype(int)
ax=np.round(x+float(z['cx'])).astype(np.int64); ay=np.round(y+float(z['cy'])).astype(np.int64)
H=((ax*73856093)^(ay*19349663))&0x7FFFFFFF; V=H%4
old=(F[sp]=='fir')&(V==3)&((h<30)|((H>>5)%2==0)); V=np.where(old,(H>>7)%3,V)
tint=.72+.56*(.6*((H>>3)%1000)/999+.4*.5); rz=((H>>13)%6283)/1000
T=cKDTree(np.c_[x,y,zz]); col=np.zeros((19,3)); bad=n=0
for f in glob.glob(o+'pts_*.npz'):
    nm=os.path.basename(f)[4:-4]
    if nm.rstrip('0123456789') not in set(F): continue
    q=np.load(f); d,i=T.query(q['pos']+[0,0,.3]); g=d<1.5
    bad+=(np.char.add(F[sp[i]],V[i].astype(str))[g]!=nm).sum()+(abs(rz[i]-q['rz'][:,0])[g]>.01).sum(); n+=g.sum()
    for s in set(sp[i[g]]): col[s]=(q['col'][g][sp[i[g]]==s,:3]/tint[i[g]][sp[i[g]]==s][:,None]).mean(0)
print('checked',n,'wrong',bad,'missing colours',[s for s in range(19) if not col[s].any()])
np.savez(o+'all.npz',pos=np.c_[x,y,zz-.3],scl=np.c_[r,r,h],col=col[sp]*tint[:,None],rz=rz[:,None],form=np.char.add(F[sp],V.astype(str)))
