"""Bake flat material colors & normals in a single jet stream."""
from pathlib import Path
import numpy as np
import struct
p=Path(__file__).resolve().parents[1]
base=p/'art/jet'
mats={}
for line in (base/'stormwing.mtl').read_text().splitlines():
 a=line.split()
 if not a:continue
 if a[0]=='newmtl': current=a[1]
 if a[0]=='Kd':mats[current]=[float(x) for x in a[1:4]]
v=[];tri=[];cs=[];ns=[]
for row in (base/'stormwing.obj').read_text().splitlines():
 a=row.split()
 if not a:continue
 if a[0]=='v':v.append(np.array(a[1:],float))
 if a[0]=='usemtl':c=mats[a[1]]
 if a[0]=='f':
  verts=[v[int(k.split('/')[0])-1] for k in a[1:]]
  for k in range(1,len(verts)-1):
   t=np.array([verts[0],verts[k],verts[k+1]])
   normal=np.cross(t[1]-t[0],t[2]-t[0])
   if np.linalg.norm(normal)<1.e-7: continue
   normal/=np.linalg.norm(normal)
   # Mirrored panel shells have reversed top caps. Correct them for the ink pass.
   if abs(normal[1])>.65 and t[:,1].mean()>.01 and normal[1]<0:
    normal=-normal
    t=t[::-1]
   tri.extend(t[::-1]);ns.extend([normal]*3);cs.extend([c]*3)
with open(p/'game/world/jet.bin','wb') as f:
 f.write(struct.pack('<i',len(tri)))
 for part in (tri,ns,cs):f.write(np.array(part,'<f4').tobytes())
print('Jet triangles',len(tri)//3)
