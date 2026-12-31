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
json.dump([g.tolist()],open(HERE+'grade.json','w'))
