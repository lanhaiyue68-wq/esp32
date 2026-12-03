import sys
from PIL import Image, ImageChops
a=Image.open(sys.argv[1]).convert('RGB'); b=Image.open(sys.argv[2]).convert('RGB')
w,h=a.size
d=ImageChops.difference(a,b).convert('L').load()
seen=set(); out=[]
for y in range(0,h,2):
  for x in range(0,w,2):
    if d[x,y]>40 and (x,y) not in seen:
      st=[(x,y)]; seen.add((x,y)); n=0; xs=[];ys=[]
      while st:
        cx,cy=st.pop(); n+=1; xs.append(cx); ys.append(cy)
        for nx,ny in ((cx+2,cy),(cx-2,cy),(cx,cy+2),(cx,cy-2)):
          if 0<=nx<w and 0<=ny<h and (nx,ny) not in seen and d[nx,ny]>40:
            seen.add((nx,ny)); st.append((nx,ny))
      if n>15: out.append((n,min(xs),min(ys),max(xs),max(ys)))
for o in sorted(out,reverse=True)[:12]: print(o)
