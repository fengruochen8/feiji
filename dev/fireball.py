"""Draw original 48px stepped explosion cels on a 4x4 sprite sheet."""
from PIL import Image, ImageDraw
from pathlib import Path
import math,random
sheet=Image.new('RGBA',(192,192))
def dot(draw,x,y,r,c):
 x,y,r=round(x),round(y),round(r)
 if r>0:draw.ellipse((x-r,y-r,x+r,y+r),fill='#'+c)
for frame in range(16):
 im=Image.new('RGBA',(48,48)); d=ImageDraw.Draw(im)
 rng=random.Random(2719)
 t=frame/15
 for n in range(14):
  angle=n*2.399
  reach=(1-(1-t)**3)*rng.uniform(9,21)
  x=24+math.cos(angle)*reach
  y=26+math.sin(angle)*reach*.76-t**2*10
  r=rng.uniform(4.,8.)*(.58+.59*math.sin(math.pi*t**.6))*(1-.66*t)
  dot(d,x,y,r+1,'271933')
  dot(d,x-1,y-1,r,'50324a')
  dot(d,x-1.2,y-2,r*.66,'92505a' if frame<10 else '674359')
 for n in range(12):
  angle=n*2.399+.79
  reach=(1-(1-t)**4)*rng.uniform(8,17)
  x=24+math.cos(angle)*reach
  y=23+math.sin(angle)*reach*.87-t*4.
  r=rng.uniform(7,11)*max(0,1-t*1.45)
  if r>0:
   dot(d,x,y,r+1,'ae2830')
   dot(d,x,y-1,r,'fc541e')
   dot(d,x-1,y-2,r*.72,'ffad25')
   dot(d,x-1,y-1,r*.5,'ffeb60')
 for i in range(16):
  angle=i*2.399
  reach=min(23,6+math.sqrt(t)*rng.uniform(13,23))
  x=24+math.cos(angle)*reach
  y=23+math.sin(angle)*reach+frame*.18
  if frame<10 and i%3:
   d.line((24+(x-24)*(.55+t*.65),23+(y-23)*(.55+t*.65),x,y),fill='#ffce46',width=1)
  elif i%2==0:dot(d,x,y,1,'ff9742')
 if frame<8:
  r=(1-frame/8)*10
  dot(d,24,24,r*1.34,'ff9d26')
  dot(d,24,24,r,'ffdf4c')
  dot(d,23,22,r*.75,'ffffc1')
 sheet.paste(im,((frame%4)*48,(frame//4)*48))
sheet.save(Path(__file__).resolve().parents[1]/'game/combat/flare.png')
