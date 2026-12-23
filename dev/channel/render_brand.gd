extends SceneTree

# Channel artwork is rendered from the same V1.6 island, fighter and pixel
# shaders as the game.  This script has no dependencies outside this folder.
const Land=preload("res://world/islands.gd")
const Airframe=preload("res://world/jet.gd")
const FONT=preload("res://ui/pilot.ttf")
const CUTOUT=preload("res://world/cutout.gdshader")
const GLYPHS=preload("res://ui/arcade-5x7.png")
const DIGITS="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ.:/-"

# Same seven-row gold, coral and shadow construction as the in-game title.
class PixelWordmark extends Node2D:
	var label_text="SKY ASSAULT"
	var unit=9
	func _draw():
		var palette=["ffffe8","fff4be","ffdf87","ffbd58","ff983a","ff7a37","ed4f36"]
		for pass_id in 3:
			for j in label_text.length():
				var idx=DIGITS.find(label_text[j])
				if idx<0:continue
				for row in 7:
					var point=Vector2(j*unit*6+(6-row)*unit*.25,row*unit*1.5)
					var src=Rect2(idx*6,row,5,1)
					if pass_id==0:
						for offset in [Vector2(3,10),Vector2(-3,0),Vector2(3,0),Vector2(0,-3)]:
							draw_texture_rect_region(GLYPHS,Rect2(point+offset,Vector2(unit*5,unit*1.7)),src,Color("07142e"))
					else:
						var tint=Color("9c3041") if pass_id==1 else Color(palette[row])
						draw_texture_rect_region(GLYPHS,Rect2(point+Vector2(0,6 if pass_id==1 else 0),Vector2(unit*5,unit*1.5)),src,tint)

var canvas=Control.new()
var view=SubViewport.new()
var world=Land.new()
var jet=Airframe.new()
var camera=Camera3D.new()

func panel(r:Rect2,c:Color):
	var node=ColorRect.new()
	node.color=c
	node.position=r.position
	node.size=r.size
	canvas.add_child(node)

func text_line(s:String,x:float,y:float,size:int,color:Color,center:=false):
	var label=Label.new()
	label.text=s
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_shadow_color",Color("07142e"))
	label.add_theme_constant_override("shadow_offset_x",4)
	label.add_theme_constant_override("shadow_offset_y",6)
	label.position=Vector2(x,y)
	if center:
		label.size=Vector2(774,60)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	canvas.add_child(label)

func add_scene(size:Vector2i):
	view.size=size
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_DISABLED
	view.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	view.handle_input_locally=false
	canvas.add_child(view)
	view.add_child(world)
	world.add_child(jet)
	view.add_child(camera)
	jet.position=Vector3(0,154,485)
	jet.rotation=Vector3(-.04,.05,-.12)
	jet.set_livery(3)
	jet.set_upgrades([3,3,2,2,3,2])
	camera.fov=53.
	camera.near=.1
	camera.far=26500.
	camera.position=Vector3(0,178,530)
	camera.look_at(Vector3(0,156,478),Vector3.UP)
	camera.current=true
	var screen=TextureRect.new()
	screen.texture=view.get_texture()
	screen.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	screen.size=Vector2(size)
	screen.material=ShaderMaterial.new()
	screen.material.shader=CUTOUT
	canvas.add_child(screen)

func banner():
	# The offscreen Godot window renders at a 2x backing scale. Keep artwork
	# coordinates logical so the saved file is 2560x1440.
	canvas.size=Vector2(1280,720)
	panel(Rect2(0,0,1280,720),Color("09152e"))
	add_scene(Vector2i(1280,720))
	# Everything title-related stays in YouTube's 1546x423 safe strip.
	camera.position=Vector3(0,161,2446)
	camera.look_at(Vector3(0,154,2398),Vector3.UP)
	jet.position=Vector3(18.55,154.2,2398)
	jet.rotation=Vector3(.075,.24,.20)
	# Text and jet stay entirely inside YouTube's central safe strip.
	var word=PixelWordmark.new()
	word.unit=8
	word.position=Vector2(277,286)
	canvas.add_child(word)
	panel(Rect2(284,400,504,38),Color("0e1c37eb"))
	panel(Rect2(275,406,522,26),Color("0e1c37eb"))
	panel(Rect2(282,409,70,4),Color("ffb94e"))
	panel(Rect2(282,418,51,4),Color("ffdd77"))
	panel(Rect2(718,409,70,4),Color("ffb94e"))
	panel(Rect2(737,418,51,4),Color("ffdd77"))
	text_line("P I X E L    A I R    C O M B A T",147,400,23,Color("fff0c5"),true)

func avatar():
	canvas.size=Vector2(1280,1280)
	panel(Rect2(0,0,1280,1280),Color("0a1835"))
	view.size=Vector2i(1280,1280)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_DISABLED
	view.handle_input_locally=false
	canvas.add_child(view)
	view.add_child(world)
	world.add_child(jet)
	view.add_child(camera)
	jet.position=Vector3(0,156,2400)
	jet.rotation=Vector3(.02,.05,-.08)
	jet.set_livery(3)
	jet.set_upgrades([4,4,2,3,4,2])
	camera.fov=46.
	camera.near=.1
	camera.far=26500.
	camera.position=Vector3(0,163,2418)
	camera.look_at(Vector3(0,153.8,2396),Vector3.UP)
	camera.current=true
	var screen=TextureRect.new()
	screen.texture=view.get_texture()
	screen.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	screen.size=Vector2(1280,1280)
	screen.material=ShaderMaterial.new()
	screen.material.shader=CUTOUT
	canvas.add_child(screen)
	# Keep the mark inside the normal circular crop.
	# The plane deliberately fills the usual circular crop.  No tiny lettering.

func _initialize():
	call_deferred("render")

func render():
	var target=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size()>0 else "banner"
	root.add_child(canvas)
	if target=="avatar":avatar()
	else:banner()
	for n in 18:await RenderingServer.frame_post_draw
	var path="res://../release/Channel/"+target+".png"
	var error=root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	quit(error)
