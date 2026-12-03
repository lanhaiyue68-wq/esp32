import sys, math
from PIL import Image
def at_button(path, dbg=False):
    im=Image.open(path).convert('RGB'); w,h=im.size; px=im.load(); k=w/960
    def L(x,y):
        x=min(w-1,max(0,int(x))); y=min(h-1,max(0,int(y))); r,g,b=px[x,y]; return 0.299*r+0.587*g+0.114*b, max(r,g,b)-min(r,g,b)
    band=0.08
    best=None
    step=max(2,int(4*k))
    for cy in range(int(0.03*h), h, step):
        for cx in range(0, w, step):
            if not (cx<band*w or cx>(1-band)*w or cy>(1-band)*h or cy<band*h): continue
            # centre disk
            ds=[L(cx+dx*k,cy+dy*k) for dx in range(-10,11,5) for dy in range(-10,11,5) if dx*dx+dy*dy<=100]
            ld=sum(v for v,_ in ds)/len(ds)
            if max(c for _,c in ds)>30 or max(v for v,_ in ds)-min(v for v,_ in ds)>24: continue
            bs=[L(cx+33*k*math.cos(a/16*2*math.pi), cy+33*k*math.sin(a/16*2*math.pi)) for a in range(16)]
            lb=sum(v for v,_ in bs)/16
            if ld-lb<20 or max(c for _,c in bs)>30 or max(v for v,_ in bs)-min(v for v,_ in bs)>22: continue
            edges=0; dist=[]
            for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
                found=None
                for r in range(36,58):
                    x=cx+dx*r*k; y=cy+dy*r*k
                    if x<0 or x>=w or y<0 or y>=h: found=('screen',r); break
                    v,_=L(x,y)
                    if abs(v-lb)>25: found=('edge',r); break
                if not found: break
                dist.append(found[1]); edges+= found[0]=='edge'
            if len(dist)<4 or edges<2 or max(dist)-min(dist)>14: continue
            s=ld-lb
            if dbg: print('  cand',cx,cy,round(ld),round(lb),dist)
            if best is None or s>best[0]: best=(s,cx,cy)
    return best and (best[1],best[2],round(best[0]))
for p in sys.argv[1:]:
    print(p[-20:], at_button(p, dbg='-v' in sys.argv))
