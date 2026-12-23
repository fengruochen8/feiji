shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float thrust=0.;
uniform float phase=0.;
uniform int engine_level=1;
void vertex(){
 float frame=TIME*3.7;
 float pulse=sin(frame*1.4+phase);
 float upgrade=float(engine_level-1);
 // A short, narrow plume leaves room for the physical nozzle ring. The pulse
 // only breathes the tip a little so the pixel silhouette stays stable.
 VERTEX.z*=1.04+thrust*(4.75+upgrade*.22+pulse*.18);
 VERTEX.xy*=.84+thrust*.14;
}
void fragment(){
 float fac=abs(dot(NORMAL,VIEW))+.018*sin(11.*UV.y-5.*TIME+phase);
 float t=UV.y;
 float upgrade=float(engine_level-1)/4.;
 vec3 c=mix(vec3(.82,.12,.08),vec3(.34,.10,.72),upgrade);
 if(fac>.075 && t<.82)c=mix(vec3(1.,.32,.075),vec3(.46,.25,.96),upgrade);
 if(fac>.16 && t<.62)c=mix(vec3(1.,.67,.075),vec3(.22,.67,1.),upgrade);
 if(fac>.245 && t<.42)c=mix(vec3(1.,.91,.36),vec3(.57,.94,1.),upgrade);
 if(fac>.32 && t<.19)c=mix(vec3(1.,1.,.84),vec3(.96,1.,1.),upgrade);
 ALBEDO=c;
}
