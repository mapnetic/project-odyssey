"""A forest over the zone round the six houses, 307 x 230 m of the picture: python forest.py <out.png>
and for the game <place>/w/: trees.bin (a row a tree, the north first: sprite, x, y, u, v, height, does something stand before it), sprites.webp, wood.json (each sprite's [x, y, wide, high, its foot from the left, from the top], dots of 0.1 m for a tree of 10 m), mid_i_j.webp (scripts/wood.gd, wide.gd)"""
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
    dd=np.hypot(np.maximum(abs(p)-l,0),np.maximum(abs(q)-w,0)); ok&=dd>(11 if int(i) in six else 1.2)
ok&=cKDTree(old[:,:2]).query(np.c_[X,Y])[0]>1.6
R=np.vstack([np.c_[np.interp(np.arange(0,1,.02),[0,1],[a[0],b[0]]),np.interp(np.arange(0,1,.02),[0,1],[a[1],b[1]])] for r in d['roads'] for a,b in zip(r,r[1:]) if max(abs(a[0]-150),abs(a[1]+250))<300])
road=cKDTree(R).query(np.c_[X,Y])[0]
big=cKDTree(np.c_[X,Y])                                        # (large round ones, as those that stand there already: room about each)
glade=np.minimum(np.hypot((X-215)/27,(Y+225)/20),np.hypot((X-72)/17,(Y+345)/15))+.16*noise(X,Y,7,3)    # two natural ones
glade=np.minimum(glade,1+4*(1-np.hypot((X-152)/132,(Y+275)/118)+.05*noise(X,Y,9,4)))      # and where it ends
# the older the denser; birches where it was mown last, spruce in groups
sp,bi,hi=noise(X,Y,16,1),noise(X,Y,20,2),noise(X,Y,24,5)
r=rng.random(len(X)); kind=np.where(sp+.5*rng.normal(size=len(X))>.75,1,np.where(bi+.6*rng.normal(size=len(X))>0,0,2)); kind=np.where(r<.13,3,kind)
high=np.clip(8.2+1.3*hi+rng.normal(0,1.3,len(X)),4.2,12.5)
gone=np.zeros(len(X),bool); oldn=noise(X,Y,15,8)
for i in rng.permutation(len(X)):
    if gone[i] or not ok[i] or glade[i]<1.12 or road[i]<5 or kind[i]==1 or rng.random()>.10+.17*np.clip(oldn[i]+.6,0,1.6): continue
    kind[i]=4+int(rng.random()<.5); high[i]=rng.uniform(9.5,14.4); m=np.array(big.query_ball_point((X[i],Y[i]),high[i]*.235)); m=m[m!=i]; gone[m]=True
kind=np.where(gone&(kind>3),0,kind); ok&=~gone
edge=np.clip((glade-1)/.45,0,1); high*=.5+.5*edge; kind=np.where((edge<.6)&(rng.random(len(X))<.55),3,kind)
ok&=glade>1; ok&=(road>3.0)|((rng.random(len(X))<.16)); kind=np.where(road<3,3,kind)
high=np.where(kind==3,np.clip(rng.uniform(2,4.6,len(X)),2,5),high); ok&=rng.random(len(X))>.05
T=[(int(k),int(f),x,y*SP+z*CP,h,y) for k,f,x,y,z,h in zip(kind[ok],rng.integers(0,12,ok.sum()),X[ok],Y[ok],Z[ok],high[ok])]
W=[(t[0],int(rng.integers(12)),t[1],t[2]*SP+t[3]*CP,t[4],t[2]) for v in json.load(open(P+'h/trees.json')).values() for t in v]
near=np.where(hide>1.2,np.kron(gy,np.ones((2,2)))-hide,1e6); near=np.kron(near,np.ones((2,2)))
# hidden almost whole by what stands before it: it need not be there; partly: the game asks at each dot
keep=[]
for t in T:
    a,b=int((t[2]-U0)*10),int((V1-t[3])*10); w,h=int(t[4]*2),int(t[4]*8.2); q=near[max(b-h,0):b,max(a-w//2,0):a+w//2]<t[5]-1
    if q.size and q.mean()<.8: keep.append(t+(float(q.any()),))
T=sorted(keep,key=lambda t:-t[5])
a=lay(base.copy(),[t[:6] for t in T],U0,V1,near=near); print('trees',len(T),'behind something',int(sum(t[6] for t in T)))
Image.fromarray(a.clip(0,255).astype(np.uint8)).save(sys.argv[1])
if len(sys.argv)>2:
    import os
    out=P+'w/'; os.makedirs(out,exist_ok=True)
    # the sprites as the game blends them: crown and shadow in one, two tints of each
    cells,rects=[],[]
    r2=np.random.default_rng(11)
    for k in range(6):
        for n in range(24):
            c,al,sh,fx,fy=sprite(k,n%12,10.)
            w,w2=r2.random(2); c=np.minimum(c*(TINT[k]*(.84+.34*w)*np.array([.97+.13*w2,1,.95])),al*255)
            A=al+sh*.60*(1-al); rgb=(c+sh*.60*(1-al)*np.array([9,12,18]))/np.maximum(A,1e-3)
            i=ndi.distance_transform_edt(A[...,0]<.02,return_distances=False,return_indices=True); rgb=rgb[i[0],i[1]]
            cells.append(np.concatenate([rgb,A*255],-1).clip(0,255).astype(np.uint8)); rects.append([fx,fy])
    x=y=row=0; at=[]
    for q in cells:
        h,w=q.shape[:2]
        if x+w>2048: x=0; y+=row+2; row=0
        at.append((x,y)); x+=w+2; row=max(row,h)
    sheet=np.zeros((y+row,2048,4),np.uint8); sp=[]
    for q,(x,y),f in zip(cells,at,rects): sheet[y:y+q.shape[0],x:x+q.shape[1]]=q; sp.append([x,y,q.shape[1],q.shape[0],round(float(f[0]),1),round(float(f[1]),1)])
    Image.fromarray(sheet,'RGBA').save(out+'sprites.webp',quality=90,method=6,exact=True)
    rows=np.array([[t[0]*24+t[1]+12*(i%2),t[2],t[5],t[2],t[3],t[4],t[6]] for i,t in enumerate(T)],'<f4')
    open(out+'trees.bin','wb').write(zlib.compress(rows.tobytes(),9))
    sq=[[i,j] for i in I for j in J]
    json.dump(dict(squares=sq,count=len(rows),sprites=sp,sheet=list(sheet.shape[:2]),round=[152,-275,140]),open(out+'wood.json','w'))
    full=lay(base.copy(),[t[:6] for t in T]+W,U0,V1,near=near).clip(0,255).astype(np.uint8)
    for i,j in sq: Image.fromarray(full[(J[-1]-j)*N:(J[-1]-j+1)*N,(i-I[0])*N:(i-I[0]+1)*N]).resize((192,192),Image.BOX).save(out+f'mid_{i}_{j}.webp',quality=85)
