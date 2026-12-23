"""Offline mesh bakery. Run from SkyAssault with python dev/world.py."""
import numpy as np, struct
from PIL import Image
from pathlib import Path
from math import pi
root=Path(__file__).resolve().parents[1]/'game/world'
rng=np.random.default_rng(2304)
N=385
R=7680.
cell=2*R/(N-1)
z,x=np.mgrid[-R:R:complex(N),-R:R:complex(N)]
def noise(x,z,s,repeat=256):
 a=rng.uniform(-1,1,(repeat,repeat))
 u,v=x/s,z/s
 i,j=np.floor(u).astype(int),np.floor(v).astype(int)
 u-=i; v-=j
 u=u*u*(3-2*u);v=v*v*(3-2*v)
 def at(b,c):return a[(j+c)%repeat,(i+b)%repeat]
 return ((1-u)*at(0,0)+u*at(1,0))*(1-v)+((1-u)*at(0,1)+u*at(1,1))*v
def sat(t):return np.clip(t,0,1)
def mix(a,b,f):return np.asarray(a)+(np.subtract(b,a))*sat(f)[...,None]
def rgb(c):return np.array(list(bytes.fromhex(c)),float)
# Start facing north at the mouth of a lagoon. The coastline snakes left then right.
islands=[
(-1090,1610,842,518,.48,148),(-665,1160,426,338,-.18,84),(-409,1690,188,336,.32,58),(-210,930,90,175,-.2,28),
(1395,1350,846,848,-.5,254),(1080,520,615,590,.3,165),(1740,50,740,1040,.53,437),
(284,-480,851,653,-.3,229),(-68,-742,752,470,.25,170),(930,-1350,679,590,.5,389),
(-2756,185,799,1345,.5,329),(-1770,-1216,789,468,.06,276),(-2130,-2153,1258,635,-.32,317),
(-1460,2988,788,538,-.38,182),(1160,3760,1210,726,.41,369),
(3010,2190,786,1539,-.55,427),(-3690,3448,1240,1544,.05,520),
(-4820,-1220,1003,1967,-.26,622),(3940,-2234,1596,1438,-.4,655),
(-670,-3760,1442,963,-.1,479),(1895,-4300,1324,1495,-.5,468),
(4850,3390,832,1224,.5,451),(-2970,-4960,1478,928,-.39,525),(-470,5565,2382,554,.25,325)]
for i in range(38):
 ang=2*pi*i/38; rad=rng.uniform(6600,8800)
 islands.append((rad*np.cos(ang),rad*np.sin(ang),rng.uniform(1180,2600),rng.uniform(1250,2550),ang,rng.uniform(470,1130)))
for i in range(50):
 cx,cz=rng.uniform(-5600,5600,2)
 if (-2400<cx<1500 and -1500<cz<2800):continue
 islands.append((cx,cz,rng.uniform(110,330),rng.uniform(130,420),rng.uniform(-2,2),rng.uniform(30,107)))
X=x+noise(x,z,408)*105+noise(x,z,92)*37
Z=z+noise(x,z,419)*101+noise(x,z,90)*30
h=np.full_like(x,-220.)
for cx,cz,w,d,r,high in islands:
 dx=X-cx;dz=Z-cz
 q=np.hypot((dx*np.cos(r)-dz*np.sin(r))/w,(dx*np.sin(r)+dz*np.cos(r))/d)
 k=1-q
 h=np.maximum(h,np.where(k>=0,high*(k*.54+k**2*.46),k*110))
h+= (noise(x,z,340)*.44+noise(x,z,117)*.28+noise(x,z,55)*.09)*np.clip(h,5,330)
h+= (noise(x,z,155)+noise(x,z,59)*.51)*np.clip(0.1*h+3,1,22)
h=np.where(h>95,h+sat((h-95)/125)*np.sin(h*.047)*12,h)
h=np.where(h>0,h*1.06,h)
h.astype('<f4').tofile(root/'height.bin')
Image.fromarray(np.uint8(sat((h+110)/165)*255)).save(root/'lagoon.png')
dz,dx=np.gradient(h,cell)
slope=np.hypot(dx,dz);light=np.clip((dx*.74+dz*.8+.43)/np.sqrt(1+slope*slope),-1,1)
veg=noise(x,z,276)*.45+noise(x,z,543)*.4+noise(x,z,116)*.16
stone=sat((slope-.44)*3+sat((h-126)/127)*1.25)
grass=mix(rgb('567752'),rgb('cfaf4c'),.6+veg*1.5)
grass=mix(grass,rgb('ae472d'),(veg-.01)*2.8)
rock=mix(rgb('554564'),rgb('a47a77'),.4+veg*.55+noise(x,z,100)*.35)
rock=mix(rock,rgb('e7d0cd'),(h-415+noise(x,z,257)*70)/295)
col=mix(grass,rock,stone)
col=mix(col,rgb('ebbd76'),(12-h)*.17)
col=mix(col,rgb('9a704f'),(-h+1)/12)
col=col*np.clip(.80+light[...,None]*np.array([.5,.41,.24]),.42,1.42)+np.array([8,7,23])*(1-light[...,None])
# indexed terrain with shared normals baked into color, unlit runtime
def batch(f,points,c,ids):
 points=points.reshape(-1,3);c=c.reshape(-1,3);ids=ids.reshape(-1)
 f.write(struct.pack('<II',len(points),len(ids)))
 f.write(points.astype('<f4').tobytes())
 f.write((np.column_stack([np.clip(c,0,255),np.full(len(c),255)])/255.).astype('<f4').tobytes())
 f.write(ids.astype('<i4').tobytes())
def ground(f):
 xyz=np.stack([x,h,z],axis=-1)
 a=np.arange(N*N).reshape(N,N)[:-1,:-1]
 a=a[np.maximum.reduce([h[:-1,:-1],h[1:,:-1],h[:-1,1:],h[1:,1:]])>-3]
 ids=a[:,None]+[0,1,N,N,1,N+1]
 batch(f,xyz,col,ids)
def sample(t,x,z):
 u=(x+R)/cell;v=(z+R)/cell
 i=np.clip(u.astype(int),0,N-2);j=np.clip(v.astype(int),0,N-2)
 u-=i;v-=j
 return (t[j,i]*(1-u)+t[j,i+1]*u)*(1-v)+(t[j+1,i]*(1-u)+t[j+1,i+1]*u)*v
def forest(f):
 xx,zz=rng.uniform(-6430,6430,(2,82500))
 y=sample(h,xx,zz)
 density=noise(xx,zz,216)+.35*noise(xx,zz,607)
 chosen=(y>7)&(y<210)&(sample(slope,xx,zz)<.61)&(density>-.48)
 xx,zz,y=xx[chosen],zz[chosen],y[chosen]
 val=noise(xx,zz,227)*.5+noise(xx,zz,671)*.44+noise(xx,zz,92)*.22+rng.normal(0,.065,len(xx))
 # Sprite row alternates warm maple, ochre birch, spruce and shadow-purple groves.
 row=np.array([0,0,5,1,1,2,2,3,4,4,7])[np.clip(((val+.91)*6.25).astype(int),0,10)]
 variant=rng.integers(0,8,len(xx))
 row=np.where((variant==7)&(row==0),6,row)
 tile=row*8+variant
 print(len(xx),'autumn crowns')
 # Ground occlusion and long cast shadows baked along the sunset direction.
 shade=np.zeros((1536,1536),np.float32)
 shapes=[]
 v,u=np.mgrid[-10:11,-10:11]
 for rad in range(13,36):
  k=(u*.50+v*.866)
  j=(u*.866-v*.50)
  alpha=np.maximum(sat(1.-(k/(rad*.156))**2-(j/(rad*.112))**2),sat(1.-((k-rad*.094)/(rad*.172))**2-(j/(rad*.084))**2)*.81)
  shapes.append(sat(alpha*1.6))
 radii=rng.uniform(14,35,len(xx))
 for u,v,rad in zip(((xx+R)/10).astype(int),((zz+R)/10).astype(int),radii):
  q=shade[v-10:v+11,u-10:u+11]
  np.maximum(q,shapes[int(rad)-13],out=q)
 Image.fromarray((shade*255).astype('u1')).save(root/'shade.png')
 groups=((xx+7000)//1750+8*((zz+7000)//1750)).astype(int)
 for group in np.unique(groups):
  m=groups==group;n=int(m.sum());r=radii[m]
  # Four identical anchor positions. Vertex color bytes encode UV, height and sprite.
  center=np.stack((xx[m],y[m]-r*.16,zz[m]),axis=1)
  data=np.zeros((n,4,4),float)
  data[:,:,:2]=np.array([[0,0],[1,0],[1,1],[0,1]])*255
  data[:,:,2]=np.round(r[:,None]*4.)
  data[:,:,3]=tile[m,None]
  f.write(struct.pack('<II',n*4,n*6))
  f.write(np.repeat(center,4,axis=0).astype('<f4').tobytes())
  f.write((data/255.).astype('<f4').tobytes())
  f.write((np.arange(n)[:,None]*4+[0,1,2,2,3,0]).astype('<i4').tobytes())
with open(root/'islands.bin','wb') as f:ground(f);forest(f)
# Distant serrated ridges carry the horizon beyond the playable bay.
with open(root/'horizon.bin','wb') as f:
 for j,rad in enumerate((11600,14400,17400)):
  a=np.linspace(0,2*pi,385)
  pos=[];colors=[]
  peak=1200+j*260+np.sin(a*9+j*4)*380+np.sin(a*15+j*6)*230+rng.uniform(-155,155,len(a))+175*np.cos(a*34)
  peak[-1]=peak[0]
  for k in range(4):
   r=rad-(3-k)*520+rng.uniform(-250,250,len(a));r[-1]=r[0]
   pos.append(np.stack((np.cos(a)*r,np.maximum(peak,0)*k/3-80,np.sin(a)*r),axis=1))
   colors.append(mix(rgb('615074'),rgb('fad3aa'),(k*.085+j*.19+rng.random(len(a))*.23)))
  ids=np.arange(384*3).reshape(3,384)+np.arange(3)[:,None]
  batch(f,np.vstack(pos),np.vstack(colors),ids.reshape(-1,1)+[0,1,385,1,386,385])
# Seamless texture used by the sea and the stylized cloud layers.
v,u=np.mgrid[0:512,0:512]
def fbm():
 return sum(noise(u,v,512/p,repeat=p)*(.59**i) for i,p in enumerate([5,10,20,40,80,160]))
im=np.stack([fbm(),fbm(),noise(u,v,3.2,160)+noise(u,v,1,512)*.43],axis=-1)
Image.fromarray(np.uint8(255*sat(.5+im*.33))).save(root/'air.png')
