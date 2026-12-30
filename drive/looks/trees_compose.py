"""Probe, 3 of 3: a square from the sheet, the list and a small soft picture of the light, set against the rendered one: python trees_compose.py <folder> <i>_<j>  (CON: the contrast of each family)"""
import json,sys,os,io,glob,time,numpy as np
from PIL import Image
from scipy import ndimage as ndi
sys.path.insert(0,'/home/user/project-odyssey/drive/tools')
S=sys.argv[1]; Q=sys.argv[2]; I,J=map(int,Q.split('_')); o=S+'/tp/'
SP,CP=.573576436,.819152044; T=76.8
orig=np.asarray(Image.open(f'{S}/rd/out/{Q}.png').convert('RGB'),np.float32)/255; n=len(orig); dot=T/n
def book(f):
    sh=np.asarray(Image.open(o+f+'.png').convert('RGBA'),np.float32)/255; sd=np.load(o+f+'_d.npy'); m=json.load(open(o+f+'.json')); got={}
    for c in m['cells']:
        a=slice(c[3],c[3]+c[5]),slice(c[2],c[2]+c[4]); al=sh[a][...,3]; d=sd[a]-c[10]
        at=ndi.distance_transform_edt(~(al>.5),return_distances=False,return_indices=True)
        got[c[0],c[1]]=c,np.dstack([np.clip(sh[a][...,:3],0,1)**2.2*al[...,None],al]),d[tuple(at)].astype(np.float32)
    return got,m
small,M=book('sheet'); big=book('big')[0] if os.path.exists(o+'big_d.npy') else {}; R=M['rot']
lin=lambda a:np.clip(a,0,1)**2.2
unl=lambda a:np.clip(a,0,1)**(1/2.2)
COL={'broadleaf':(.129,.201,.042),'fir':(.106,.195,.054),'spruce':(.082,.166,.044),'shrub':(.062,.093,.025),'pine':(.129,.225,.064)}
t0=time.time()
und=np.asarray(Image.open(f'{S}/rd/out/{Q}_under.png').convert('RGB').resize((n,n),3),np.float32)/255
gy=np.load(f'{S}/rd/out/{Q}_under.npy'); gy=ndi.zoom(gy,n/len(gy),order=1)
vv=((J+1)*T-(np.arange(n)+.5)*dot)[:,None]
Dg=gy*CP-(vv-gy*SP)/CP*SP
C=lin(und); D=Dg+.6; cnt=0; ID=np.zeros((n,n),np.int32)
near={}
Z=np.load(o+'all.npz'); zv=Z['pos'][:,1]*SP+Z['pos'][:,2]*CP
sel=(Z['pos'][:,0]>I*T-9)&(Z['pos'][:,0]<(I+1)*T+9)&(zv<(J+1)*T+4)&(zv>J*T-30)
if 1:
    for nm,p,s,c,rz in zip(*[Z[k][sel] for k in('form','pos','scl','col')],Z['rz'][sel,0]):
        fam=nm.rstrip('0123456789')
        if fam not in COL: fam='spruce' if fam=='larch' else 'broadleaf'; nm=fam+nm[-1]
        if fam=='pine': nm='pine2'
        u,v=p[0],p[1]*SP+p[2]*CP
        if not(I*T-9<u<(I+1)*T+9 and v<(J+1)*T+4 and v+s[2]*CP>J*T-4): continue
        k=(nm,round(rz/(2*np.pi)*R)%R)
        (_,_,x0,y0,w,h,r0,h0,bu,bv,e),im,d=(big if s[0]>4.2 and k in big else small)[k]
        sx=s[0]/r0*M['dot']/dot; sy=(s[2]*CP+s[0]*SP*.6)/(h0*CP+r0*SP*.6)*M['dot']/dot
        nw,nh=max(3,round(w*sx)),max(3,round(h*sy)); sx,sy=nw/w,nh/h
        im=np.stack([np.asarray(Image.fromarray(im[...,q].astype(np.float32)).resize((nw,nh),Image.BICUBIC)) for q in range(4)],-1)
        # the foot on the sheet and in the picture
        fx,fy=(bu/M['dot']-x0)*sx,((-bv)/M['dot']-y0)*sy
        X=round((u-I*T)/dot-fx); Y=round(((J+1)*T-v)/dot-fy)
        jj=np.minimum((np.arange(nh)/sy).astype(int),h-1); ii=np.minimum((np.arange(nw)/sx).astype(int),w-1)
        d=d[jj][:,ii]*(sx*dot/M['dot']); d=d+p[1]*CP-p[2]*SP
        ax,bx,ay,by=max(0,X),min(n,X+nw),max(0,Y),min(n,Y+nh)
        if ax>=bx or ay>=by: continue
        g=slice(ay-Y,by-Y),slice(ax-X,bx-X); t=slice(ay,by),slice(ax,bx)
        A=np.clip(im[g][...,3:],0,1); col=im[g][...,:3]*(c[:3]/np.array(COL[fam]))
        front=(d[g]<D[t])[...,None]
        near.setdefault('l',[]).append((float(p[1]*CP-p[2]*SP),t,A,col,d[g],sorted(COL).index(fam)))
# far to near, by the foot; dot by dot where two crowns meet
for _,t,A,col,d,_f in sorted(near['l'],key=lambda q:-q[0]):
    f=(d<D[t]+.0)[...,None]*A
    C[t]=C[t]*(1-f)+np.clip(col,0,None)*(f>0)*np.where(A>0,f/np.maximum(A,1e-6),0)
    D[t]=np.where((f[...,0]>.5),d,D[t]); cnt+=1; ID[t]=np.where(f[...,0]>.5,cnt,ID[t])
raw=unl(C); print('trees',cnt,'%.1f s'%(time.time()-t0))
FAMS=sorted(COL); TF=np.zeros(cnt+1,int)
for q,x in enumerate(sorted(near['l'],key=lambda q:-q[0]),1): TF[q]=x[5]
CON=json.loads(os.environ.get('CON','{}'))
def low(k):
    """the small soft picture's light on the trees: each tree takes it from its own dots, so no edge is softened"""
    m=n//k; l=Image.fromarray((orig*255+.5).astype(np.uint8)).resize((m,m),Image.BOX); b=io.BytesIO(); l.save(b,'webp',quality=85,method=6)
    L=np.asarray(Image.open(b).convert('RGB').resize((n,n),Image.BICUBIC),np.float32)/255
    down=lambda q:np.asarray(Image.fromarray(q.astype(np.float32)).resize((m,m),Image.BOX).resize((n,n),Image.BICUBIC))
    Y=np.maximum(lin(L),0); Ro=lin(raw); Rl=np.stack([np.maximum(down(Ro[...,q]),0) for q in range(3)],-1)      # (soft like it)
    out=Ro.copy(); sig=k*.6
    def soft(x,mk):
        w=mk.astype(np.float32); g=ndi.gaussian_filter(w,3)+1e-4
        return np.stack([ndi.gaussian_filter(x[...,q]*w,3) for q in range(3)],-1)/g[...,None]+1e-4
    def light(mask,t):
        w=mask.astype(np.float32); g=ndi.gaussian_filter(w,sig)+1e-4
        a=np.stack([ndi.gaussian_filter(Y[t][...,q]*w,sig) for q in range(3)],-1)/g[...,None]
        c=np.stack([ndi.gaussian_filter(Rl[t][...,q]*w,sig) for q in range(3)],-1)/g[...,None]
        r=(a+.0015)/(c+.0015); y=r.mean(-1,keepdims=True)
        return np.clip(y*(r/y)**.6,.04,2.5)
    # what is not a tree: the picture itself, the trees' places filled softly (they cost nearly nothing so)
    hole=ndi.binary_erosion(ID>0,iterations=1); at=ndi.distance_transform_edt(hole,return_distances=False,return_indices=True)
    fl=np.stack([ndi.gaussian_filter(orig[...,q][tuple(at)],12) for q in range(3)],-1); w=ndi.gaussian_filter(hole.astype(np.float32),1.5)[...,None]*hole[...,None]
    rest=np.where(hole[...,None],orig[tuple(at)]*(1-w)+fl*w,orig); b2=io.BytesIO(); Image.fromarray((rest*255+.5).astype(np.uint8)).save(b2,'webp',quality=82,method=6)
    rest=np.asarray(Image.open(b2).convert('RGB'),np.float32)/255; out=lin(rest)
    for q,t in enumerate(ndi.find_objects(ID),1):
        if t is None: continue
        t=tuple(slice(max(0,x.start-3*k),min(n,x.stop+3*k)) for x in t); mk=ID[t]==q; g_=CON.get(FAMS[TF[q]],1.)
        out[t]=np.where(mk[...,None],np.clip(soft(Ro[t],mk)*(np.maximum(Ro[t],1e-4)/soft(Ro[t],mk))**g_,0,1)*light(mk,t),out[t])
    # (nothing of the trees where the ground is: there the picture itself, soft, with the ground's own grain)
    return unl(out),L,b.tell()+b2.tell()
sv=lambda a,f:Image.fromarray((np.clip(a,0,1)*255+.5).astype(np.uint8)).save(o+f)
sv(raw,Q+'_raw.png'); sv(orig,Q+'_orig.png')
for k in (4,8):
    a,L,b=low(k); sv(a,f'{Q}_x{k}.png'); sv(L,f'{Q}_L{k}.png'); print('low 1/%d: %.1f KB'%(k,b/1e3),'err',np.abs(a-orig).mean()*255,'(soft alone',np.abs(L-orig).mean()*255,')')
print('list',cnt*9/1e3,'KB')

b=io.BytesIO(); Image.open(f'{S}/rd/out/{Q}.png').convert('RGB').save(b,'webp',quality=82,method=6); print('the picture as now: %.0f KB'%(b.tell()/1e3), 'trees cover %.0f%%'%((ID>0).mean()*100))
a,_,_=low(4); core=ndi.binary_erosion(ID>0,iterations=2)
hp=lambda x:x.mean(-1)-ndi.gaussian_filter(x.mean(-1),3)
for q,f in enumerate(FAMS):
    mk=core&(TF[ID]==q)
    if mk.sum()>2000: print(f,'contrast wanted/got %.2f'%(hp(orig)[mk].std()/hp(a)[mk].std()),'colour',orig[mk].mean(0).round(3),a[mk].mean(0).round(3))
