shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float thrust=0.;
uniform float phase=0.;
uniform int engine_level=1;
void vertex(){
 float frame=TIME*6.;
 float pulse=sin(frame*2.2+phase);
 float upgrade=float(engine_level-1);
 VERTEX.z*=1.15+thrust*(7.15+upgrade*.36+pulse*.54);
 VERTEX.xy*=1.02+thrust*.21;
}
void fragment(){
 float fac=abs(dot(NORMAL,VIEW))+.065*sin(19.*UV.y-14.*TIME);
 float t=UV.y;
 float upgrade=float(engine_level-1)/4.;
 vec3 c=mix(vec3(1.,.16,.093),vec3(.50,.14,1.),upgrade);
 if(fac>.08 && t<.89)c=mix(vec3(1.,.435,.083),vec3(.56,.33,1.),upgrade);
 if(fac>.19 && t<.73)c=mix(vec3(1.,.773,.095),vec3(.28,.76,1.),upgrade);
 if(fac>.24 && t<.55)c=mix(vec3(1.,.973,.525),vec3(.55,.98,1.),upgrade);
 if(fac>.3 && t<.28)c=mix(vec3(1.,1.,.88),vec3(.95,1.,1.),upgrade);
 ALBEDO=c;
}
