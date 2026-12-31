"""A forest over the zone round the six houses, 307 x 230 m of the picture: python forest.py <out.png>"""
import sys
import time
from lay import *
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
I,J=[0,1,2,3],[7,8,9]; U0,V1=I[0]*SIDE,(J[-1]+1)*SIDE
rng=np.random.default_rng(7); d=json.load(open(P+'place.json')); C=d['heights']
BL={}
def z_at(x,y):
    out=np.zeros(len(x)); a,b=np.floor(x/SIDE).astype(int),np.floor(y/SIDE).astype(int)
    for k in set(zip(a.tolist(),b.tolist())):
        try: by=zlib.decompress(open(P+f'g/{k[0]}_{k[1]}.bin','rb').read())
        except FileNotFoundError: continue
        g=np.frombuffer(by[:(C+2)**2*2],'<u2').reshape(C+2,C+2)*.01+d['floor']
        m=(a==k[0])&(b==k[1]); out[m]=ndi.map_coordinates(g,[(y[m]/SIDE-k[1])*C+.5,(x[m]/SIDE-k[0])*C+.5],order=1,mode='nearest')
    return out
base,hide,gy=load(I,J,1)
c=2.5; X,Y=np.meshgrid(np.arange(-20,330,c),np.arange(-420,-60,c)); X=(X+rng.uniform(-.95,.95,X.shape)).ravel(); Y=(Y+rng.uniform(-.95,.95,Y.shape)).ravel()
def noise(x,y,w,s):
    r=np.random.default_rng(s).normal(size=(64,64)); f=ndi.gaussian_filter(r,1,mode='wrap'); f/=f.std()
    return ndi.map_coordinates(f,[y/w%64,x/w%64],order=1,mode='grid-wrap')
Z=z_at(X,Y); st=zlib.decompress(open(P+'stand.bin','rb').read()); n=np.frombuffer(st[:12],'<i4')
homes=np.frombuffer(st[12:12+n[0]*24],'<f4').reshape(-1,6).astype(float); old=np.frombuffer(st[12+n[0]*24:12+n[0]*24+n[1]*12],'<f4').reshape(-1,3)
six=[h for q in json.load(open(P+'h/houses.json'))['houses'] for h in q['homes']]
ok=np.ones(len(X),bool)
for i in np.nonzero((np.abs(homes[:,0]-150)<220)&(np.abs(homes[:,1]+250)<230))[0]:
    hx,hy,l,w,a,_=homes[i]; p=(X-hx)*np.cos(a)+(Y-hy)*np.sin(a); q=-(X-hx)*np.sin(a)+(Y-hy)*np.cos(a)
    dd=np.hypot(np.maximum(abs(p)-l,0),np.maximum(abs(q)-w,0)); ok&=dd>(9 if int(i) in six else 1.2)
ok&=cKDTree(old[:,:2]).query(np.c_[X,Y])[0]>1.6
R=np.vstack([np.c_[np.interp(np.arange(0,1,.02),[0,1],[a[0],b[0]]),np.interp(np.arange(0,1,.02),[0,1],[a[1],b[1]])] for r in d['roads'] for a,b in zip(r,r[1:]) if max(abs(a[0]-150),abs(a[1]+250))<300])
road=cKDTree(R).query(np.c_[X,Y])[0]
glade=np.minimum(np.hypot((X-215)/27,(Y+225)/20),np.hypot((X-72)/17,(Y+345)/15))+.16*noise(X,Y,7,3)    # two natural ones
# the older the denser; birches where it was mown last, spruce in groups
sp,bi,hi=noise(X,Y,16,1),noise(X,Y,20,2),noise(X,Y,24,5)
r=rng.random(len(X)); kind=np.where(sp+.5*rng.normal(size=len(X))>.75,1,np.where(bi+.6*rng.normal(size=len(X))>0,0,2)); kind=np.where(r<.13,3,kind)
high=np.clip(8.2+1.3*hi+rng.normal(0,1.3,len(X)),4.2,12.5)
edge=np.clip((glade-1)/.45,0,1); high*=.5+.5*edge; kind=np.where((edge<.6)&(rng.random(len(X))<.55),3,kind)
ok&=glade>1; ok&=(road>3.0)|((rng.random(len(X))<.16)); kind=np.where(road<3,3,kind)
high=np.where(kind==3,np.clip(rng.uniform(2,4.6,len(X)),2,5),high); ok&=rng.random(len(X))>.05
T=[(int(k),int(f),x,y*SP+z*CP,h,y) for k,f,x,y,z,h in zip(kind[ok],rng.integers(0,12,ok.sum()),X[ok],Y[ok],Z[ok],high[ok])]
W=[(t[0],int(rng.integers(12)),t[1],t[2]*SP+t[3]*CP,t[4],t[2]) for v in json.load(open(P+'h/trees.json')).values() for t in v]
near=np.where(hide>1.2,np.kron(gy,np.ones((2,2)))-1.43*hide,1e6); near=np.kron(near,np.ones((2,2)))
t=time.time(); a=lay(base.copy(),T+W,U0,V1,near=near); print('trees',len(T),'laid in',round(time.time()-t,1),'s; a square',round((time.time()-t)/12,2))
Image.fromarray(a.clip(0,255).astype(np.uint8)).save(sys.argv[1])
