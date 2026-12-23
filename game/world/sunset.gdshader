shader_type sky;
uniform sampler2D vapor: filter_linear, repeat_enable;
uniform sampler2D ply_vapor: filter_linear, repeat_enable;
uniform sampler2D air: filter_linear_mipmap, repeat_enable;
uniform float theme_id=0.;

// All banks are indexed by azimuth and elevation rather than screen space.
// Integer repeats meet at the south meridian. No per-frame random star mask.
void sky(){
 vec3 ray=normalize(EYEDIR);
 float y=max(0.,ray.y);
 float theta=atan(ray.x,-ray.z);
 float az=.5+theta/6.2831853;
 float elevation=asin(min(y,.9999));
 float snow=step(.5,theme_id)*(1.-step(1.5,theme_id));
 float night=step(1.5,theme_id);
 vec3 sun=normalize(vec3(-.534,.157,-1.));
 vec3 moon=normalize(vec3(-.38,.184,-1.));
 float a=distance(ray,sun);
 float ma=distance(ray,moon);
 float glow=exp(-3.35*a);
 float level=y+.055*min(1.,a)-.072*glow;
 // A soft gradient under the pixel terraces avoids a giant concentric sun halo.
 float band=mix(level,floor(level*54.+.5)/54.,.24);
 vec3 dusk=mix(vec3(1.,.79,.477),vec3(1.,.427,.336),smoothstep(.018,.27,band));
 dusk=mix(dusk,vec3(.566,.239,.506),smoothstep(.19,.48,band));
 dusk=mix(dusk,vec3(.154,.122,.359),smoothstep(.39,.89,band));
 dusk+=vec3(.215,.216,.077)*glow;
 vec3 day=mix(vec3(.913,.911,.828),vec3(.343,.676,.876),smoothstep(0.,.245,band));
 day=mix(day,vec3(.08,.276,.577),smoothstep(.15,.69,band));
 day+=vec3(.15,.095,.02)*glow;
 vec3 dark=mix(vec3(.403,.273,.487),vec3(.068,.11,.267),smoothstep(.032,.32,y));
 dark=mix(dark,vec3(.019,.034,.125),smoothstep(.29,.70,y));
 if(night>.5){
   float curtain=.131+.055*sin(theta*5.+1.2)+.033*sin(theta*12.);
   float h=y-curtain;
   float fold=.68+.24*sin(37.*theta+14.*y)+.08*sin(131.*theta+19.*y);
   float soft=smoothstep(-.028,.023,h)*(1.-smoothstep(.009,.23,h));
   dark=mix(dark,vec3(.084,.856,.747),soft*fold*.79);
   dark=mix(dark,vec3(.304,.39,.96),.37*smoothstep(.035,.125,h)*(1.-smoothstep(.125,.24,h)));
   vec2 cell=vec2(az*1500.,elevation*248.);
   vec2 p=fract(floor(cell)*vec2(.1031,.0973));
   float star=fract(37.3*dot(p,p.yx+p));
   float point=1.-smoothstep(.05,.55,length(fract(cell)-.5));
   dark+=vec3(.91,.93,1.)*smoothstep(.988,.999,star)*point*smoothstep(.083,.27,y);
   dark+=vec3(.285,.503,.63)*exp(-13.*ma);
   vec3 lunar=textureLod(air,(ray.xy-moon.xy)*3.,.1).rgb;
   vec3 disk=mix(vec3(.969,.993,.901),vec3(.644,.831,.84),smoothstep(.48,.76,lunar.g)*.77);
   dark=mix(dark,disk,1.-smoothstep(.057,.058,ma));
 }
 vec3 c=mix(mix(dusk,day,snow),dark,night);
 if(night<.5){
   float radius=mix(.059,.035,snow);
   c+=vec3(.215,.217,.112)*exp(-11.*a);
   c=mix(c,mix(vec3(1.,.993,.77),vec3(1.,.993,.931),snow),1.-smoothstep(radius,radius+.0015,a));
 }
 if(y<.83){
   vec2 coords=vec2(az,clamp(1.-elevation*1.004,.006,.994));
   float speed=sin(TIME*.037)*.0025;
   vec3 volume=textureLod(air,vec2(az*3.+speed,elevation*1.74),.32).rgb;
   vec3 wisps=textureLod(air,vec2(az*9.+speed*2.,elevation*7.1)+volume.r*.017,.8).rgb;
   vec4 ply=texture(ply_vapor,coords);
   float cloud=ply.r*ply.a;
   float old=texture(vapor,coords+vec2(speed,0.)).r;
   float ht=elevation+(volume.b-.5)*.021;
   float belt=smoothstep(.042,.195,ht)*(1.-smoothstep(.46,.79,ht));
   float density=volume.g+.156*cloud+.066*old+.19*(wisps.r-.5)+.1*(wisps.b-.5);
   density+=(belt-.77)*.35;
   float edge=smoothstep(.541,.581,density);
   float body=smoothstep(.589,.746,density);
   float rim=1.-smoothstep(.552,.632,density);
   float detail=smoothstep(.41,.69,wisps.g+volume.r*.25-.14);
   vec3 warm=mix(vec3(.969,.447,.345),vec3(.409,.226,.449),body*.8+detail*.2);
   warm+=vec3(.221,.268,.117)*glow;
   warm=mix(warm,vec3(1.,.815,.514),rim*(.58+.45*glow));
   vec3 white=mix(vec3(.994,.983,.924),vec3(.524,.721,.872),body*.71+detail*.21);
   vec3 blue=mix(vec3(.293,.382,.63),vec3(.056,.089,.219),body*.76+detail*.2);
   vec3 bank=mix(mix(warm,white,snow),blue,night);
   c=mix(c,bank,edge*(.935-.38*night)*smoothstep(.017,.109,mix(a,ma,night)));
   float streak=smoothstep(.649,.805,wisps.g)*smoothstep(.46,.58,volume.g)*belt;
   c=mix(c,mix(vec3(1.,.81,.633),vec3(.912,.978,1.),snow),.38*streak*(1.-night));
 }
 COLOR=c;
}
