shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D atlas: filter_linear_mipmap, repeat_disable;
uniform float theme_id=0.;
varying vec2 cell;
varying float distance_m;
varying float tint;
varying float level;
void vertex(){
 vec3 spot=VERTEX;
 float r=floor(COLOR.b*255.+.5)*.25;
 float idx=floor(COLOR.a*255.+.5);
 cell=vec2(mod(idx,8.),floor(idx/8.));
 // Snow line favours pine silhouettes, preserving the same ground anchors.
 if(theme_id>.5 && theme_id<1.5 && mod(idx,5.)>0.)cell=vec2(mod(idx,2.)<1.?2.:6.,mod(floor(idx/5.),8.));
 vec3 view_dir=normalize(CAMERA_POSITION_WORLD-spot);
 vec3 across=normalize(cross(vec3(0.,1.,0.),view_dir)+vec3(.00005,0.,0.));
 vec3 up=normalize(cross(view_dir,across));
 distance_m=distance(spot,CAMERA_POSITION_WORLD);
 tint=mod(idx,3.);
 float scale=(1.-smoothstep(2900.,3850.,distance_m))*(.82+mod(idx,5.)*.045);
 // Project the width of a crown into the final pixel grid, half the raster height.
 float width_px=1.78*r*scale*(VIEWPORT_SIZE.y*.25*abs(PROJECTION_MATRIX[1][1]))/max(1.,distance_m);
 level=clamp(log2(64./max(width_px,1.))-.44,0.,4.);
 vec2 corner=COLOR.rg;
 UV=corner;
 // The Ply2D atlas has a readable exposed trunk below its crown.  Raise the
 // card just enough to clear the terrain mesh's slope interpolation; its
 // alpha bottom still sits at ground level rather than looking suspended.
 VERTEX=spot+vec3(0.,r*1.02*scale,0.)+
   (across*(corner.x-.5)*1.78+up*((.5-corner.y)*2.23+.03))*r*scale;
}
// Clamp the two mips independently so a filtered crown never borrows the next
// tree's colour. Each cell still has 4x5 texels at the coarsest level used.
vec4 crown(vec2 tile,vec2 coord,float lod){
 vec2 guard=exp2(lod)*vec2(.5/64.,.5/80.);
 vec2 uv=(tile+clamp(coord,guard,1.-guard))*.125;
 return textureLod(atlas,uv,lod);
}
void fragment(){
 float base=floor(level);
 vec4 p=mix(crown(cell,UV,base),crown(cell,UV,min(4.,base+1.)),fract(level));
 if(p.a<.46)discard;
 float far_tree=smoothstep(240.,1600.,distance_m);
 float fade=smoothstep(280.,3900.,distance_m);
 vec3 color=p.rgb*(.94+tint*.032);
 color+=vec3(.052,.046,.016)*smoothstep(.48,.85,color.g);
 // Lift the darkest gaps and restrain the brightest leaves on the far slopes.
 color=mix(color,vec3(.64,.29,.31),.24*far_tree);
 // Ply2D crowns keep broad facets; compress only distant contrast so a forest
 // reads as a calm mass rather than sparkling leaf-level detail.
 color=mix(color,vec3(dot(color,vec3(.30,.55,.15))),far_tree*.15);
 vec3 autumn=mix(color,vec3(.615,.30,.524),fade*.84);
 float snow=step(.5,theme_id)*(1.-step(1.5,theme_id));
 float night=step(1.5,theme_id);
 // Original crowns become dense cool firs, with a small snow rim retained from
 // their brightest indexed leaves.  The alpha silhouette and mip choice stay
 // unchanged, which keeps distant tree motion calm.
 float bright=max(max(p.r,p.g),p.b);
 vec3 fir=mix(vec3(.025,.13,.18),vec3(.09,.34,.33),smoothstep(.12,.58,p.g));
 fir=mix(fir,vec3(.83,.93,.99),smoothstep(.66,.99,bright)*(.94-.38*far_tree));
 fir=mix(fir,vec3(.31,.60,.55),.13*tint);
 vec3 nocturne=mix(vec3(.048,.046,.17),vec3(.096,.241,.388),smoothstep(.10,.62,p.g));
 nocturne=mix(nocturne,vec3(.20,.66,.68),smoothstep(.78,.96,bright)*.54);
 fir=mix(fir,vec3(.35,.53,.66),fade*.85);
 nocturne=mix(nocturne,vec3(.22,.27,.49),fade*.84);
 ALBEDO=mix(mix(autumn,fir,snow),nocturne,night);
}
