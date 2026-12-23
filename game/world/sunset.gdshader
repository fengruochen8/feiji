shader_type sky;
// Celestial palette and a nearest-filtered cylindrical cloud bank.
uniform sampler2D vapor: filter_nearest, repeat_enable;
// Low-frequency voxel cloud bank baked by dev/ply/land.mjs.  Unlike animated
// shader noise it is anchored to sky cells, so it cannot sparkle in flight.
uniform sampler2D ply_vapor: filter_nearest, repeat_enable;
uniform float theme_id=0.;
float dither(vec2 uv){
 vec2 j=mod(floor(uv),vec2(2.0));
 return mod(j.x+j.y,2.)-.5;
}
void sky(){
 vec3 ray=normalize(EYEDIR);
 float y=clamp(ray.y,0.,1.);
 float theta=atan(ray.x,-ray.z);
 vec3 sun=normalize(vec3(-.534,.138,-1.));
 float a=distance(ray,sun);
 vec2 px=vec2(floor(theta*214.),floor(asin(y)*225.));
 float stipple=dither(px);
 float level=y+stipple*.008+.082*min(1.,a)-.078*max(0.,1.-2.15*a);
 vec3 c=vec3(.155,.102,.357);
 if(level<.88)c=vec3(.227,.157,.467);
 if(level<.63)c=vec3(.373,.215,.596);
 if(level<.46)c=vec3(.573,.26,.63);
 if(level<.374)c=vec3(.735,.294,.573);
 if(level<.31)c=vec3(.906,.329,.502);
 if(level<.27)c=vec3(.988,.403,.431);
 if(level<.23)c=vec3(1.,.51,.356);
 if(level<.19)c=vec3(1.,.61,.326);
 if(level<.155)c=vec3(1.,.702,.338);
 if(level<.115)c=vec3(1.,.796,.388);
 if(level<.075)c=vec3(1.,.875,.485);
 if(level<.03)c=vec3(1.,.926,.591);
 if(a<.157+stipple*.004)c=vec3(1.,.863,.40);
 if(a<.113)c=vec3(1.,.938,.55);
 if(a<.079){
  c=vec3(1.,1.,.843);
  float line=mod(px.y,4.);
  if(px.y<29. && line<1.)c=vec3(1.,.869,.445);
  if(px.y<22. && line<2.)c=vec3(1.,.764,.393);
 }
 if(y<.80){
  vec2 uv=vec2(.5+theta/6.2831853+(6.*sin(TIME*.095))/1344.,1.-asin(y)*225./224.);
  uv.y=clamp(uv.y,.005,.999);
  float f=floor(texture(vapor,uv).r*7.083+.5);
  if(f>.5 && a>.115){
   vec3 stroke=vec3(1.,.805,.465);
   if(f>1.5)stroke=vec3(1.,.526,.365);
   if(f>2.5)stroke=vec3(.802,.313,.511);
   if(f>3.5)stroke=vec3(.416,.246,.541);
   if(f>4.5)stroke=vec3(1.,.741,.427);
   if(f>5.5)stroke=vec3(1.,.892,.599);
   c=mix(stroke,vec3(1.,.641,.395),.25*step(a,.44));
  }
 }
 // Two complete palettes share the same low-resolution cloud atlas.  Stars and
 // aurora use integer sky cells, giving a hand-drawn pixel appearance without
 // animation noise.
 float snow=step(.5,theme_id)*(1.-step(1.5,theme_id));
 float night=step(1.5,theme_id);
 if(snow>.5){
  vec3 day=mix(vec3(.07,.31,.61),vec3(.38,.74,.94),smoothstep(.05,.72,y));
  day=mix(day,vec3(.74,.93,1.),smoothstep(.58,.98,y));
  vec2 cloud_uv=vec2(.5+theta/6.2831853+(6.*sin(TIME*.095))/1344.,1.-asin(y)*225./224.);
  cloud_uv.y=clamp(cloud_uv.y,.005,.999);
  float cloud=texture(vapor,cloud_uv).r;
  if(y<.82 && cloud>.16)day=mix(day,vec3(.91,.98,1.),.68);
  float sun_day=1.-smoothstep(.085,.145,a);
  day=mix(day,vec3(1.,.97,.69),sun_day);
  c=mix(c,day,.98);
 }
 if(night>.5){
  // Keep the moon and low aurora inside the level-flight field of view.
  vec3 noir=mix(vec3(.38,.245,.56),vec3(.072,.089,.29),smoothstep(.02,.28,y));
  noir=mix(noir,vec3(.018,.028,.118),smoothstep(.25,.68,y));
  float curtain=.123+.063*sin(theta*5.+1.2)+.027*sin(theta*12.7);
  float height=y-curtain;
  float fold=.68+.24*sin(37.*theta+14.*y)+.08*sin(131.*theta+19.*y);
  float glow=smoothstep(-.018,.024,height)*(1.-smoothstep(.012,.225,height));
  noir=mix(noir,vec3(.101,.88,.782),glow*fold*.87);
  noir=mix(noir,vec3(.358,.396,.986),.35*smoothstep(.05,.13,height)*(1.-smoothstep(.12,.25,height)));
  float star=step(.993,fract(sin(dot(floor(px),vec2(37.91,19.37)))*43758.545));
  noir=mix(noir,vec3(.9,.91,1.),star*smoothstep(.025,.2,y)*.83);
  float ma=distance(ray,normalize(vec3(-.38,.165,-1.)));
  noir+=vec3(.19,.39,.50)*(1.-smoothstep(.074,.197,ma));
  if(ma<.074)noir=vec3(.807,.957,1.);
  if(ma<.065)noir=vec3(.966,.99,.877);
  if(ma<.057 && ray.x<-.365 && ray.y>.163)noir=vec3(.784,.905,.927);
  vec2 uv_m=vec2(.5+theta/6.2831853+(6.*sin(TIME*.095))/1344.,1.-asin(y)*225./224.);
  float f=floor(texture(vapor,vec2(uv_m.x,clamp(uv_m.y,.005,.999))).r*7.083+.5);
  if(f>.5 && y<.78 && ma>.079){
    vec3 bank=f>3.5 && f<4.5?vec3(.10,.11,.28):vec3(.36,.46,.76);
    noir=mix(noir,bank,f>=4.5?.34:.56);
  }
  c=mix(c,noir,.985);
 }
 // A quiet secondary cloud layer gives the sky real stacked volume while the
 // hand-drawn broad vapor bank remains dominant.  It uses no TIME term.
 vec2 ply_uv=vec2(.5+theta/6.2831853,1.-asin(y)*225./224.);
 ply_uv.y=clamp(ply_uv.y,.005,.999);
 vec4 ply=texture(ply_vapor,ply_uv);
 float cloud_mass=ply.r*ply.a;
 if(cloud_mass>.035){
  vec3 cloud_col=vec3(.98,.72,.52);
  cloud_col=mix(cloud_col,vec3(1.,.88,.68),smoothstep(.32,.76,cloud_mass));
  if(snow>.5)cloud_col=mix(vec3(.61,.79,.91),vec3(.95,1.,1.),smoothstep(.28,.76,cloud_mass));
  if(night>.5)cloud_col=mix(vec3(.13,.19,.38),vec3(.31,.53,.73),smoothstep(.24,.76,cloud_mass));
  c=mix(c,cloud_col,smoothstep(.055,.76,cloud_mass)*.46*smoothstep(.12,.21,a));
 }
 COLOR=c;
}
