shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
varying vec3 wp;
uniform bool backdrop=false;
uniform sampler2D shade: filter_linear_mipmap,repeat_disable;
uniform sampler2D air: filter_linear_mipmap,repeat_enable;
uniform float theme_id=0.;
void vertex(){wp=VERTEX;}
void fragment(){
 vec3 ray=wp-CAMERA_POSITION_WORLD;
 float d=length(ray);
 float near_sun=dot(normalize(ray),normalize(vec3(-.534,.15,-1.)));
 float light=pow(max(near_sun,0.),6.);

 vec3 haze=vec3(.607,.345,.635);
 if(light>.26)haze=vec3(.802,.393,.564);
 if(light>.68)haze=vec3(.955,.498,.443);
 float h=wp.y;
 vec3 c;
 float lit=COLOR.r;
 if(backdrop){
  float v=COLOR.r;
  c=vec3(.321,.22,.535);
  if(v>.517)c=vec3(.437,.267,.607);
  if(v>.59)c=vec3(.546,.302,.596);
  if(v>.7)c=vec3(.756,.376,.569);
  if(v>.81)c=vec3(1.,.604,.481);
  c=mix(c,haze,.3+light*.39);
 }else{
  vec2 sp=wp.xz;
  vec3 noise=texture(air,sp*.0026,.75).rgb;
  // Terrain texture is deliberately broad: its old fine grain became busy at
  // the 320px presentation scale.  World-space sampling keeps this stable.
  float grain=((noise.r-.5)*.20+(noise.g-.5)*.10)*(1.-.72*smoothstep(480.,3100.,d));
  lit=dot(COLOR.rgb,vec3(.35,.45,.2))+grain;
  float occl=texture(shade,wp.xz/15360.+.5).r;
  if(h<12.+noise.r*8.){
   c=vec3(.932,.529,.311);
   if(lit>.56)c=vec3(1.,.711,.384);
   if(lit>.78)c=vec3(1.,.876,.584);
   if(h<3.)c=vec3(1.,.925,.656);
  }else if(h<163.+(noise.g-.5)*84. && COLOR.b<COLOR.r*.81){
   c=vec3(.235,.157,.306);
   if(lit>.26)c=vec3(.388,.189,.297);
   if(lit>.36)c=vec3(.632,.241,.25);
   if(lit>.49)c=vec3(.858,.387,.195);
   if(lit>.62)c=vec3(.99,.57,.246);
   if(lit>.76)c=vec3(1.,.738,.305);
   if(COLOR.g>COLOR.r*.94 && lit>.38)c=lit>.52?vec3(.708,.65,.241):vec3(.38,.432,.255);
  }else{
   float rock=lit+.125*noise.g+.042*noise.b;
   c=vec3(.134,.114,.296);
   if(rock>.33)c=vec3(.216,.175,.417);
   if(rock>.423)c=vec3(.293,.213,.511);
   if(rock>.517)c=vec3(.423,.275,.582);
   if(rock>.588)c=vec3(.63,.332,.582);
   if(rock>.686)c=vec3(.855,.413,.469);
   if(rock>.783)c=vec3(.992,.632,.517);
   if(rock>.88)c=vec3(1.,.805,.659);
  }
  c=mix(c,vec3(.188,.109,.289),.32*smoothstep(.18,.39,occl)+.26*smoothstep(.55,.79,occl));
  // A single broad sun-facing highland band separates playable islands from
  // the purple horizon without adding a noisy second texture layer.
  float ridge_light=smoothstep(155.,610.,h)*smoothstep(.31,.72,lit)*(1.-smoothstep(1100.,4600.,d));
  c=mix(c,vec3(.965,.562,.478),ridge_light*.16);
  float fade=clamp((d-300.)/(7750.-1400.*light),0.,1.);
  c=mix(c,haze,.80*fade);
 }
 float snow=step(.5,theme_id)*(1.-step(1.5,theme_id));
 float night=step(1.5,theme_id);
 vec3 highland=mix(vec3(.055,.17,.27),vec3(.28,.51,.56),smoothstep(.15,.72,lit));
 highland=mix(highland,vec3(.76,.90,.92),smoothstep(180.,540.,h)*smoothstep(.35,.92,lit));
 highland=mix(highland,vec3(.93,.98,1.),smoothstep(410.,810.,h)*(.36+.52*smoothstep(.43,.81,lit)));
 vec3 midnight=mix(vec3(.041,.045,.177),vec3(.13,.208,.422),smoothstep(.15,.72,lit));
 midnight=mix(midnight,vec3(.30,.51,.72),smoothstep(.66,.91,lit)*.44);
 c=mix(c,highland,snow*.93);
 midnight=mix(midnight,vec3(.299,.295,.579),smoothstep(700.,10040.,d)*.45);
 c=mix(c,midnight,night*.94);
 ALBEDO=c;
}
