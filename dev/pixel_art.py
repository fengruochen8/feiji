"""Build the game's indexed pixel sprites. Pure procedural output, no third-party art."""
from pathlib import Path
import math, random
import numpy as np
from PIL import Image,ImageDraw
DIR=Path(__file__).resolve().parents[1]/'game/world'
def col(s):
 return tuple(bytes.fromhex(s.lstrip('#')))
def ramp(s):
 return list(map(col,s.split()))
def tree_atlas():
 # The map's hue groups share an ink value, distinct midtones and bright sunlit rims.
 leaves=[
 '211934 312546 253856 285369 32777a 63977d a8ba74',
 '231635 40203f 71234b b42448 e63b42 ff7740 ffbb53',
 '281837 502041 9f2a3e da4233 f76524 ff9c32 ffde6a',
 '271835 632440 b24231 e86922 ff982a ffc33b fff48b',
 '301933 673039 a2552b dc8025 ffba24 ffe04d fff7a2',
 '171631 2b1e41 572049 911e4b bf284c ec4854 ff9860',
 '1b193e 342049 59305b 74356a b34072 ec6a75 ffab77',
 '182040 2d254d 363d58 426159 70884a b0b63f fdda61']
 sheet=Image.new("RGBA",(32*8,40*8))
 for r,p in enumerate(leaves):
  ink=ramp(p)+ramp('2e1933 51243a 8f4231 c56f3b')
  for j in range(8):
   rng=random.Random(7214+j)
   def rand(k):return rng.randrange(k)
   pic=Image.new('L',(32,40),255);d=ImageDraw.Draw(pic)
   # Narrow trunk, roots and crooked branches.
   d.polygon([(14,26),(18,19),(17,36),(21,38),(11,38),(14,36)],7)
   d.line([(16,22),(15,36),(14,37)],9,2)
   d.line([(15,26),(14,36)],10,1)
   for side in [-1,1]:
    d.line([(16,34),(16+side*4,29),(16+side*10,25)],7,2)
    d.line([(16,32),(16+side*5,28)],9)
   if j in (2,7):
    # tiered cedar
    for k in range(4):
     y0=32-6*k
     w=14-k*3
     for x in range(-w,w+1):
      length=round((1-abs(x)/w)*10)+rand(3)
      b=y0-rand(3)
      d.line([(16+x,b),(16+x,b-length)],1)
      d.line([(16+x,b-2),(16+x,b-length)],2 if x>=1 else 3)
      d.line([(16+x,b-length),(16+x,b-length+rand(4))],(6 if x<-2 else 4) if rand(4)>0 else 3)
   else:
    shape=[(15,26,10),(9,21,8),(23,21,7),(16,17,11),(21,13,7),(10,12,6),(16,8,6)]
    for idx,(cx,cy,rad) in enumerate(shape):
     cx+=rand(3)-1;cy+=rand(4)-2
     if j==1 or j==5:rad-=1
     if j==4:cy+=2
     if j==6:rad=int(rad*.76)
     # Composite asymmetric clumps in shade-to-light order.
     for xx in range(-rad-1,rad+2):
      x=cx+xx
      h=math.sqrt(max(0,rad*rad-xx*xx))*.84
      top=round(cy-h)-rand(3);b=round(cy+h)+rand(2)
      s=int(idx>2)+int(idx>5)
      b0=1 if xx>0 else 2
      d.line([(x,top),(x,b)],b0)
      d.line([(x,top),(x,b-rand(4)-1)],2+int(xx<1))
      rim=round(cy+h*.04-xx*.28)-rand(3)
      if rim>top:d.line([(x,top),(x,rim)],min(5,3+int(xx<0)+int(idx>3)))
      if xx<rad*.45:
       d.line([(x,top),(x,top+rand(3))],min(6,4+s+rand(2)))
     for _ in range(8):
      dx=rand(2*rad)-rad;dy=rand(rad)-rad//2
      x=cx+dx;y=cy+dy
      d.line([(x,y),(x+1+rand(2),y)],max(2,min(6,3+int(dx<0)+int(dy<1)+rand(2))))
   a=np.array(pic)
   dst=Image.new('RGBA',pic.size)
   for y in range(40):
    for x in range(32):
     value=a[y,x]
     if value==255 and y<38 and x>0 and (a[y,x-1]!=255 or a[y-1,x]!=255):value=0
     if value!=255:dst.putpixel((x,y),ink[value]+(255,))
   sheet.paste(dst,(32*j,40*r))
 sheet.save(DIR/'grove.png')

def cloud_atlas():
 # Cylindrical map of sculpted cloud banks. Tones are palette indices.
 rng=random.Random(721)
 W=1344;H=224
 out=Image.new('L',(W,H));brush=ImageDraw.Draw(out)
 parts=[]
 def cluster(cx,y,r,s):
  parts.append((cx,y,r))
 def paint():
  # Paint the entire outline of a cloud before any of its shadows.
  for layer in range(1,5):
   for cx,y,r in parts:
    for shift in [-W,0,W]:
     x=cx+shift
     if x < -r-4 or x >= W+r+4:continue
     padding=[0,0,1,2,3][layer]
     lift=[0,0,2,4,7][layer]
     center=y+round(lift*(.48+.027*r))
     width=r-padding
     height=int(r*.75)-padding
     if width<2 or height<2:continue
     brush.ellipse((x-width,center-height,x+width,center+height),fill=layer)
  parts.clear()
 for _ in range(74):
  cx=rng.randrange(W);base=rng.randint(58,182)
  if base>118 and cx<400:continue
  width=rng.randint(15,53)
  for i in range(-width,width,8):
   r=int((1-abs(i/width))**1.3*width*.35)+rng.randint(3,8)
   cluster(cx+i,base+int(i*.065)-r//2,r,4)
  paint()
 # Deliberate near-sunset silhouettes, a window for the solar disk.
 for px,py,w,h in [(110,167,52,14),(-43,138,58,12),(213,177,60,18),(274,201,44,9),(-205,177,56,12),(22,197,54,7),(-303,190,55,21),(454,176,34,8),(518,166,69,17),(580,204,62,8)]:
  cx=W//2+px
  for i in range(-w,w,7):
   r=max(3,round((1-abs(i/w))**.78*h)+rng.randrange(-1,4))
   cluster(cx+i,py-r//2+rng.randrange(-2,3),r,4)
  paint()
  for i in range(10):
   ax=cx+rng.randint(-w,w);ay=py+rng.randint(2,8)
   brush.line((ax,ay,ax+rng.randint(5,36),ay),rng.choice((1,2,3)),1)
 # Iridescent high altitude streaks broken into horizontal bars.
 for _ in range(116):
  x=rng.randrange(W);y=rng.randrange(86,217);w=rng.randrange(6,43)
  brush.line((x,y,x+w,y),rng.choice((5,5,6)),1)
  if rng.random()<.42:brush.line((x-5,y+2,x+w//2,y+2),5)
 ar=np.array(out)
 # Keep the sun and the surrounding sky clear for the opening bearing.
 ar[153:212,512:598]=np.where(ar[153:212,512:598]<5,0,ar[153:212,512:598])
 Image.fromarray((ar*36).astype('u1')).save(DIR/'vapor.png')
def icon():
 rows=[
 '...............xx...............',
 '...............ww...............',
 '..............xwwx..............',
 '..............xwwx..............',
 '.............xwwbbx.............',
 '.............xwyybx.............',
 '............xxgyyxxx............',
 '............xwgoobxx............',
 '..........x.xwbggbxx.x..........',
 '..........xxwwbbbbbbxx..........',
 '..........xwwwgbbgwwbx..........',
 '........xxwwwwxbbxwwbbxx........',
 '......xxwwwbbwxbbxwbbbbxxx......',
 '....xxwwbbxxwwxbbxwwxxbbbbxx....',
 '..xxwbbbxxwwwwxbbxwwwwxxbbbbxx..',
 '.xrbbxxwwwbxbwgbbgbwbxbwwxxbbrx.',
 '.rrrrwwwbbbxrbxbbxbrxbbwwwbrrrr.',
 '.xxxxxxxxxxxrbxbbxbrxxxxxxxxxxx.',
 '...........xwwxbbxwwx...........',
 '..........xwbbxxxxbbwx..........',
 '.........xwwxggxxggxwwx.........',
 '........xxxxxyyxxyyxxxxx........',
 '............xwwxxwwx............',
 '.............yy..yy.............',
 '.............oo..oo.............']
 pix=dict(zip('xwbgyor',ramp('151336 fff4cf 929fd8 4962a0 ffd343 ff8c28 f5454b')))
 a=Image.new('RGB',(48,48));d=ImageDraw.Draw(a)
 for y in range(48):
  d.line((0,y,47,y),fill=ramp('251753 453075 8c3c86 de4a66 ff7940 ffba47 422960 222048')[min(7,y//6)])
 d.ellipse((8,7,40,39),fill=col('ffda69'))
 for y,line in enumerate(rows):
  for x,c in enumerate(line):
   if c in pix:a.putpixel((x+8,y+11),pix[c])
 a.resize((480,480),Image.Resampling.NEAREST).save(DIR/'arcade.png')
if __name__=='__main__':tree_atlas();cloud_atlas();icon()
