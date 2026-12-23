shader_type canvas_item;
render_mode unshaded, blend_disabled;
// At half resolution each bilinear sample covers a 2x2 group in this frame.
// Restrained local contrast restores pixel clusters without a bright fringe.
void fragment(){
 vec2 dx=vec2(TEXTURE_PIXEL_SIZE.x*2.,0.);
 vec2 dy=vec2(0.,TEXTURE_PIXEL_SIZE.y*2.);
 vec3 c=texture(TEXTURE,UV).rgb;
 vec3 around=.25*(texture(TEXTURE,UV+dx).rgb+texture(TEXTURE,UV-dx).rgb+
                  texture(TEXTURE,UV+dy).rgb+texture(TEXTURE,UV-dy).rgb);
 c+=clamp((c-around)*.31,vec3(-.048),vec3(.048));
 // Soft palette steps inside each grid cell. The final upscale is nearest.
 vec3 ink=floor(c*31.+.5)/31.;
 COLOR=vec4(mix(c,ink,.58),1.);
}
