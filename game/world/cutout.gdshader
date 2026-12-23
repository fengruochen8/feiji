shader_type canvas_item;
render_mode unshaded;
void fragment(){
 vec4 base=texture(TEXTURE,UV);
 vec2 px=TEXTURE_PIXEL_SIZE;
 float ring=max(max(texture(TEXTURE,UV+vec2(px.x,0.)).a,texture(TEXTURE,UV-vec2(px.x,0.)).a),
                max(texture(TEXTURE,UV+vec2(0.,px.y)).a,texture(TEXTURE,UV-vec2(0.,px.y)).a));
 COLOR=(base.a<.4 && ring>.8)?vec4(.062,.047,.184,1.):base;
}