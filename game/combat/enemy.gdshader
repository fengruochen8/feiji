shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// The palette is supplied by the mesh.  A very short hit value makes the
// damage cue readable without a screen-wide flash.
uniform float hit_flash = 0.0;
uniform int role=0;
varying vec3 local;
void vertex(){ local=VERTEX; }
uniform float damage = 0.0;

void fragment(){
	vec3 c=COLOR.rgb;
	float x=abs(local.x);
	if(role==1){
		if(c.g<.24)c=vec3(.135,.035,.19);
		if(c.r>.68 && c.g<.6)c=vec3(1.,.15,.135);
		if(x>10.2 || (x>6. && local.y>3.) || (x>3.8 && x<5.4))c=vec3(1.,.765,.208);
		if(x<2.8 && local.y>1.8)c=vec3(.999,.419,.186);
	}
	if(role==2 && c.g<.5)c=mix(vec3(.13,.04,.32),vec3(.97,.25,.68),c.r);
	if(role==3 && c.g<.56)c=mix(vec3(.34,.06,.22),vec3(1.,.52,.04),c.r);
	if(role==4){
		// Ice blue wingtips and a silver spine on the first chapter's boss.
		c=mix(vec3(.055,.08,.23),vec3(.16,.51,.85),c.r);
		if(x>10. || (local.y>3. && x>5.) || (x<2.9 && local.y>1.7))c=vec3(.84,.98,1.);
		if((x>6. && x<8.) || (x<4.3 && local.z>10.5))c=vec3(.19,.97,1.);
	}
	c=mix(c,vec3(.16,.105,.18),damage*.18);
	c=mix(c,vec3(1.0,.79,.35),clamp(hit_flash,0.0,1.0)*.53);
	ALBEDO=c;
}
