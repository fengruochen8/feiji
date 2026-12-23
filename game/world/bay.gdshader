shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D air: repeat_enable,filter_linear_mipmap;
uniform sampler2D shore: repeat_disable,filter_linear;
uniform sampler2D relief: repeat_disable,filter_linear_mipmap;
uniform float theme_id=0.;
varying vec3 wp;
void vertex(){wp=VERTEX;}

// Test a reflected view ray against the baked island heights. Intervals grow
// with distance: this is a low-frequency reflection, never a second scene draw.
float bank(vec2 p,vec2 dir,float rise,float travel){
 float e=textureLod(relief,(p+dir*travel)/15400.+.5,0.).r;
 return smoothstep(-7.,12.+travel*.035,1350.*e*e-travel*rise);
}
void fragment(){
 vec2 p=wp.xz;
 vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
 float d=length(CAMERA_POSITION_WORLD-wp);
 float depth=texture(shore,p/15400.+.5).r;
 float t=TIME;
 float snow=step(.5,theme_id)*(1.-step(1.5,theme_id));
 float night=step(1.5,theme_id);
 float near_detail=1.-smoothstep(680.,3100.,d);
 vec2 q=vec2(dot(p,vec2(.881,-.471)),dot(p,vec2(.471,.881)));
 // Frequencies are in metres. Wave crests stay anchored while the camera banks.
 vec3 basin=texture(air,p*.0016+vec2(t*.0008,0.),.38).rgb;
 vec3 wind=texture(air,q*vec2(.0037,.014)+vec2(.001,.012)*t,.4).rgb;
 vec3 rip=texture(air,vec2(p.x*.0081,p.y*.033)+vec2(.001,-.022)*t+wind.r*.038,.62).rgb;
 float chop=(wind.r-.5)*.85+(rip.g-.5)*.49;
 float z=depth+(basin.r-.5)*.087+chop*.044*near_detail;
 float s=smoothstep(.045,.65,z);
 float shelf=floor(s*13.+.5)/13.;
 float water=mix(s,shelf,.42);
 vec3 c=mix(vec3(.055,.138,.326),vec3(.05,.415,.564),smoothstep(.0,.72,water));
 c=mix(c,vec3(.25,.777,.725),smoothstep(.52,.99,water));
 vec3 alpine=mix(vec3(.038,.161,.295),vec3(.127,.54,.637),water);
 alpine=mix(alpine,vec3(.47,.826,.86),smoothstep(.43,.68,z));
 vec3 moon=mix(vec3(.025,.059,.188),vec3(.052,.318,.436),water);
 c=mix(mix(c,alpine,snow),moon,night);
 vec2 dir=normalize(v.xz+vec2(.000001));
 float sun_side=dot(dir,vec2(.881,-.471));
 float face=dot(dir,vec2(.471,.881));
 float dusk=1.-snow-night;
 vec3 horizon=vec3(.876,.511,.569)*dusk+vec3(.68,.858,.95)*snow+vec3(.184,.24,.52)*night;
 float grazing=1.-smoothstep(.018,.68,v.y);
 c=mix(c,horizon,(.11+.43*grazing)*grazing);
 float rise=max(.012,v.y/max(.12,length(v.xz))+chop*.13);
 vec2 drift=-dir+vec2(-dir.y,dir.x)*chop*.17;
 float coast=max(max(bank(p,drift,rise,27.),bank(p,drift,rise,86.)),
                 max(bank(p,drift,rise,236.),bank(p,drift,rise,650.)*.87));
 float distant=bank(p,drift,rise,1550.);
 vec3 mirror=mix(vec3(.183,.123,.28),vec3(.055,.223,.282),snow);
 mirror=mix(mirror,vec3(.03,.064,.16),night);
 float shadow=max(coast,distant*.69);
 c=mix(c,mirror,(.15+.64*grazing)*shadow*(.8+chop*.4));
 c+=vec3(.091,.127,.14)*chop*near_detail;
 float cap=smoothstep(.63,.81,wind.g+.65*(rip.g-.5));
 c+=vec3(.16,.22,.24)*cap*near_detail*(.88-.5*night);
 // Thin translucent breakers follow the beach contour, not a screen-space grid.
 float surf=sin(132.*z+basin.g*2.3+t*1.06);
 float edge=smoothstep(.46,.66,z);
 float foam=(smoothstep(.78,.99,surf)*smoothstep(.33,.64,rip.r)*.78+.45*edge)*edge;
 c=mix(c,mix(mix(vec3(1.,.898,.708),vec3(.886,.991,1.),snow),vec3(.264,.463,.627),night),clamp(foam,0.,.94));
 // Broken path of the sun or moon. Blur low on the horizon to prevent glints
 // switching on/off at subpixel scale. No frame-randomised glitter.
 float axis=sun_side+night*.124;
 float width=abs(axis)+.23*abs(v.y-.14)+chop*.105;
 float cone=smoothstep(.72,.95,face)*(1.-smoothstep(.34,.87,v.y))*(1.-.84*shadow);
 float broad=1.-smoothstep(.04,.44,width);
 vec3 glow=mix(mix(vec3(.995,.515,.316),vec3(.85,.956,1.),snow),vec3(.417,.684,1.),night);
 c=mix(c,glow,broad*cone*(.25+.36*grazing));
 float sparkle=smoothstep(.25,.52,wind.g*.65+rip.g*.35+chop*.42-width*1.47);
 vec3 gleam=mix(mix(vec3(1.,.897,.577),vec3(.99,.995,1.),snow),vec3(.68,.95,1.),night);
 c=mix(c,gleam,cone*sparkle*(.51+.41*near_detail));
 ALBEDO=mix(c,horizon,.38*smoothstep(2750.,8200.,d));
}
