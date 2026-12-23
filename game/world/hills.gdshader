shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
varying vec3 wp;
uniform bool backdrop=false;
uniform sampler2D shade: filter_linear_mipmap,repeat_disable;
uniform sampler2D relief: filter_linear_mipmap,repeat_disable;
uniform sampler2D air: filter_linear_mipmap,repeat_enable;
uniform float theme_id=0.;
void vertex(){wp=VERTEX;}

void fragment(){
 vec3 ray=wp-CAMERA_POSITION_WORLD;
 float d=length(ray);
 float beam=max(0.,dot(normalize(ray),normalize(vec3(-.534,.15,-1.))));
 float light=pow(beam,9.);
 float snow=step(.5,theme_id)*(1.-step(1.5,theme_id));
 float night=step(1.5,theme_id);
 vec3 haze=mix(vec3(.58,.423,.657),vec3(1.,.637,.452),light);
 haze=mix(haze,mix(vec3(.56,.746,.867),vec3(.915,.892,.793),light),snow);
 haze=mix(haze,mix(vec3(.229,.25,.481),vec3(.317,.494,.674),light),night);
 float h=wp.y;
 vec2 sp=wp.xz;
 float near_detail=1.-smoothstep(760.,4000.,d);
 // Contour-following ridges break up the old smooth conical slopes. The mip
 // footprint is derived before classification, including across the snow line.
 vec2 ridge=vec2(sp.x*.76+sp.y*.65+h*.43,sp.y*.73-sp.x*.66-h*1.46);
 vec3 crag=texture(air,ridge*.00082,.14).rgb;
 vec3 strata=texture(air,vec2(sp.x-sp.y*.28+h*.45,h*2.95+sp.y*.26)*.0027+crag.g*.12,.56).rgb;
 vec3 mineral=texture(air,sp*.0067,.65).rgb;
 vec3 bake=texture(relief,sp/15400.+.5).rgb;
 float forest=texture(shade,sp/15360.+.5).r;
 float furrow=abs(texture(air,vec2((sp.x-sp.y*.33+h*.38)*.0028,h*.00042+sp.y*.00058)+crag.r*.045,.4).r-.47);
 float folds=(crag.g-.5)*.24+(crag.r-.5)*.19+(strata.g-.5)*.21;
 folds+=smoothstep(116.,390.,h)*(smoothstep(.009,.135,furrow)-.58)*.175;
 float sun=bake.g*.80+.23*bake.b+folds;
 if(backdrop)sun=.53+(COLOR.r-.54)*.94+folds;
 float faceted=floor(clamp(sun,.0,1.)*10.+.5)*.1;
 float lit=mix(sun,faceted,.51);
 float stone=smoothstep(86.,245.,h+crag.r*92.-37.)+smoothstep(.79,.95,COLOR.b/max(.03,COLOR.r));
 stone=clamp(stone,0.,1.);
 if(backdrop)stone=1.;
 vec3 cliff=mix(vec3(.123,.105,.254),vec3(.391,.246,.397),smoothstep(.06,.52,lit));
 cliff=mix(cliff,vec3(.795,.4,.331),smoothstep(.51,.84,lit));
 cliff=mix(cliff,vec3(1.,.729,.439),smoothstep(.87,1.13,lit));
 vec3 grass=mix(vec3(.163,.137,.215),vec3(.688,.356,.157),smoothstep(.06,.75,lit));
 grass=mix(grass,vec3(.378,.426,.231),smoothstep(.77,.99,COLOR.g/max(.04,COLOR.r))*.67);
 grass+=vec3(.19,.143,.052)*(mineral.g-.5)*near_detail;
 vec3 c=mix(grass,cliff,stone);
 // Cold stone on shaded faces, bright wind-packed snow on rock ledges.
 float altitude=h+(crag.r-.5)*184.+(strata.g-.5)*141.+(bake.g-.52)*106.;
 float powder=smoothstep(272.,389.,altitude)*.72+smoothstep(422.,680.,altitude)*.28;
 if(backdrop)powder=.5+.46*smoothstep(710.,1620.,h+folds*620.);
 vec3 granite=mix(vec3(.052,.128,.213),vec3(.334,.49,.541),smoothstep(.04,.79,lit));
 vec3 ice=mix(vec3(.305,.49,.691),vec3(.973,.987,1.),smoothstep(.21,.81,lit));
 vec3 alpine=mix(granite,ice,powder);
 vec3 nocturne=mix(vec3(.037,.046,.139),vec3(.118,.247,.396),smoothstep(.18,.84,lit));
 nocturne=mix(nocturne,vec3(.31,.52,.694),powder*.41);
 c=mix(mix(c,alpine,snow),nocturne,night);
 // Exposed rock strata, local shade under each tree and a narrow damp beach.
 if(!backdrop){
   float seam=abs(strata.r-.36);
   c*=1.-.132*(1.-smoothstep(.015,.094,seam))*stone;
   float beach=1.-smoothstep(7.,12.,h+(mineral.g-.5)*5.+(crag.r-.5)*8.);
   vec3 sand=mix(vec3(.865,.49,.303),vec3(1.,.8,.506),smoothstep(.19,.72,lit));
   sand=mix(sand,mix(vec3(.335,.453,.497),vec3(.85,.925,.951),lit),snow);
   sand=mix(sand,mix(vec3(.082,.143,.263),vec3(.296,.366,.527),lit),night);
   sand+=vec3(.156,.147,.112)*(mineral.r-.5)*near_detail;
   float wash=1.-smoothstep(.17,1.87,h+(mineral.r-.5)*2.3);
   sand=mix(sand,mix(vec3(.82,.817,.669),vec3(.782,.921,.99),snow)*(1.-.59*night),.87*wash);
   sand*=.76+.24*smoothstep(.2,3.8,h+(mineral.r-.5)*2.3);
   c=mix(c,sand,beach);
   c*=1.-.48*smoothstep(.05,.88,forest);
 }
 float mist=1.-exp(-max(0.,d-300.)*(.000133+light*.000061));
 mist+=.13*smoothstep(1400.,5200.,d)*(1.-smoothstep(30.,490.,h));
 if(backdrop)mist=.53+.255*smoothstep(9000.,18300.,d)+.077*light;
 ALBEDO=mix(c,haze,min(.91,mist));
}
