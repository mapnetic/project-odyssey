"""Trees laid over a large place's picture after its render (Adrian: "can't we put the trees there after the render?"): the sprites of sprites.py, from the north to the south, each with its shadow; a trial of looks, not used by the game yet"""
import json, sys, zlib, math
import numpy as np
from PIL import Image
HERE=__file__.rsplit('/',1)[0]+'/'; P=HERE+'../../data/magura_sat/'
SP,CP,SIDE,N=.573576436,.819152044,76.8,768
KINDS=('birch','spruce','aspen','hazel','lime','beech'); FORMS=(12,12,12,12,6,6)
def load(I,J,stage):
    """picture, how high what stands is, the ground's y; row 0 the north"""
    W,H=len(I)*N,len(J)*N
    pic=np.zeros((H,W,3),np.float32); hide=np.zeros((H//2,W//2),np.float32); gy=np.zeros((len(J)*192,len(I)*192),np.float32)
    pat=json.load(open(P+'h/houses.json'))['patches']
    for i in I:
        for j in J:
            a,b=(i-I[0])*N,(J[-1]-j)*N
            im=Image.open(P+f's/{i}_{j}.webp').convert('RGBA').resize((N,N),Image.LANCZOS)
            hi=np.asarray(Image.open(P+f's/{i}_{j}.png').convert('L').resize((N//2,N//2),Image.NEAREST)).astype(np.float32)*.2
            for p in pat:
                if p['stage']==stage and p['square']==[i,j]:
                    q=Image.open(P+'h/'+p['file']+'.webp').convert('RGBA'); im.alpha_composite(q,tuple(p['at']))
                    h2=np.asarray(Image.open(P+'h/'+p['file']+'.png').convert('LA')).astype(np.float32); x,y=p['at'][0]//2,p['at'][1]//2
                    s=hi[y:y+h2.shape[0],x:x+h2.shape[1]]; k=h2[:s.shape[0],:s.shape[1]]; s[:]=np.where(k[...,1]>127,k[...,0]*.2,s)
            f=P+f's/{i}_{j}_lost.webp'
            try: im.alpha_composite(Image.open(f).convert('RGBA').resize((N,N)))
            except FileNotFoundError: pass
            pic[b:b+N,a:a+N]=np.asarray(im)[...,:3]; hide[b//2:b//2+N//2,a//2:a//2+N//2]=hi
            by=zlib.decompress(open(P+f's/{i}_{j}.bin','rb').read())
            gy[b//4:b//4+192,a//4:a//4+192]=np.frombuffer(by[:192*192*4],'<f4').reshape(192,192)
    return pic,hide,gy
lin=lambda c:(c/255.)**2.2
SPR={}
INSIDE=(.30,.30,.36,.36,.42,.42)
import os
G=json.load(open(HERE+'grade.json')) if os.path.exists(HERE+'grade.json') else None
def tone(c,k):
    if G is None: return c
    g=np.array(G[k if len(G)>1 else 0]); return g[:3]*np.clip(c,1e-4,1)**g[3:]
def sprite(k,n,high):
    s=round(high/10*20)/20
    if (k,n,s) not in SPR:
        q=Image.open(f'{HERE}trees/{KINDS[k]}_{n%FORMS[k]}.webp').convert('RGBA')
        a=np.asarray(q).astype(np.float32); a[...,3]=np.where(a[...,3]<14,0,a[...,3]); 
        a[...,:3]*=a[...,3:]/255                                   # premultiplied
        im=[Image.fromarray(a[...,c]).resize((round(320*s),round(180*s)),Image.BOX if s<1 else Image.BICUBIC) for c in range(4)]
        a=np.clip(np.stack([np.asarray(c) for c in im],-1),0,255)
        al=a[...,3:]; lum=a[...,:3].max(-1,keepdims=True)
        dark=(lum<al*.06)                                          # the shadow on the ground
        crown=np.where(dark,0,al)/255; sh=np.where(dark,al,0)/255
        r_=np.clip((130*s-np.arange(a.shape[0])[:,None,None])/(82*s),0,1)     # (0 its foot, 1 its top: a wood is dark inside)
        a[...,:3]=np.where(dark,0,tone(a[...,:3]/np.maximum(al,1),k)*(INSIDE[k]+(1-INSIDE[k])*r_**.9)*al)
        ys,xs=np.nonzero(al[...,0]>4); b=(ys.min(),ys.max()+1,xs.min(),xs.max()+1)
        cut=lambda q:q[b[0]:b[1],b[2]:b[3]]
        SPR[k,n,s]=(cut(np.where(dark,0,a[...,:3])),cut(crown),cut(sh),200*s-b[2],130*s-b[0])
    return SPR[k,n,s]
SHADE=np.array([.36,.40,.48],np.float32)
TINT=np.array([[.76,.98,.88],[1.0,1.06,1.0],[.84,.88,.86],[.82,.87,.82],[.82,.87,.86],[.84,.88,.86]],np.float32)
def lay(pic,trees,u0,v1,grade=lambda c,a:c,near=None):
    """trees: (kind, form, u, v, high, y)"""
    H,W=pic.shape[:2]
    for k,n,u,v,h,y in sorted(trees,key=lambda t:-t[5]):
        c,a,sh,fx,fy=sprite(k,n,h)
        x,yy=round((u-u0)*10-fx),round((v1-v)*10-fy)
        w=(math.sin(u*12.9898+y*78.233)*43758.5453)%1; w2=(math.sin(u*39.35+y*11.135)*24634.63)%1
        c=c*(TINT[k]*(.84+.34*w)*np.array([.97+.13*w2,1,.95],np.float32)); c=np.minimum(c,a*255)
        x0,y0,x1,y1=max(x,0),max(yy,0),min(x+a.shape[1],W),min(yy+a.shape[0],H)
        if x0>=x1 or y0>=y1: continue
        t=np.s_[y0-yy:y1-yy,x0-x:x1-x]; p=pic[y0:y1,x0:x1]
        a_,s_=a[t],sh[t]
        if near is not None:
            m=near[y0:y1,x0:x1,None]<y-1.0; a_=np.where(m,0,a_); s_=np.where(m,0,s_)
            col=np.where(m,0,grade(c[t],a_))
        else: col=grade(c[t],a_)
        p*=1-s_*(1-SHADE); p*=1-a_; p+=col
    return pic
