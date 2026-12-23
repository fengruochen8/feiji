"""Offline proof renders. Camera A is exactly (0,8,27) toward origin."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT=Path(__file__).parent
COL={"hull_light":"#aebfc1","hull_dark":"#364b52","panel_mid":"#55777f","panel_light":"#c6dddd","panel_navy":"#0c202d","canopy_gold":"#ef842d","canopy_hi":"#ffe08b","accent_red":"#e73220","engine_metal":"#b7cdcc","intake_void":"#070d10","engine_void":"#04090c","engine_glow":"#ff5710"}
vs=[]; fs=[]; material="hull_light"
for row in (ROOT/'stormwing.obj').read_text(encoding='utf-8').splitlines():
    p=row.split()
    if not p: continue
    if p[0]=='v': vs.append(np.array(list(map(float,p[1:4]))))
    elif p[0]=='usemtl': material=p[1]
    elif p[0]=='f': fs.append((material,[int(n.split('/')[0])-1 for n in p[1:]]))
vs=np.array(vs)

def render(name, cam, target, size=(980,650), fov=44):
    cam=np.array(cam,dtype=float); target=np.array(target,dtype=float)
    forward=(target-cam); forward/=np.linalg.norm(forward)
    world_up=np.array([0.,1.,0.])
    # Looking straight down has no meaningful Y-up screen vector. Use -Z as
    # screen-up then, keeping the top view stable and centered on the nose.
    if abs(float(forward@world_up))>.98: world_up=np.array([0.,0.,-1.])
    right=np.cross(forward,world_up); right/=np.linalg.norm(right)
    up=np.cross(right,forward)
    rel=vs-cam; x=rel@right; y=rel@up; z=rel@forward
    focal=size[0]/(2*np.tan(np.radians(fov)/2)); sx=size[0]/2+x*focal/z; sy=size[1]/2-y*focal/z
    light=np.array([-.45,.78,.55]); light/=np.linalg.norm(light)
    drawlist=[]
    for mat,idx in fs:
        zz=z[idx]
        if np.min(zz)<=.15: continue
        pts=np.column_stack((sx[idx],sy[idx]));
        normal=np.cross(vs[idx[1]]-vs[idx[0]],vs[idx[2]]-vs[idx[0]]); length=np.linalg.norm(normal)
        if length: normal/=length
        shade=.64+.36*max(0,float(normal@light))
        h=COL[mat].lstrip('#'); base=np.array([int(h[i:i+2],16) for i in (0,2,4)])
        color=tuple(np.clip(base*shade,0,255).astype(int))
        drawlist.append((float(np.mean(zz)),pts,color))
    im=Image.new('RGB',size,'#091217'); d=ImageDraw.Draw(im)
    for _,pts,color in sorted(drawlist,key=lambda item:item[0],reverse=True): d.polygon([tuple(p) for p in pts],fill=color,outline='#16242a',width=1)
    d.rectangle((0,0,size[0]-1,size[1]-1),outline='#38515b',width=2)
    d.text((22,20),name,fill='#ffc16a',stroke_width=1,stroke_fill='#091217')
    im.save(ROOT/(name.replace(' ','_').lower()+'.png'))

render('REAR HIGH — CAMERA (0,8,27)',(0,8,27),(0,.35,0))
render('TOP VIEW',(0,31,0),(0,0,0),fov=48)
render('REAR VIEW',(0,.15,30),(0,.15,0),fov=38)
print('Rendered rear_high_camera_0,8,27.png, top_view.png, rear_view.png')
