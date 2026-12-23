"""Stormwing-01: original mobile-ready F-14/F-15-inspired arcade jet.

World convention is deliberately fixed for runtime VFX:
  X = right, Y = up, -Z = nose / +Z = exhaust direction.
Solid materials only. This is an authored mesh, not a scanned or copied jet.
"""
from pathlib import Path
from math import cos, sin, pi

OUT = Path(__file__).parent
V, F, current = [], [], None

def use(name):
    global current
    if current != name:
        F.append(("usemtl", name)); current = name

def point(p):
    V.append(tuple(round(float(x), 5) for x in p)); return len(V)

def tri(a,b,c): F.append((a,b,c))
def quad(a,b,c,d): tri(a,b,c); tri(a,c,d)

def prism(top, bottom, material):
    """Closed convex-ish prism. Outlines share winding viewed from above."""
    use(material); a=[point(x) for x in top]; b=[point(x) for x in bottom]; n=len(a)
    for i in range(n):
        j=(i+1)%n; quad(a[i],a[j],b[j],b[i])
    for i in range(1,n-1): tri(a[0],a[i],a[i+1]); tri(b[0],b[i+1],b[i])

def ellipse(cx,cy,z,rx,ry,n=16,phase=0):
    return [(cx+rx*cos(phase+2*pi*i/n),cy+ry*sin(phase+2*pi*i/n),z) for i in range(n)]

def loft(rings, material, front=True, back=True):
    """Rings are CCW viewed looking toward +Z, for a rearward extrusion."""
    use(material); ids=[[point(p) for p in r] for r in rings]; n=len(ids[0])
    for row in range(len(ids)-1):
        for i in range(n):
            j=(i+1)%n; quad(ids[row][i],ids[row][j],ids[row+1][j],ids[row+1][i])
    if front:
        c=point(tuple(sum(p[k] for p in rings[0])/n for k in range(3)))
        for i in range(n): tri(c,ids[0][(i+1)%n],ids[0][i])
    if back:
        c=point(tuple(sum(p[k] for p in rings[-1])/n for k in range(3)))
        for i in range(n): tri(c,ids[-1][i],ids[-1][(i+1)%n])

def tube(cx,cy,z0,z1,outer,inner,n,material_outer,material_inner):
    """Rear-facing nozzle with metallic annulus and dark recess."""
    loft([ellipse(cx,cy,z0,.50,.47,n),ellipse(cx,cy,z0+.50,.59,.55,n),
          ellipse(cx,cy,z1-.18,outer-.03,outer-.03,n),ellipse(cx,cy,z1,outer,outer,n)], material_outer, True, False)
    use("engine_metal")
    a=[point(p) for p in ellipse(cx,cy,z1+.006,outer,outer,n)]
    b=[point(p) for p in ellipse(cx,cy,z1+.012,inner,inner,n)]
    for i in range(n): quad(a[i],a[(i+1)%n],b[(i+1)%n],b[i])
    use(material_inner)
    c=point((cx,cy,z1+.014)); q=[point(p) for p in ellipse(cx,cy,z1+.014,inner-.012,inner-.012,n)]
    for i in range(n): tri(c,q[(i+1)%n],q[i])
    use("engine_glow")
    g=[point(p) for p in ellipse(cx,cy,z1+.018,.235,.235,n)] ; gc=point((cx,cy,z1+.019))
    for i in range(n): tri(gc,g[i],g[(i+1)%n])

# Main fuselage: sharp nose, broad shoulders, pinched waist and raised spine.
stations=[
 (-8.00,.28,.04,.04),(-7.55,.29,.30,.22),(-6.80,.30,.56,.38),(-5.45,.31,.80,.56),
 (-4.10,.30,1.00,.70),(-2.55,.23,1.16,.82),(-.85,.18,1.29,.91),( .72,.12,1.33,.95),
 ( 2.08,.07,1.25,.88),( 3.42,.04,1.12,.79),( 4.70,.00,.92,.67),( 5.92,-.04,.65,.52)]
loft([ellipse(0,cy,z,rx,ry,20,pi/20) for z,cy,rx,ry in stations],"hull_light")

# Raised dorsal geometry prevents z fighting and makes the rear view readable.
prism([(-.48,1.075,-4.52),(.48,1.075,-4.52),(.76,1.005,2.95),(-.76,1.005,2.95)],
      [(-.48,1.025,-4.52),(.48,1.025,-4.52),(.76,.955,2.95),(-.76,.955,2.95)],"panel_navy")
prism([(-.34,1.115,2.18),(.34,1.115,2.18),(.47,1.02,5.10),(-.47,1.02,5.10)],
      [(-.34,1.07,2.18),(.34,1.07,2.18),(.47,.975,5.10),(-.47,.975,5.10)],"panel_mid")

# Long tapered golden canopy. Its crown is swept, never a box.
loft([ellipse(0,.86,-5.05,.28,.055,12,pi/12),ellipse(0,1.03,-4.38,.61,.19,12,pi/12),
 ellipse(0,1.35,-2.55,.70,.47,12,pi/12),ellipse(0,1.26,-.75,.51,.34,12,pi/12),
 ellipse(0,1.04,-.22,.26,.14,12,pi/12)],"canopy_gold")
use("canopy_hi")
shine=[point(p) for p in [(-.17,1.615,-3.72),(.12,1.64,-3.64),(.30,1.46,-2.15),(.02,1.72,-2.48)]]
quad(*shine)

# Deep, sharply swept variable-geometry-style wings. Tips retain promised VFX coords.
for s in (-1,1):
    top=[(s*1.02,.29,-3.12),(s*1.43,.23,2.94),(s*2.48,.17,3.36),(s*4.55,.11,3.03),
         (s*6.15,.06,2.05),(s*5.50,.09,.56),(s*3.34,.19,-1.92)]
    prism(top,[(x,y-.24,z) for x,y,z in top],"hull_light")
    lead=[(s*1.16,.306,-2.94),(s*1.49,.246,1.89),(s*3.18,.198,.66),(s*3.08,.206,-1.57)]
    prism(lead,[(x,y-.026,z) for x,y,z in lead],"panel_navy")
    mid=[(s*1.69,.286,-1.08),(s*2.02,.238,2.60),(s*4.84,.116,2.28),(s*4.92,.136,.79)]
    prism(mid,[(x,y-.025,z) for x,y,z in mid],"panel_mid")
    flap=[(s*2.36,.224,2.82),(s*4.48,.155,2.61),(s*5.35,.105,1.87),(s*4.72,.131,1.42),(s*2.70,.205,2.31)]
    prism(flap,[(x,y-.035,z) for x,y,z in flap],"hull_dark")
    for offset in (0.0,.74):
        stripe=[(s*(2.65+offset),.253,2.49),(s*(2.75+offset),.245,2.48),(s*(3.42+offset),.215,2.22),(s*(3.31+offset),.223,2.22)]
        prism(stripe,[(x,y-.018,z) for x,y,z in stripe],"panel_light")
    tip=[(s*5.76,.091,.86),(s*6.15,.061,2.05),(s*5.71,.086,2.36),(s*5.35,.113,1.74)]
    prism(tip,[(x,y-.115,z) for x,y,z in tip],"accent_red")

# Dark intake shoulders under the wings. Black forward mouths and silver lips.
for s in (-1,1):
    intake_top=[(s*.83,.36,-2.22),(s*1.88,.15,-2.04),(s*2.34,-.10,.20),(s*1.26,.02,1.55),(s*.72,.25,.76)]
    prism(intake_top,[(x,y-.56,z) for x,y,z in intake_top],"hull_dark")
    mouth=[(s*.95,-.23,-2.27),(s*1.76,-.39,-1.96),(s*1.86,-.47,-1.36),(s*1.07,-.31,-1.55)]
    prism(mouth,[(x,y-.025,z) for x,y,z in mouth],"intake_void")
    lip=[(s*.84,.37,-2.28),(s*1.91,.15,-2.08),(s*1.80,.07,-1.87),(s*.92,.28,-2.06)]
    prism(lip,[(x,y-.048,z) for x,y,z in lip],"engine_metal")

# Twin nacelles deliberately extend past the fuselage, especially from the rear camera.
for s in (-1,1):
    tube(s*.79,-.22,1.68,6.53,.64,.275,32,"hull_dark","engine_void")
    outer=s*1.18
    panel=[(outer,-.05,3.08),(outer,-.18,5.86),(s*1.02,-.38,6.10),(s*.94,.02,3.24)]
    prism(panel,[(x,y-.017,z) for x,y,z in panel],"panel_mid")

# Rear stabilisers, then attached canted twin fins with red upper leading caps.
for s in (-1,1):
    stab=[(s*.56,.26,3.68),(s*.96,.18,6.06),(s*3.20,.09,5.58),(s*2.47,.14,3.50)]
    prism(stab,[(x,y-.19,z) for x,y,z in stab],"hull_dark")
    fin=[(s*.52,.60,3.18),(s*1.03,.58,6.10),(s*1.96,3.03,5.31),(s*1.15,2.72,3.40)]
    prism(fin,[(x+s*.17,y,z) for x,y,z in fin],"hull_light")
    inset=[(s*.70,.78,3.53),(s*1.13,.77,5.86),(s*1.69,2.62,5.24),(s*1.18,2.42,3.66)]
    prism(inset,[(x+s*.024,y,z) for x,y,z in inset],"panel_navy")
    red=[(s*1.13,2.18,4.55),(s*1.82,3.00,5.18),(s*1.96,3.03,5.31),(s*1.37,2.40,4.19)]
    prism(red,[(x+s*.035,y,z) for x,y,z in red],"accent_red")

# Ventral keel and layered belly plates make flyovers readable too.
keel=[(-.34,-.63,.86),(.34,-.63,.86),(.19,-1.15,3.48),(-.19,-1.15,3.48)]
prism(keel,[(x,y-.11,z) for x,y,z in keel],"panel_navy")
for z in (-.20,.78,1.76):
    plate=[(-.66,-.81,z-.26),(.66,-.81,z-.26),(.58,-.85,z+.18),(-.58,-.85,z+.18)]
    prism(plate,[(x,y-.022,z0) for x,y,z0 in plate],"panel_mid")

with open(OUT/"stormwing.obj","w",encoding="utf-8",newline="\n") as out:
    out.write("# Stormwing-01 | original mobile arcade jet\nmtllib stormwing.mtl\no Stormwing_01\n")
    for x,y,z in V: out.write(f"v {x} {y} {z}\n")
    for f in F:
        if isinstance(f[0],str): out.write(f"{f[0]} {f[1]}\n")
        else: out.write("f "+" ".join(map(str,f))+"\n")

(OUT/"stormwing.mtl").write_text("""# Original solid-color mobile palette
newmtl hull_light
Kd 0.68 0.76 0.78
Ks 0.20 0.27 0.28
Ns 36

newmtl hull_dark
Kd 0.18 0.27 0.31
Ks 0.16 0.23 0.24
Ns 30

newmtl panel_mid
Kd 0.33 0.46 0.50
Ks 0.13 0.20 0.22
Ns 28

newmtl panel_light
Kd 0.74 0.83 0.83
Ks 0.18 0.24 0.25
Ns 25

newmtl panel_navy
Kd 0.035 0.10 0.15
Ks 0.08 0.18 0.22
Ns 40

newmtl canopy_gold
Kd 0.95 0.39 0.08
Ks 0.95 0.62 0.25
Ns 150
d 0.9

newmtl canopy_hi
Kd 1.0 0.76 0.37
Ks 1.0 0.85 0.56
Ns 180

newmtl accent_red
Kd 0.86 0.055 0.035
Ks 0.42 0.04 0.02
Ns 52

newmtl engine_metal
Kd 0.57 0.67 0.68
Ks 0.86 0.90 0.90
Ns 120

newmtl intake_void
Kd 0.012 0.02 0.026
Ns 5

newmtl engine_void
Kd 0.007 0.012 0.018
Ns 5

newmtl engine_glow
Kd 1.0 0.22 0.015
Ke 1.0 0.10 0.0
Ns 12
""",encoding="utf-8")

triangles=sum(1 for item in F if not isinstance(item[0],str))
print(f"Stormwing rebuilt: {len(V)} vertices, {triangles} triangles")
print("Nozzle centers (-0.79,-0.22,6.53), (0.79,-0.22,6.53); inner r=.235, outer r=.64")
print("Wing tips (-6.15,0.06,2.05), (6.15,0.06,2.05)")
