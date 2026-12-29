import json,math,pickle,sys,time
import numpy as np
from scipy import ndimage as ndi
from exr import *
from PIL import Image
t0=time.time();rng=np.random.default_rng(4)
z=np.load('/home/user/painted-map/projects/neudorf2_0p05m/maptiles/chunks/0_0/scene.npz')
G='/home/user/project-odyssey/drive/data/neudorf/';pl=json.load(open(G+'place.json'));H=np.fromfile(G+'height.f32',np.float32).reshape(1080,1080)
SP,CP=math.sin(math.radians(35)),math.cos(math.radians(35));PX=.05
def zat(x,y):
    x,y=np.broadcast_arrays(np.asarray(x,float),np.asarray(y,float))
    return ndi.map_coordinates(H,[np.atleast_1d((pl['y0']+540-y)*2-.5),np.atleast_1d((x-pl['u0'])*2-.5)],order=1,mode='nearest').reshape(x.shape)
U0,VT,W,HH=-456.0,247.27-3350*PX,1800,1300
def px(x,y,zz=None): zz=zat(x,y) if zz is None else zz; return (np.asarray(x)-U0)/PX,(VT-(np.asarray(y)*SP+zz*CP))/PX
u=U0+(np.arange(W)+.5)*PX;v=VT-(np.arange(HH)+.5)*PX
gy=np.fromfile(G+'ground_y.f32',np.float32).reshape(774,1350)
X=np.broadcast_to(u,(HH,W));V=np.broadcast_to(v[:,None],(HH,W))
Y=ndi.map_coordinates(gy,[(1-(V-pl['v0'])/(540*SP))*774-.5,(X-pl['u0'])/540*1350-.5],order=1)
def noise(s,seed):                       # soft, 0..1, s px across
    r=np.random.default_rng(seed).random((int(HH/s)+4,int(W/s)+4));a=ndi.map_coordinates(r,np.mgrid[0:HH,0:W]/s+1,order=3);return np.clip(a,0,1)
# --- the ground: grass and a street, from what lies elsewhere
soil=load(S+'kit/soil.exr')[...,:3].copy();sh,sw=soil.shape[:2];print('soil',soil.shape)
SU,SV=-345.0,-62.5+104.0
def soil_at(x,y):
    c=[(SV-(y*SP+zat(x,y)*CP))/PX-.5,(x-SU)/PX-.5]
    return np.stack([ndi.map_coordinates(soil[...,k],c,order=1,mode='reflect') for k in range(3)],-1)
out=None;ww=0
for i in range(5):                       # patches of a meadow, laid over each other at random, their edges ragged
    dx,dy=rng.uniform(0,36),rng.uniform(0,30)
    tri=lambda a,p:np.abs((a%(2*p))-p)
    a=soil_at(-336+tri(X+dx*3,34),-184+tri(Y+dy*3,48))
    w=np.exp(9*(noise(170,20+i)*.75+noise(28,40+i)*.25))[...,None]
    out=a*w if out is None else out+a*w;ww=ww+w
img=(out/ww)
import sys as _s;_s.path[:0]=['/home/user/painted-map/engine','/home/user/painted-map/map3d/diorama']
import landcover as lc
L=[np.asarray(l[2],float) for l in lc.load_lines('/home/user/painted-map/projects/neudorf2_0p05m/lines.npz') if l[0]=='residential']
def along(m,x,y):                        # how far along a line, how far to its left
    best=np.full(np.shape(x),1e9);s_=np.zeros(np.shape(x));d_=np.zeros(np.shape(x));s0=0
    for a,b in zip(m[:-1],m[1:]):
        t=b-a;n=np.hypot(*t);t=t/n;r=(x-a[0])*t[0]+(y-a[1])*t[1];q=np.clip(r,0,n);dd=np.hypot(x-a[0]-q*t[0],y-a[1]-q*t[1]);k=dd<best
        best=np.where(k,dd,best);s_=np.where(k,s0+q,s_);d_=np.where(k,-(x-a[0])*t[1]+(y-a[1])*t[0],d_);s0+=n
    return s_,d_,best
def point(m,s):
    seg=np.r_[0,np.cumsum(np.hypot(*np.diff(m,axis=0).T))];x,y=np.interp(s,seg,m[:,0]),np.interp(s,seg,m[:,1])
    i=np.clip(np.searchsorted(seg,s)-1,0,len(m)-2);t=np.diff(m,axis=0)[i];t=t/np.hypot(t[...,0],t[...,1])[...,None];return x,y,t
near=lambda x,y:min(L,key=lambda m:along(m,np.array(x),np.array(y))[2])
m1,m2=near(-420,-130),near(-256,-150)
s1,d1,e1=along(m1,X,Y);sa,_,_=along(m2,np.array(-259.),np.array(-183.));sb,_,_=along(m2,np.array(-252.),np.array(-126.));print('donor street',sa,sb,m2.round())
sa,sb=min(sa,sb),max(sa,sb)
if (m1[-1]-m1[0])[1]*(m2[-1]-m2[0])[1]<0: print('turned')
x,y,t=point(m2,sa+tri(s1,float(sb-sa)));sg=1 if (m1[-1]-m1[0])[1]*(m2[-1]-m2[0])[1]>0 else -1
st=soil_at(x-t[...,1]*d1*sg,y+t[...,0]*d1*sg)
k=np.clip((4.6+1.4*(noise(16,3)-.5)-np.abs(d1))/.9+.5,0,1)[...,None];img=img*(1-k)+st*k
LIGHT=np.array((.22680664,.23388672,.11120605))/np.array((.13,.14,.075))
def lay(col,mask): 
    global img;img=img*(1-mask[...,None])+np.array(col)*LIGHT*(.86+.28*noise(9,7))[...,None]*mask[...,None]
hs=json.load(open('houses.json'))
h=z['house'].astype(float)
for s in(1,-1):                          # the footpath before the fences
    lay((.30,.25,.18),np.clip((.62+.35*(noise(60,9+s)-.5)+.12*(noise(8,19+s)-.5)-np.abs(d1-s*9.0))/.35+.5,0,1)*.62)
apron=np.zeros((HH,W))
for o in hs:
    dn=h[o['donor']];a=math.radians(o['ang']);c,s=math.cos(a),math.sin(a);p,q=(X-o['x'])*c+(Y-o['y'])*s,-(X-o['x'])*s+(Y-o['y'])*c
    e=np.hypot(np.maximum(np.abs(p)-dn[2]/2,0),np.maximum(np.abs(q)-dn[3]/2,0));apron=np.maximum(apron,np.clip((1.1+1.4*(noise(22,5)-.5)-e)/.9+.4,0,1))
lay((.29,.24,.18),apron*.6)
# --- the gardens' soil
P=z['plant'].astype(float);P=P[(P[:,0]>U0-3)&(P[:,0]<U0+93)&(P[:,1]>-180)&(P[:,1]<-35)]
bed=np.zeros((HH,W),bool);a,b=px(P[:,0],P[:,1]);ok=(a>=0)&(a<W)&(b>=0)&(b<HH);bed[b[ok].astype(int),a[ok].astype(int)]=True
bed=ndi.gaussian_filter(ndi.binary_closing(np.pad(bed,40),np.ones((19,33)))[40:-40,40:-40].astype(float),5);lay((.17,.125,.085),np.clip(bed*3-.6,0,1)*.7)
# --- the pieces
K=json.load(open('kit.json'));body=load(S+'kit/body.exr').copy();shade=load(S+'kit/shade.exr')[...,:3].copy()
shade=np.stack([ndi.zoom(shade[...,k],2,order=1) for k in range(3)],-1);fl=np.median(shade.reshape(-1,3),0)
kit={}
for q in K['kit']:
    a,b,w,hh=[int(round(c/PX)) for c in q['cell']];q['b']=body[b:b+hh,a:a+w];r=shade[b:b+hh,a:a+w]/fl
    e=np.concatenate([r[:,-3:].reshape(-1,3),r[-3:].reshape(-1,3)]);r=np.clip(r/np.median(e,0),0,1.0)
    hh,w=q['b'].shape[:2];r=r[:hh,:w];r=np.pad(r,((0,hh-r.shape[0]),(0,w-r.shape[1]),(0,0)),constant_values=1)
    ed=np.minimum(np.minimum(np.arange(w),w-1-np.arange(w))[None],np.minimum(np.arange(hh),hh-1-np.arange(hh))[:,None])/20.;ed=np.clip(ed,0,1)[...,None]
    q['s']=1-(1-r)*ed;q['foot']=(q['at'][0]/PX-a,q['at'][1]/PX-b);kit[q['name']]=q
put=[]
def add(n,x,y,zz=None): a,b=px(x,y,zz);put.append((float(y),n,float(a),float(b)))
for o in hs:
    i=int(np.argmin(np.hypot(z['house_x']-o['x'],z['house_y']-o['y'])));dn=h[o['donor']]
    a=math.radians(o['ang']);add('house_%d_%d'%(o['donor'],o['ang']),o['x'],o['y'],float(z['house_zc'][i].mean()))
    put[-1]=(o['y']-.0,)+put[-1][1:]
tr=[q for q in kit.values() if q['name'].startswith('tree')]
tx,ty=z['tree_x'].astype(float),z['tree_y'].astype(float)
for q in tr: j=int(np.argmin(np.hypot(tx-q['src'][0],ty-q['src'][1])));q['r'],q['h']=float(z['tree_r'][j]),float(z['tree_h'][j]);q['sp']=int(z['tree_sp'][j]);print(q['name'],q['r'],q['h'],q['sp'])
use={}
for j in np.where((tx>U0-8)&(tx<U0+98)&(ty>-185)&(ty<-35))[0]:
    q=min(tr,key=lambda q:abs(q['r']-z['tree_r'][j])+.35*abs(q['h']-z['tree_h'][j])+.25*use.get(q['name'],0)*.3);use[q['name']]=use.get(q['name'],0)+1;add(q['name'],tx[j],ty[j])
fp,fln,fk=z['fence_pts'].astype(float),z['fence_line'],z['fence_kind']
for l in np.unique(fln[(fp[:,0]>U0-3)&(fp[:,0]<U0+93)&(fp[:,1]>-180)&(fp[:,1]<-35)]):
    p=fp[fln==l][:,:2];sg_=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))];n=max(1,round(sg_[-1]/2.0));kd=int(fk[l]) if int(fk[l]) in(0,1,2) else 1
    for c in (np.arange(n)+.5)*sg_[-1]/n:
        x,y=np.interp(c,sg_,p[:,0]),np.interp(c,sg_,p[:,1]);xa,ya=np.interp(c-.9,sg_,p[:,0]),np.interp(c-.9,sg_,p[:,1]);xb,yb=np.interp(c+.9,sg_,p[:,0]),np.interp(c+.9,sg_,p[:,1])
        w=math.degrees(math.atan2(yb-ya,xb-xa));q=min([-5,0,80,85],key=lambda q:abs((w-q+90)%180-90));add('fence_%d_%d'%(kd,q),x,y)
for c in np.unique(P[:,7]):
    q=P[P[:,7]==c];cells={}
    for x,y in q[:,:2]: cells.setdefault((int(x//1.3),int(y//1.3)),[]).append((x,y))
    if 'crop_%d'%c in kit:
        for v_ in cells.values():
            if len(v_)>0: add('crop_%d'%c,*np.mean(v_,0))
seg=np.arange(8,400,34)
for s in seg:
    x,y,t=point(m1,np.array(s));x,y=x-t[1]*5.6,y+t[0]*5.6
    if U0<x<U0+90 and -180<y<-35: add('lamp',x,y)
def clip(q,a,b):
    a,b=round(a-q['foot'][0]),round(b-q['foot'][1]);hh,w=q['b'].shape[:2];x0,y0,x1,y1=max(a,0),max(b,0),min(a+w,W),min(b+hh,HH)
    return None if x0>=x1 or y0>=y1 else ((slice(y0,y1),slice(x0,x1)),(slice(y0-b,y1-b),slice(x0-a,x1-a)))
dark=np.ones((HH,W,3))
for _,n,a,b in put:
    c=clip(kit[n],a,b)
    if c: dark[c[0]]=np.minimum(dark[c[0]],kit[n]['s'][c[1]]) 
img=img*dark
for _,n,a,b in sorted(put,key=lambda q:-q[0]):
    c=clip(kit[n],a,b)
    if c: q=kit[n]['b'][c[1]];img[c[0]]=img[c[0]]*(1-q[...,3:])+q[...,:3]
print(len({p[1] for p in put}),'different;',len(put),'pieces laid, %.0f s'%(time.time()-t0))
show(img,S+'kit/raw.png')
import ortho
st=ortho.load('neudorf2_0p05m');o,_=ortho.finish(np.asarray(Image.open(S+'kit/raw.png').convert('RGB')),dict(st,levels=pickle.load(open('lev.pkl','rb')),settings=dict(st['settings'],mpp=.05)))
Image.fromarray(o).save(S+'kit/pieces.png')
r=Image.open(S+'n2/p/all.png').convert('RGB').crop((0,3350,W,3350+HH));r.save(S+'kit/real.png')
c=Image.new('RGB',(W,HH*2+20),'white');c.paste(r,(0,0));c.paste(Image.fromarray(o),(0,HH+20));c.save(S+'low/z.png');print('done %.0f s'%(time.time()-t0))
