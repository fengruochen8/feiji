shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform int livery=0;
// Cosmetic upgrade levels are supplied by the loadout system. The mesh keeps
// its original silhouette and palette while these values add stable panel cues.
uniform int gun_level=1;
uniform int missile_level=1;
uniform int cooling_level=1;
uniform int armor_level=1;
uniform int repair_level=1;
varying vec3 normal_w;
varying vec3 p;
void vertex(){
 normal_w=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 p=VERTEX;
}
void fragment(){
 vec3 base=COLOR.rgb;
 vec3 ink=vec3(.071,.067,.192);
 vec3 steel=vec3(.192,.209,.404);
 vec3 low=vec3(.328,.381,.623);
 vec3 mid=vec3(.534,.657,.829);
 vec3 coat=vec3(.863,.912,.969);
 vec3 glint=vec3(1.,.973,.796);
 vec3 trim=vec3(1.,.238,.174);
 if(livery==1){
   steel=vec3(.052,.165,.319);low=vec3(.046,.35,.452);mid=vec3(.086,.69,.71);
   coat=vec3(.57,.953,.925);trim=vec3(1.,.76,.11);
 }else if(livery==2){
   steel=vec3(.212,.066,.193);low=vec3(.58,.096,.215);mid=vec3(.913,.133,.209);
   coat=vec3(1.,.411,.195);trim=vec3(1.,.948,.662);
 }else if(livery==3){
   steel=vec3(.058,.057,.156);low=vec3(.108,.104,.241);mid=vec3(.235,.228,.383);
   coat=vec3(.499,.512,.677);trim=vec3(1.,.72,.15);glint=vec3(1.,.884,.438);
 }
 float x=abs(p.x);
 float sun=dot(normalize(normal_w),normalize(vec3(-.62,.674,-.43)));
 float l=base.r+.23*sun;
 vec3 c=steel;
 if(l>.3)c=low;
 if(l>.445)c=mid;
 if(l>.68)c=coat;
 if(l>.84)c=glint;
 if(base.r<.1)c=base.g<.05?ink:steel;
 if(p.y>.13 && x<.54 && p.z>1.1)c=x>.26?steel:mid;
 // Checker bands, wing stripes, hot fin tips, and violet panel recesses.
 if(x>2.25 && p.z<3.45 && p.y>-.15){
  float f=mod(x+p.z*.45,2.);
  if(f<.16)c=steel;
  if(x>4.29 && x<4.83)c=coat;
  if(x>4.85 && x<5.22)c=vec3(.899,.084,.189);
  if(x>5.5)c=vec3(1.,.238,.174);
 }
 if(p.z>3.12 && p.y>1.2 && x>.6){
  c=p.y>2.43?vec3(1.,.242,.162):(p.y>2.15?glint:steel);
  if(p.y<2.12 && p.z<4.71)c=mid;
 }
 if(base.r>.78 && base.g<.11)c=vec3(1.,.168,.21);
 if(base.r>.85 && base.g>.32){
  c=vec3(.927,.263,.125);
  if(p.y>1.28)c=vec3(1.,.633,.101);
  if(p.y>1.51)c=vec3(1.,.879,.243);
  if(p.x<-.17 && p.y>1.38)c=glint;
 }
 if(livery!=0 && ((x>4.79 && p.z<3.45 && p.y>-.15) || (p.z>3.12 && p.y>2.43 && x>.6)))c=trim;
 if(livery==3 && (abs(x-3.45)<.24 || (x<.19 && p.y>.1)))c=trim;
 if(p.z>5.8 && p.y<.65 && x<1.42){
  float d=length(vec2(x-.79,p.y+.22));
  c=d>.52?ink:(d>.36?vec3(.984,.227,.136):glint);
  if(d>.52 && p.y>.04)c=low;
 }
 // Armour is a restrained edge treatment across the fuselage spine. It is
 // intentionally spatially static, so the pixel treatment cannot shimmer.
 if(armor_level>=2 && p.z>-2.9 && p.z<3.25 && p.y>.05 && x<1.62){
  float seam=abs(fract(p.z*.76)-.5);
  if(seam>.37)c=mix(c,coat,.46);
  if(armor_level>=4 && x<.34 && p.y>.56)c=glint;
 }
 // Weapon rails use short, fixed highlights under the wing roots.
 if(gun_level>=2 && x>2.18 && x<4.95 && p.y<-.02 && p.z>-.4 && p.z<2.25)c=mix(c,gun_level>=4?trim:glint,.72);
 if(missile_level>=2 && x>3.18 && x<5.9 && p.y<-.10 && p.z>.10 && p.z<3.2)c=missile_level>=4?trim:glint;
 // High cooling and recovery upgrades read as small cyan maintenance lights.
 if(cooling_level>=3 && x<1.08 && p.y>.72 && p.z>1.7 && p.z<3.85)c=vec3(.22,.95,1.);
 if(repair_level>=3 && x<.22 && p.y>.32 && p.z>-.55 && p.z<1.42)c=vec3(.40,1.,.73);
 ALBEDO=c;
}
