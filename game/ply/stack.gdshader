shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

// Each opaque face is a window into one or more neighbouring slices.
// Move the lookup inward by 1/4 cell to disambiguate boundary coordinates.
uniform sampler2D slices : filter_nearest, repeat_disable;
uniform vec3 grid;
uniform vec3 grid_origin;
uniform float unit = 1.0;
uniform bool player = false;
uniform int livery = 0;
uniform int light_theme = 0;
varying float rim;
uniform int gun_level = 1;
uniform int missile_level = 1;
uniform int cooling_level = 1;
uniform int armor_level = 1;
uniform int repair_level = 1;
uniform float hit_flash = 0.;
uniform float damage = 0.;
varying vec3 cells;
varying float facing;
void vertex(){
	cells = (VERTEX-grid_origin)/unit - NORMAL*.25;
	// Fixed three-step light in model space avoids crawling specular pixels.
	facing = NORMAL.y;
	rim = max(0.,dot(mat3(MODEL_MATRIX)*NORMAL,normalize(vec3(-.47,.30,-.88))));
}

vec3 markings(vec3 c, vec3 p){
	float x=abs(p.x);
	bool flame=c.r>.98 && c.b<.43 && c.g>.32;
	bool stripe=c.r>.95 && c.g<.30;
	float tone=c.r;
	// The stack stores a low-resolution authored palette. These markings are
	// deliberately tied to voxel coordinates, so the extra fine pixel grid
	// reads as panel work instead of screen-space noise when the fighter turns.
	vec3 ink=vec3(.045,.052,.115);
	vec3 shadow=vec3(.105,.142,.265);
	vec3 alloy=vec3(.58,.70,.82);
	vec3 glass=vec3(.075,.19,.31);
	vec3 glass_light=vec3(.33,.76,.88);
	vec3 hot_core=vec3(1.,.92,.62);
	vec3 trim=vec3(1.,.22,.18);
	if(livery>0 && !flame && tone>.11){
		vec3 dark, low, mid, light;
		if(livery==1){
			dark=vec3(.047,.165,.32); low=vec3(.05,.37,.47); mid=vec3(.08,.74,.73);
			light=vec3(.65,1.,.96); trim=vec3(1.,.74,.12);
		}else if(livery==2){
			dark=vec3(.27,.075,.21); low=vec3(.63,.09,.20); mid=vec3(.94,.20,.20);
			light=vec3(1.,.49,.21); trim=vec3(1.,.94,.63);
		}else{
			dark=vec3(.087,.081,.192); low=vec3(.167,.186,.33); mid=vec3(.32,.33,.509);
			light=vec3(.57,.63,.82); trim=vec3(1.,.73,.12);
		}
		c=tone<.23?dark:(tone<.42?low:(tone<.75?mid:(tone<.96?light:vec3(1.,.97,.83))));
		if(stripe || (livery==3 && (abs(x-3.45)<.18 || (x<.18 && p.y>.1))))c=trim;
	}
	// Cockpit glass and the canopy spine use broad, stepped runs of cells. The
	// glint moves with the aircraft since it is a model-space paint decision.
	if(x<.76 && p.z<-.18 && p.z>-4.08 && p.y>1.03 && !flame){
		float spine=1.-smoothstep(.16,.76,x);
		c=mix(glass,c,step(.76,spine)*.16);
		if(p.y>1.47 && p.z<-1.62 && x<.18)c=glass_light;
		if(p.z<-3.35 || p.y<1.17)c=shadow;
		if(abs(fract((p.z+4.12)*.72)-.5)>.45 && x>.24)c=alloy;
	}
	// Fuselage panels and wing-root service doors create more believable scale
	// at 640 by 360. They remain subtle at the legacy grid and do not alter the
	// airframe silhouette.
	if(x<1.72 && p.z>-2.95 && p.z<3.58 && p.y>-.16 && !flame){
		float seam_z=abs(fract((p.z+2.95)*.62)-.5);
		float seam_x=abs(fract(x*.86)-.5);
		if(seam_z>.475 && p.y>.18)c=mix(c,ink,.26);
		if(seam_x>.483 && p.z>-.42 && p.z<2.65)c=mix(c,alloy,.13);
		if(p.z>1.80 && p.z<2.88 && x>.58 && x<1.54 && p.y>.31)
			c=mix(c,alloy,.20);
	}
	// Static leading-edge highlight and a darker aileron break give the swept
	// wing depth without using a moving normal or a noisy specular map.
	if(x>1.58 && x<6.08 && p.z>-1.92 && p.z<3.42 && !flame){
		float leading=p.z-(x*.55-1.65);
		if(abs(leading)<.10 && p.y>.06)c=mix(c,alloy,.43);
		if(p.z>x*.18+1.73 && p.z<x*.18+2.19 && p.y>-.10)c=mix(c,ink,.22);
		if(x>4.52 && p.z<.48 && p.y>.02)c=mix(c,alloy,.28);
	}
	// The paired tail fairings and nozzle lips are visible in the regular chase
	// camera. A small hot centre gives each engine depth before the flame mesh.
	if(p.z>5.38 && x<1.58 && p.y<.66 && !flame){
		float bore=length(vec2(x-.79,p.y+.22));
		if(p.z>6.10){
			c=bore<.22?hot_core:(bore<.43?vec3(.98,.31,.12):ink);
			if(p.y>.11)c=mix(c,alloy,.48);
		}else if(bore>.45)c=shadow;
		else if(bore>.31)c=mix(c,alloy,.46);
	}
	if(p.z>3.08 && p.y>1.04 && x>.54 && !flame){
		// The two vertical fins retain the livery colour, then receive fixed
		// structural bands and a cap highlight instead of a flat red block.
		if(p.y>1.68 && p.y<1.93)c=mix(c,ink,.46);
		if(p.y>2.08 && p.y<2.30)c=mix(c,alloy,.48);
		if(p.y>2.30)c=mix(c,alloy,.24);
		if(p.z>4.70 && p.y<2.06)c=mix(c,ink,.18);
	}
	if(armor_level>=2 && p.z>-2.9 && p.z<3.25 && p.y>.05 && x<1.62 && !flame){
		if(abs(fract(p.z*.59)-.5)>.38)c=mix(c,vec3(.88,.96,1.),.43);
		if(armor_level>=4 && x<.34 && p.y>.56)c=vec3(1.,.97,.78);
	}
	if(gun_level>=2 && x>2.18 && x<3.2 && p.y<-.25 && p.z>-.4 && p.z<2.25)
		c=mix(c,gun_level>=4?trim:vec3(1.,.97,.78),.70);
	if(missile_level>=4 && x>3.88 && p.y<-.24 && p.z<3.2 && !stripe)c=trim;
	if(cooling_level>=3 && x<1.08 && p.y>.72 && p.z>1.7 && p.z<3.85)c=vec3(.22,.95,1.);
	if(repair_level>=3 && x<.23 && p.y>.32 && p.z>-.55 && p.z<1.42)c=vec3(.40,1.,.73);
	return c;
}
void fragment(){
	vec3 id=clamp(floor(cells),vec3(0.),grid-1.);
	ivec2 pixel=ivec2(int(id.x+grid.x*id.y),int(grid.z-1.-id.z));
	vec3 c=texelFetch(slices,pixel,0).rgb;
	if(player){
		c=markings(c,grid_origin+unit*(id+.5));
		vec3 key=light_theme==0?vec3(1.,.63,.31):vec3(.58,.876,1.);
		if(light_theme==2)c*=vec3(.67,.81,.994);
		c+=key*(.16*rim+.055*max(facing,0.))*smoothstep(.07,.44,c.b);
	}
	c*=facing>.5?1.0:(facing<-.5?.76:.92);
	c=mix(c,vec3(.16,.105,.18),damage*.18);
	ALBEDO=mix(c,vec3(1.,.82,.38),hit_flash*.53);
}
