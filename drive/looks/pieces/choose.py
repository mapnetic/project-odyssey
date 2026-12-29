import numpy as np,json,math
z=np.load('/home/user/painted-map/projects/neudorf2_0p05m/maptiles/chunks/0_0/scene.npz')
h=z['house'].astype(float);hx,hy=z['house_x'].astype(float),z['house_y'].astype(float);g=z['house_grp']
use,fl,sh,fr=z['house_use'],z['house_floors'],z['house_shape'],z['house_front']
kind=h[:,7]
T=(hx>-475)&(hx<-355)&(hy>-275)&(hy<-60)                  # the street to make
cnt=np.bincount(g);single=cnt[g]==1
xy=np.c_[hx,hy]
from scipy.spatial.distance import cdist
D=cdist(xy,xy);np.fill_diagonal(D,1e9)
def clear(i):                    # no other box within 1.5 m of its own
    c,s=math.cos(h[i,6]),math.sin(h[i,6])
    for j in np.where(D[i]<45)[0]:
        q=[]
        cj,sj=math.cos(h[j,6]),math.sin(h[j,6])
        for a in np.linspace(-.5,.5,9):
            for b in np.linspace(-.5,.5,5):
                X=hx[j]+a*h[j,2]*cj-b*h[j,3]*sj-hx[i];Y=hy[j]+a*h[j,2]*sj+b*h[j,3]*cj-hy[i]
                if abs(X*c+Y*s)<h[i,2]/2+1.5 and abs(-X*s+Y*c)<h[i,3]/2+1.5: return False
    return True
far=~((hx>-520)&(hx<-340)&(hy>-300)&(hy<-20))
C=np.array([i for i in np.where(single&far&(kind<2)&z['house_near'])[0] if clear(i)])
t=np.where(T&(kind<2))[0]
F=lambda i:np.c_[np.log(h[i,2])*3,np.log(h[i,3])*3,h[i,4]*.8,h[i,5]*.35,(sh[i]!=0)*0.4]
print(len(C),'free-standing donors of',len(h),';',len(t),'targets')
dt=cdist(F(t),F(C))
# a library of 24: greedy medoids over ALL the village, not over the targets
allk=np.where(kind<2)[0];da=cdist(F(allk),F(C));best=np.full(len(allk),9e9);lib=[]
for _ in range(24):
    s=[np.minimum(best,da[:,j]).sum() for j in range(len(C))];j=int(np.argmin(s));lib.append(j);best=np.minimum(best,da[:,j])
print('mean misfit',best.mean(), 'dims',[(round(h[C[j],2],1),round(h[C[j],3],1),round(h[C[j],4],1)) for j in lib])
out=[]
used={}
for k,i in enumerate(t):
    o=sorted(lib,key=lambda j:dt[k,j]+.35*used.get(j,0));j=o[0];used[j]=used.get(j,0)+1
    a=h[i,6]+(math.pi if fr[i]!=fr[C[j]] else 0)
    q=round(math.degrees(a)/5)*5%360
    out.append(dict(x=hx[i],y=hy[i],donor=int(C[j]),ang=q,L=h[i,2],W=h[i,3]))
print(len({(o['donor'],o['ang']) for o in out}),'pieces for',len(out),'houses;',len({o['donor'] for o in out}),'donors')
for o in out[:60]: print([round(v,1) for v in(o['x'],o['y'],o['L'],o['W'])],o['ang'],[round(v,1) for v in h[o['donor'],2:6]])
json.dump(out,open('houses.json','w'))
