import sys, colorsys
from PIL import Image
def look(px,w,h,cx,cy):
    n=wt=0; hs=[]
    for dy in range(-28,29,4):
        for dx in range(-28,29,4):
            x=min(w-1,max(0,int((cx+dx*w/960/w)*w))); y=min(h-1,max(0,int((cy+dy*w/960/h)*h)))
            r,g,b=px[x,y]; n+=1; mx=max(r,g,b); mn=min(r,g,b)
            if mx>216 and mx-mn<0.12*mx: wt+=1
            if mx>153 and mx-mn>0.6*mx:
                hh,_,_=colorsys.rgb_to_hsv(r/255,g/255,b/255); hs.append(hh*360)
    hs.sort(); return wt/n, len(hs)/n, (hs[len(hs)//2] if hs else None)
def dock(path):
    im=Image.open(path).convert('RGB'); w,h=im.size; px=im.load()
    best={}
    for y in (0.93,0.94,0.95,0.96):
        runs={'wechat':[], 'wework':[]}
        x=0.03
        while x<=0.97:
            wt,sat,hu=look(px,w,h,x,y)
            if hu is not None and sat>=0.45 and 140<=hu<=158: runs['wechat'].append(x)
            if hu is not None and wt>=0.6 and sat>=0.08 and 195<=hu<=220: runs['wework'].append(x)
            x+=0.005
        for k,xs in runs.items():
            if not xs: continue
            groups=[[xs[0]]]
            for v in xs[1:]:
                if v-groups[-1][-1]<=0.011: groups[-1].append(v)
                else: groups.append([v])
            g=max(groups,key=len)
            if k not in best or len(g)>best[k][0]: best[k]=(len(g),round(sum(g)/len(g),3),y,len(groups))
    return best
for p in sys.argv[1:]: print(p[-16:], dock(p))
