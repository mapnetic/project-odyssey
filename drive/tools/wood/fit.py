"""grade.json: the sprites' colours fitted to the six houses' woods as they were rendered"""
import lay as L; from lay import *
I,J=[1,2],[8,9]; rng=np.random.default_rng(1)
wild,_,_=load(I,J,0); ruin,_,_=load(I,J,1)
T=[(t[0],int(rng.integers(12)),t[1],t[2]*SP+t[3]*CP,t[4],t[2]) for v in json.load(open(P+'h/trees.json')).values() for t in v]
g=np.array([1,1,1,1,1,1.]); q=[10,25,50,75,90]
for it in range(5):
    L.G=[g.tolist()]; L.SPR.clear()
    mine=L.lay(ruin.copy(),T,76.8,768.0); d=(np.abs(wild-ruin).max(-1)>25)&(np.abs(mine-ruin).max(-1)>25)
    for c in range(3):
        a,b=(np.log(np.maximum(np.percentile(x[d][:,c],q),3)/255) for x in (mine,wild))
        k,o=np.polyfit(a,b,1); k=np.clip(k,.7,1.4); o=np.mean(b-k*a)
        g[c]=np.exp(o)*g[c]**k; g[3+c]*=k
    print(it,g.round(2),mine[d].mean(0).round(),wild[d].mean(0).round())
G=[g.tolist()]*6
# the broad-leaved ones as the crowns of the old trees that stand on the map (Adrian: "the prerendered trees look different from the new ones")
st=zlib.decompress(open(P+'stand.bin','rb').read()); n=np.frombuffer(st[:12],'<i4'); o=12+n[0]*24
old=np.frombuffer(st[o:o+n[1]*12],'<f4').reshape(-1,3); pic,hide,gy=load([0,1,2,3],[7,8,9],1); at=np.kron(gy,np.ones((2,2)))-hide; got=[]
for x,y,h in old:
    if 6<x<300 and h>6:
        c=int(x*5); r=np.nonzero((np.abs(at[:,c]-y)<1)&(hide[:,c]>3))[0]
        for i in r[::3]: got.append(pic[i*2:i*2+2,c*2-6:c*2+6].reshape(-1,3))
got=np.vstack(got); q=[15,30,50,70,85,95]
for k in (2,3,4,5):
    e=np.array([1,1,1,1,1,1.])
    for it in range(6):
        L.G=[e.tolist()]*6; L.SPR.clear(); px=[]
        for f in range(FORMS[k]):
            c,a,_,_,_=L.sprite(k,f,10.); px.append(c[a[...,0]>.9])
        px=np.vstack(px)
        for c in range(3):
            a,b=(np.log(np.maximum(np.percentile(v[:,c],q),3)/255) for v in (px,got)); t,_=np.polyfit(a,b,1); t=np.clip(t,.8,1.25); s=np.mean(b-t*a); e[c]=np.exp(s)*e[c]**t; e[3+c]*=t
    G[k]=e.tolist(); print(KINDS[k],px.mean(0).round(),got.mean(0).round())
json.dump(G,open(HERE+'grade.json','w'))
