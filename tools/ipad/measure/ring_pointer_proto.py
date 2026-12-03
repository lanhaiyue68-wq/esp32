import sys, math
from PIL import Image
def hue(r,g,b):
    mx=max(r,g,b); mn=min(r,g,b); d=mx-mn
    if d==0: return 0
    if mx==r: h=((g-b)/d)%6
    elif mx==g: h=(b-r)/d+2
    else: h=(r-g)/d+4
    return h*60
def ring(path, top=0.03, dbg=False):
    img=Image.open(path).convert('RGB'); w,h=img.size; px=img.load()
    s=2; gw=w//s; gh=h//s; k=w/960
    sat=[False]*(gw*gh); hu=[0.0]*(gw*gh); strong=[False]*(gw*gh)
    for gy in range(int(top*gh),gh):
        for gx in range(gw):
            r,g,b=px[gx*s,gy*s]; mx=max(r,g,b); mn=min(r,g,b)
            if mx>120 and mx-mn>100:
                sat[gy*gw+gx]=True; hu[gy*gw+gx]=hue(r,g,b); strong[gy*gw+gx]= mx-mn>150
    def hd(a,b): d=abs(a-b)%360; return min(d,360-d)
    seen=[False]*(gw*gh); res=[]
    for st in range(gw*gh):
        if not strong[st] or seen[st]: continue
        seed=hu[st]; stack=[st]; seen[st]=True; cells=[]
        while stack:
            c=stack.pop(); cells.append(c); cx=c%gw; cy=c//gw
            for n in ((c-1) if cx>0 else -1,(c+1) if cx<gw-1 else -1,c-gw,c+gw):
                if 0<=n<gw*gh and sat[n] and not seen[n] and hd(hu[n],seed)<25:
                    seen[n]=True; stack.append(n)
        xs=[c%gw for c in cells]; ys=[c//gw for c in cells]
        x0,x1,y0,y1=min(xs),max(xs),min(ys),max(ys)
        bw=(x1-x0+1)*s; bh=(y1-y0+1)*s
        if not (24*k<=bw<=48*k and 24*k<=bh<=48*k) or abs(bw-bh)>0.15*max(bw,bh): continue
        cxp=(x0+x1+1)/2*s; cyp=(y0+y1+1)/2*s; R=max(bw,bh)/2
        ds=[math.hypot(x*s+1-cxp,y*s+1-cyp) for x,y in zip(xs,ys)]
        band=sum(1 for d in ds if 0.5*R<=d<=1.15*R)/len(ds)
        octs=set(int(((math.atan2(y*s+1-cyp,x*s+1-cxp)+math.pi)/(2*math.pi))*8)%8 for x,y in zip(xs,ys))
        # inner disk: no same-hue saturated cells
        inner=0; innerSat=0
        for gy in range(int((cyp-0.4*R)/s),int((cyp+0.4*R)/s)+1):
            for gx in range(int((cxp-0.4*R)/s),int((cxp+0.4*R)/s)+1):
                if math.hypot(gx*s+1-cxp,gy*s+1-cyp)<0.4*R:
                    inner+=1
                    if sat[gy*gw+gx] and hd(hu[gy*gw+gx],seed)<25: innerSat+=1
        n=len(cells)*s*s; area=math.pi*R*R
        def lum(x,y):
            r,g,b=px[min(w-1,max(0,int(x))),min(h-1,max(0,int(y)))]; return 0.299*r+0.587*g+0.114*b
        ins=[lum(cxp+dx,cyp+dy) for dx in range(-int(0.4*R),int(0.4*R)+1,2) for dy in range(-int(0.4*R),int(0.4*R)+1,2) if dx*dx+dy*dy<(0.4*R)**2]
        outs=[lum(cxp+1.4*R*math.cos(a/16*2*math.pi),cyp+1.4*R*math.sin(a/16*2*math.pi)) for a in range(16)]
        li=sum(ins)/len(ins); lo=sum(outs)/len(outs)
        if dbg: print('   lum in %.0f out %.0f'%(li,lo))
        ok= (li<190 or li<0.85*lo) and band>=0.97 and len(octs)==8 and inner>0 and innerSat/inner<0.1 and 0.15*area<=n<=0.7*area
        if dbg and bw>=16*k: print('  cand',(round(cxp),round(cyp)),bw,bh,'band%.2f'%band,len(octs),'inner%d/%d'%(innerSat,inner),'n/area%.2f'%(n/area),ok)
        if ok: res.append((round(cxp),round(cyp),bw,bh))
    return res
for p in sys.argv[1:]:
    print(p, ring(p, dbg='-v' in p))
