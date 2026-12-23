shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D air: repeat_enable,filter_linear_mipmap;
uniform sampler2D shore: repeat_disable, filter_linear;
uniform float theme_id=0.;
varying vec3 wp;
void vertex(){wp=VERTEX;}
float hash(vec2 a){
 vec3 p=fract(a.xyx*vec3(.1031,.103,.0973));
 p+=dot(p,p.yzx+33.33);
 return fract((p.x+p.y)*p.z);
}
void fragment(){
 vec2 p=wp.xz;
 vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
 float d=length(CAMERA_POSITION_WORLD-wp);
 float a=texture(shore,p/15400.+.5).r;
 float t=TIME;
 // Slow, broad movement reads as a painted current at pixel scale.  Faster
 // phase changes were the main source of distant water shimmer.
 vec3 n=texture(air,p*.0012+vec2(t*.0015,0.)).rgb;
 float z=a+(n.r-.47)*.088;
 vec3 c=vec3(.0627,.093,.303);
 float depth=z;
 if(depth>.078)c=vec3(.09,.15,.397);
 if(depth>.17)c=vec3(.10,.227,.516);
 if(depth>.255)c=vec3(.073,.336,.637);
 if(depth>.34)c=vec3(.039,.492,.69);
 if(depth>.42)c=vec3(.013,.663,.736);
 if(depth>.51)c=vec3(.105,.794,.771);
 if(depth>.575)c=vec3(.371,.9,.788);
 if(depth>.628)c=vec3(.763,.99,.837);
 if(depth>.652)c=vec3(1.,.963,.748);
 // Shore foam ebbs continuously, with one colour band per crest.
 float band=sin((z*34.+t*.70)+n.g);
 float foam=smoothstep(.45,.49,z)*smoothstep(.89,.98,band)*smoothstep(.40,.57,n.b);
 c=mix(c,vec3(.776,.973,.888),.84*foam);
 vec2 q=vec2(dot(p,vec2(.881,-.471)),dot(p,vec2(.471,.881)));
 float ripple=texture(air,vec2(q.x*.00106,q.y*.0054)+vec2(t*.002,t*.009),.65).g;
 c+=vec3(.057,.106,.158)*smoothstep(.63,.71,ripple);
 c*=mix(vec3(.78,.83,.92),vec3(1.),smoothstep(.26,.34,ripple));
 c=mix(c,vec3(.455,.847,.996),.55*smoothstep(.728,.805,ripple)*(1.-smoothstep(1200.,3200.,d)));
 // Fixed wavelets in reflection space. The sun path rotates with the horizon.
 // Each dash pulses gently, independently. No new random mask on a timer.
 vec2 horizontal=normalize(v.xz+vec2(.00001));
 vec2 reflection=vec2(dot(horizontal,vec2(.881,-.471)),dot(horizontal,vec2(.471,.881)));
 float track=abs(reflection.x)+max(0.,-reflection.y);
 if(track<.38 && v.y<.69){
   float row=v.y*114.;
   float seed=hash(vec2(floor(row),7.));
   float col=reflection.x*27.+seed*7.+.07*sin(t*.36+seed*6.28);
   float dash=hash(vec2(floor(col),floor(row)));
   float pulse=.5+.5*sin(t*(.31+.18*seed)+dash*16.+seed*6.28);
   float width=abs(v.y-.145)*.285+track*.73+(seed-.5)*.047;
   float shine=(1.-smoothstep(.56,.68,v.y))*(1.-smoothstep(.29,.365,track));
   float base=(1.-smoothstep(.16,.215,width))*shine;
   c=mix(c,vec3(.698,.37,.553),.48*base);
   c=mix(c,vec3(1.,.516,.364),.63*(1.-smoothstep(.074,.132,width))*shine);
   float glint=dash+.14*(pulse-.5)-width*3.65;
   vec3 warm=mix(vec3(1.,.669,.362),vec3(1.,.93,.662),smoothstep(.30,.54,glint));
   float gap=abs(fract(row)-.5);
   c=mix(c,warm,.95*smoothstep(.155,.33,glint)*shine*(1.-smoothstep(.38,.56,gap)));
 }
 c=mix(c,vec3(.515,.365,.691),.48*smoothstep(2500.,8300.,d));
 // At the far edge only the large shoreline colour bands survive.  This gives
 // a clean, readable bay under the aircraft instead of a crawling pattern.
 c=mix(c,mix(vec3(.151,.257,.492),vec3(.424,.335,.618),smoothstep(.20,.72,z)),.24*smoothstep(1750.,5600.,d));
 // Keep the existing moving wave geometry.  Themes only recolour the stable
 // wavelets, so there is no new temporal sparkle at the horizon.
 float snow=step(.5,theme_id)*(1.-step(1.5,theme_id));
 float night=step(1.5,theme_id);
 vec3 alpine=mix(vec3(.025,.18,.32),vec3(.37,.84,.91),smoothstep(.10,.70,z));
 alpine=mix(alpine,vec3(.79,.96,1.),smoothstep(.59,.69,z));
 vec3 moon=mix(vec3(.044,.066,.23),vec3(.071,.339,.552),smoothstep(.10,.62,z));
 moon=mix(moon,vec3(.39,.72,.82),smoothstep(.55,.69,z)*.74);
 float streak=smoothstep(.57,.91,c.r)*smoothstep(.43,.89,c.g)*(1.-smoothstep(.32,.66,z));
 moon=mix(moon,vec3(.52,.864,.992),streak*.68);
 alpine=mix(alpine,vec3(.974,1.,1.),streak*.54);
 c=mix(c,alpine,snow*.90);
 c=mix(c,moon,night*.92);
 ALBEDO=c;
}
