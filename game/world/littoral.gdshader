shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float theme_id=0.;
varying float distance_m;
varying float light;
varying float level;
void vertex(){
 distance_m=length(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
 level=VERTEX.y;
 light=dot(normalize(MODEL_NORMAL_MATRIX*NORMAL),normalize(vec3(-.47,.61,-.88)));
 VERTEX*=1.-smoothstep(1180.,1950.,distance_m);
}
void fragment(){
 float k=clamp(.37+light*.51+.19*level,0.,1.);
 vec3 c=mix(vec3(.188,.115,.202),vec3(.867,.524,.346),k);
 if(theme_id>.5)c=mix(vec3(.076,.146,.213),vec3(.618,.734,.771),k);
 if(theme_id>1.5)c=mix(vec3(.042,.058,.147),vec3(.186,.331,.468),k);
 if(theme_id>.5 && theme_id<1.5 && level>.63)c=mix(c,vec3(.847,.949,1.),.78);
 c*=.67+.33*smoothstep(.18,.52,level);
 ALBEDO=mix(c,vec3(.454,.431,.546),.22*smoothstep(530.,1850.,distance_m));
}
