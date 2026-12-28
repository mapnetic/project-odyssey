# Three looks tried on pictures of the game from above (28 Dec 2026): python above.py <n>, beside <n>_now, _face, _tint, _hide .png
# (the screen as it is, then place.gdshader showing face_t, tint_t and hide_t in its place)
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
i=sys.argv[1]
L=lambda n:np.asarray(Image.open(f'{i}_{n}.png').convert('RGB')).astype(np.float32)/255
now,face,tint,hide=L('now'),L('face'),L('tint'),L('hide')[...,:1]
H,W=now.shape[:2]; rs=np.random.RandomState(4)
G=lambda a,s:np.stack([nd.gaussian_filter(a[...,c],s) for c in range(a.shape[2])],2)
def noise(s,seed):
    n=nd.gaussian_filter(np.random.RandomState(seed).randn(H,W).astype(np.float32),s,mode='wrap'); return n/n.std()
def warp(a,amp,s,seed):
    y,x=np.mgrid[:H,:W].astype(np.float32); dy,dx=noise(s,seed)*amp,noise(s,seed+1)*amp
    return np.stack([nd.map_coordinates(a[...,c],[y+dy,x+dx],order=1,mode='nearest') for c in range(a.shape[2])],2)
lum=lambda a:(a*[.3,.59,.11]).sum(2)
def kuwa(a,r):
    k=r+1; best=None
    def box(z,oy,ox): return nd.uniform_filter(z,k,origin=(oy,ox),mode='nearest')
    o=r//2; l=lum(a); out=np.zeros_like(a); w=np.zeros((H,W,1),np.float32)
    for oy in(-o,o):
        for ox in(-o,o):
            m=np.stack([box(a[...,c],oy,ox) for c in range(3)],2); v=box(l*l,oy,ox)-box(l,oy,ox)**2
            q=(1/(1e-5+np.maximum(v,0))**3)[...,None]; out+=m*q; w+=q
    return out/w
def mix(a,b,k): return a+(b-a)*k
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
save=lambda a,n:Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).save(f'{i}_{n}.png')
car=np.abs(L('face')-L('hide')).max(2)<.02; car=nd.binary_opening(car,iterations=3); car=nd.binary_dilation(car,iterations=3)[...,None]
shade=1-ss(.45,.8,nd.gaussian_filter(lum(now),1.2)/(nd.gaussian_filter(lum(tint),1.2)+.04))
shade*=1-car[...,0]
# 1 gouache
a=warp(now,2.0,9,1); a=G(kuwa(kuwa(a,7),5),.8)
l=lum(a)[...,None]; a=np.maximum(mix(l,a,1.02),0)
a=a*(1+.09*noise(30,7)[...,None])+np.array([.05,.02,-.04])*noise(55,8)[...,None]*.6
br=nd.gaussian_filter(rs.randn(H,W),(1.2,11)); br/=br.std(); a*=1+.022*br[...,None]
a=mix(a*np.array([.85,1.0,1.15])+[.02,.04,.06],a*[1.04,1.05,.92]+[.04,.05,.03],ss(.12,.45,l))
a=1.3*np.maximum(a,0)**.92
a=np.where(car,mix(a,kuwa(now,4)*1.3,.75),a); save(a,'A')
# 2 ink on paper
t=warp(tint,1.6,12,3); f=warp(face,1.6,12,3); h=warp(hide,1.6,12,3); s=warp(shade[...,None],1.6,12,3)[...,0]
def edge(x,s0): return sum(nd.gaussian_gradient_magnitude(x[...,c],s0) for c in range(x.shape[2]))
fl=G(t,2.5); e=np.maximum.reduce([ss(.05,.16,edge(f,1.3)),ss(.02,.06,edge(h,1.3)),.8*ss(.045,.12,edge(t,1.4))])
e*=np.clip(.85+.35*noise(14,11),.25,1)
paper=np.array([.93,.88,.77])*(1+.018*noise(1.0,12)+.02*noise(40,13))[...,None]
fl=fl/fl.max(2,keepdims=True)*np.clip(fl.max(2,keepdims=True)*1.35+.38,0,1); fl=mix(lum(fl)[...,None],fl,1.5)
wash=np.clip(.62+.13*noise(28,14),.3,.9)[...,None]
b=paper*mix(np.ones(3),fl,wash)
y,x=np.mgrid[:H,:W]; hh=np.sin((x*.8+y*.6+3*noise(20,15))*2*np.pi/9.0)
b=mix(b,b*[.60,.66,.80],(ss(.25,.6,s)*.75)[...,None]); 
b=mix(b,np.array([.16,.17,.25]),(ss(.3,.75,s)*ss(.25,.75,hh)*.55)[...,None])
b=mix(b,np.array([.13,.12,.15]),(e*.92)[...,None])
ce=ss(.06,.2,edge(now,1.0))[...,None]; c=np.where(car,mix(np.clip(kuwa(now,4)*1.9+.05,0,1),np.array([.1,.1,.12]),ce*.6),b); save(c,'B')
# 3 mood
l0=lum(now)[...,None]; m=mix(now,G(now,2),.5); l=lum(m)[...,None]
m=mix(l,m,.62); lit=(1-shade)[...,None]; lit=G(lit,2.5)
m=m*mix(np.array([.50,.72,.95]),np.array([1.22,1.12,.98]),lit)
pool=ss(-.9,1.3,noise(170,23))[...,None]; m*=mix(.62,1.15,pool)
fog=ss(-.9,1.7,noise(110,21)+.35*noise(45,22))[...,None]*(1-.8*ss(.0,.3,G(hide,3))); m=mix(m,np.array([.60,.68,.72]),fog*.62)
gl=G(np.clip(m-.6,0,1),16); m+=gl*.4
yy,xx=np.mgrid[-1:1:H*1j,-1:1:W*1j]; m*=(1-.55*ss(.35,1.35,np.hypot(xx*.9,yy)))[...,None]
m+=.022*(rs.randn(H,W)[...,None])
m=np.where(car,mix(m,now*1.35,.6),m); save(m,'C')
