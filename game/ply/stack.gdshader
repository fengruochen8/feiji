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
}

vec3 markings(vec3 c, vec3 p){
	float x=abs(p.x);
	bool flame=c.r>.98 && c.b<.43 && c.g>.32;
	bool stripe=c.r>.95 && c.g<.30;
	float tone=c.r;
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
	if(player)c=markings(c,grid_origin+unit*(id+.5));
	c*=facing>.5?1.0:(facing<-.5?.76:.92);
	c=mix(c,vec3(.16,.105,.18),damage*.18);
	ALBEDO=mix(c,vec3(1.,.82,.38),hit_flash*.53);
}
