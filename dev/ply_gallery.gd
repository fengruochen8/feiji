extends SceneTree
## The same imported PNGs, surface cache and shader as the Android game.
## An orthographic model inspection sheet, not a frame from a mission.
var kit=preload("res://ply/stack.gd").new()
var face=preload("res://ui/pilot.ttf")
var canvas=Control.new()

func box(x,y,w,h,tint):
	var c=ColorRect.new()
	c.color=Color(tint)
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)
	canvas.add_child(c)

func wording(s,x,y,sz,tint):
	var label=Label.new()
	label.text=s
	label.position=Vector2(x,y)
	label.add_theme_color_override("font_color",Color(tint))
	label.add_theme_font_override("font",face)
	label.add_theme_font_size_override("font_size",sz)
	canvas.add_child(label)

func inspect_part(i,model,zh,code,tint):
	var x=40+(i%3)*404
	var y=92+int(i/3)*299
	box(x,y,392,285,"152846")
	for j in 18:box(x+16+21*j,y+12,1,209,"1d3658")
	for j in 10:box(x+16,y+19+21*j,360,1,"1d3658")
	box(x+16,y+232,360,1,"426187")
	box(x+16,y+249,6,20,tint)
	wording(zh,x+32,y+239,23,"fbf6df")
	wording(code,x+361-face.get_string_size(code,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x,y+244,16,tint)
	wording("0"+str(i+1),x+23,y+17,15,"8ca7c1")
	var view=SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.size=Vector2i(130,76)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	canvas.add_child(view)
	var camera=Camera3D.new()
	view.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=15.7 if model=="stormwing" else 36.
	camera.position=Vector3(0,73,54)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.current=true
	var object=kit.create(model)
	view.add_child(object)
	object.rotation=Vector3(0,1.08,-.14)
	object.position=Vector3(0,0,0)
	var picture=TextureRect.new()
	picture.texture=view.get_texture()
	picture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	picture.position=Vector2(x+1,y+3)
	picture.size=Vector2(390,228)
	picture.material=ShaderMaterial.new()
	picture.material.shader=preload("res://world/cutout.gdshader")
	canvas.add_child(picture)

func _initialize():call_deferred("test")
func test():
	root.add_child(canvas)
	box(0,0,1280,720,"0b152d")
	wording("苍穹突击    /    战机",40,17,34,"fff0cb")
	wording("PLY2D     /     V1.5.0",1033,32,21,"74e0e1")
	inspect_part(0,"stormwing","白隼","F-01   /   STORMWING","92e2ff")
	inspect_part(1,"dart","敌机","DART","ff6a54")
	inspect_part(2,"hunter","猎手","HUNTER","ff8fcf")
	inspect_part(3,"raider","护航威胁","RAIDER","ffab4c")
	inspect_part(4,"raven","寒鸦","BOSS   /   RAVEN","5ff6ff")
	inspect_part(5,"crown","赤冕","BOSS   /   CROWN","ffcd54")
	for i in 8:await RenderingServer.frame_post_draw
	var path=ProjectSettings.globalize_path("res://../release/SkyAssault-v1.5.0-Models.png")
	quit(root.get_texture().get_image().save_png(path))
