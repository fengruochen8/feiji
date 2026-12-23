"""Draw a 4-glyph arcade title and 5x7 avionics font at their native pixel scale."""
from pathlib import Path
from PIL import Image,ImageDraw
p=Path(__file__).resolve().parents[1]/"game/ui"
ink=set()
X=2
def bar(x,y,w,h):
 for row in range(y,y+h):
  for col in range(x,x+w):ink.add((X+col+(21-row)//6,row+2))
def roof():
 bar(9,0,4,2);bar(1,2,20,2);bar(1,4,3,3);bar(18,4,3,3)
 for k in range(4):
  bar(7-k,5+k,3,1);bar(12+k,5+k,3,1)
# 苍
bar(0,2,22,2);bar(4,0,3,6);bar(15,0,3,6)
for k,w in enumerate((3,5,7,9,11)):
 bar(11-w,6+k,w*2,1)
 if k>=2:
  for xx in range(11-(k-1)*2,11+(k-1)*2):ink.discard((X+xx+(15-k)//6,8+k))
bar(0,11,4,1);bar(18,11,4,1)
bar(4,12,14,2);bar(4,14,3,6);bar(15,14,3,3);bar(11,16,6,2);bar(5,19,15,2);bar(18,17,3,3)
# 穹
X+=25;roof()
bar(2,9,17,2);bar(16,11,3,2);bar(3,12,16,2);bar(2,13,3,4);bar(2,15,18,2);bar(17,17,3,3);bar(12,19,7,2)
# 突
X+=25;roof()
bar(1,12,20,2);bar(9,8,4,6);bar(15,9,3,2)
for k in range(6):
 bar(8-k,14+k,4,1);bar(11+k,14+k,4,1)
bar(0,19,6,2);bar(16,19,6,2)
# 击
X+=25
bar(9,0,4,20);bar(2,4,18,3);bar(0,10,22,3);bar(1,14,3,7);bar(18,14,3,7);bar(2,18,18,3)
out=Image.new('RGBA',(105,28))
def val(s):return tuple(bytes.fromhex(s))+(255,)
for y_add in [3,2,1,0]:
 for a,b in ink:
  for i in range(-1,2):
   for j in range(-1,2):
    out.putpixel((a+i,b+j+y_add),val('161034'))
for a,b in ink:
 out.putpixel((a,b+2),val('982b51'))
 out.putpixel((a,b+1),val('ee4639'))
for a,b in ink:
 shade='fffbdc' if b<12 else 'ffe683' if b<16 else 'ffc145' if b<21 else 'ff9231'
 if (a,b-1) not in ink and b<16:shade='fffef6'
 out.putpixel((a,b),val(shade))
out.save(p/'sky-title.png')
abc=['0e11131519110e','040c040404040e','0e11010204081f','1e01010e01011e','02060a121f0202','1f10101e01011e','0e10101e11110e','1f010204080808','0e11110e11110e','0e11110f01010e',
'0e11111f111111','1e11111e11111e','0f10101010100f','1e11111111111e','1f10101e10101f','1f10101e101010','0f10101711110f','1111111f111111','0e04040404040e','0101010111110e','11121418141211','1010101010101f','111b1515111111','11191915131311','0e11111111110e','1e11111e101010','0e11111115120d','1e11111e141211','0f10100e01011e','1f040404040404','1111111111110e','11111111110a04','11111115151b11','11110a040a1111','11110a04040404','1f01020408101f','00000000000606','00060000000600','01010204081010','0000001f000000']
font=Image.new('RGBA',(len(abc)*6,7))
for i,bits in enumerate(abc):
 for y,row in enumerate(bytes.fromhex(bits)):
  for x in range(5):
   if row&(16>>x):font.putpixel((i*6+x,y),(255,255,255,255))
font.save(p/'arcade-5x7.png')
