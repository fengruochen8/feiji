extends SceneTree
## Playables V1.7 storefront artwork. Every visible object is built by the
## game's own island and Ply2D aircraft renderers; Godot does final sizing.
const Land = preload("res://world/islands.gd")
const Airframe = preload("res://world/jet.gd")
const StackKit = preload("res://ply/stack.gd")
const Cutout = preload("res://world/cutout.gdshader")

var canvas := Control.new()
var viewport := SubViewport.new()
var world := Land.new()
var hero := Airframe.new()
var camera := Camera3D.new()
var kit := StackKit.new()

func _initialize() -> void:
	call_deferred("render")

func pixel_bar(rect: Rect2, tint: Color) -> void:
	var block := ColorRect.new()
	block.color = tint
	block.position = rect.position
	block.size = rect.size
	canvas.add_child(block)

func add_enemy(kind: String, pos: Vector3, rot: Vector3, scale_value := 1.0) -> void:
	var enemy: Node3D = kit.create(kind)
	enemy.position = pos
	enemy.rotation = rot
	enemy.scale = Vector3.ONE * scale_value
	world.add_child(enemy)

func add_scene(size: Vector2i) -> void:
	canvas.size = Vector2(size)
	pixel_bar(Rect2(Vector2.ZERO, Vector2(size)), Color("08142b"))
	viewport.size = size
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.handle_input_locally = false
	canvas.add_child(viewport)
	viewport.add_child(world)
	world.add_child(hero)
	viewport.add_child(camera)
	hero.position = Vector3(-1.4, 154.4, 477.5)
	hero.rotation = Vector3(-0.10, 0.08, -0.31)
	hero.set_livery(3)
	hero.set_upgrades([4, 4, 3, 3, 4, 3])
	# Actual enemy meshes from the Ply2D combat roster, arranged as a chase.
	add_enemy("raider", Vector3(14.0, 160.5, 422.0), Vector3(-0.10, -0.48, 0.13), 1.08)
	add_enemy("hunter", Vector3(-21.0, 164.0, 407.0), Vector3(0.02, 0.52, -0.19), 0.88)
	add_enemy("dart", Vector3(30.0, 174.0, 377.0), Vector3(0.06, -0.48, 0.20), 0.72)
	camera.fov = 57.0
	camera.near = 0.1
	camera.far = 26500.0
	camera.current = true
	var picture := TextureRect.new()
	picture.texture = viewport.get_texture()
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.size = Vector2(size)
	picture.material = ShaderMaterial.new()
	picture.material.shader = Cutout
	canvas.add_child(picture)

func wide() -> void:
	add_scene(Vector2i(1920, 1080))
	camera.position = Vector3(-5.0, 166.2, 535.0)
	camera.look_at(Vector3(0.0, 156.2, 461.0), Vector3.UP)
	# A restrained in-engine HUD-like flight framing, no platform mimicry or text.
	pixel_bar(Rect2(88, 92, 166, 7), Color("ffcf64"))
	pixel_bar(Rect2(88, 106, 106, 5), Color("fff1bd"))
	pixel_bar(Rect2(1666, 924, 166, 7), Color("ff7c54"))
	pixel_bar(Rect2(1726, 938, 106, 5), Color("ffc95a"))

func square() -> void:
	add_scene(Vector2i(1440, 1440))
	hero.position = Vector3(-0.6, 154.7, 477.0)
	hero.rotation = Vector3(-0.08, 0.14, -0.38)
	camera.fov = 51.0
	camera.position = Vector3(-4.0, 166.2, 530.0)
	camera.look_at(Vector3(0.0, 156.0, 466.0), Vector3.UP)
	pixel_bar(Rect2(116, 118, 172, 8), Color("ffcf64"))
	pixel_bar(Rect2(116, 134, 108, 5), Color("fff1bd"))
	pixel_bar(Rect2(1152, 1272, 172, 8), Color("ff7c54"))
	pixel_bar(Rect2(1216, 1288, 108, 5), Color("ffc95a"))

func vertical() -> void:
	add_scene(Vector2i(1000, 1400))
	hero.position = Vector3(-1.3, 154.0, 476.0)
	hero.rotation = Vector3(-0.06, 0.10, -0.43)
	camera.fov = 47.0
	camera.position = Vector3(-4.0, 165.0, 533.0)
	camera.look_at(Vector3(0.0, 156.0, 468.0), Vector3.UP)
	pixel_bar(Rect2(70, 86, 146, 7), Color("ffcf64"))
	pixel_bar(Rect2(70, 100, 90, 5), Color("fff1bd"))
	pixel_bar(Rect2(784, 1300, 146, 7), Color("ff7c54"))
	pixel_bar(Rect2(840, 1314, 90, 5), Color("ffc95a"))

func write_art(name: String, expected: Vector2i) -> int:
	for frame in 4:
		await RenderingServer.frame_post_draw
	print("STORE17_FRAMES_READY")
	# Capture the actual game viewport rather than the desktop-sized root window.
	# This keeps portrait art fully filled on Windows regardless of HiDPI scaling.
	var image := viewport.get_texture().get_image()
	# Godot performs any final scaling to the portal's exact pixel dimensions.
	image.resize(expected.x, expected.y, Image.INTERPOLATE_NEAREST)
	var result := image.save_png(ProjectSettings.globalize_path("res://../release/Playables-v1.9.1/Listing/" + name))
	print("STORE17_SAVE_RESULT=", result)
	return result

func render() -> void:
	print("STORE17_RENDER_START")
	root.add_child(canvas)
	var mode := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "16x9"
	var error := OK
	if mode == "1x1":
		square()
		print("STORE17_SCENE_BUILT")
		error = await write_art("thumbnail-1x1.png", Vector2i(1440, 1440))
	elif mode == "5x7":
		vertical()
		print("STORE17_SCENE_BUILT")
		error = await write_art("thumbnail-5x7.png", Vector2i(1000, 1400))
	else:
		wide()
		print("STORE17_SCENE_BUILT")
		error = await write_art("thumbnail-16x9.png", Vector2i(1920, 1080))
	quit(error)
