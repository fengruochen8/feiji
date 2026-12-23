extends SceneTree
# Visual QA only. Load an isolated profile and render into the web canvas dimensions.
const DEST="res://../artifacts/v17/framing/"
const DISTANCES=[1.21,1.34,1.42,1.58]
var canvas=SubViewport.new()
var flight
var results=[]
func _initialize():
	call_deferred("run")

func stable():
	for i in 3:await RenderingServer.frame_post_draw

func measure(scene:String,dist:float,wide:bool=false):
	var g=flight
	var lowered=scene.ends_with("_lower")
	if wide:
		canvas.size=Vector2i(1600,720)
		await stable()
	# Rebuild exactly the same look-at frame used by flight.apply_pose.
	var orientation=Basis.from_euler(Vector3(g.camera_pitch,-g.camera_head,g.camera_roll))
	var eye=g.jet.position+orientation*Vector3(0,7.95,29.4+2.3*g.throttle)*dist
	eye.y=maxf(eye.y,g.world.height_at(eye.x,eye.z)+12.)
	g.cam.position=eye
	g.cam.look_at(g.jet.position+orientation*Vector3(0,2.30,-2.2)*dist,orientation.y)
	if lowered:g.cam.position+=g.cam.basis.y*1.40
	g.plane_cam.transform=g.cam.transform
	g.effects.sync(g.battle,g.cam)
	g.panel.queue_redraw()
	await stable()
	var filename="%s-%d.png"%[scene,roundi(dist*100)]
	var frame=canvas.get_texture().get_image()
	var err=frame.save_png(ProjectSettings.globalize_path(DEST+filename))
	assert(err==OK)
	var plane=g.plane_pixels.get_texture().get_image()
	var raw=plane.get_used_rect()
	var fire=[]
	for child in g.jet.get_children():
		if child is MeshInstance3D and child.material_override is ShaderMaterial and child.material_override in g.jet.exhausts:
			fire.append(child)
			child.visible=false
	await stable()
	var body=g.plane_pixels.get_texture().get_image()
	var box=body.get_used_rect()
	var solid=0
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if body.get_pixel(x,y).a>.5:solid+=1
	for node in fire:node.visible=true
	var mul=Vector2(canvas.size)/Vector2(body.get_size())
	var aim=g.panel.screen_uv(g.jet.position-g.jet.basis.z*560.)
	var pos=g.panel.screen_uv(g.jet.position)
	var row={"case":scene,"scale":dist,"file":filename,"width":canvas.size.x,"height":canvas.size.y,"grid_w":body.get_width(),"grid_h":body.get_height(),"body_w":box.size.x*mul.x,"body_h":box.size.y*mul.y,"body_top":box.position.y*mul.y,"exhaust_bottom":raw.end.y*mul.y,"solid_px":solid*mul.x*mul.y,"wing_pct":100.*box.size.x/body.get_width(),"footprint_pct":100.*solid/(body.get_width()*body.get_height()),"sight_y":aim.y,"sight_x":aim.x,"center_y":pos.y,"sky_gap":box.position.y*mul.y-aim.y,"bank":rad_to_deg(g.bank),"fov":g.cam.fov,"eye_dist":g.cam.position.distance_to(g.jet.position)}
	results.append(row)
	print("FRAME ",JSON.stringify(row))
	if wide:
		canvas.size=Vector2i(1280,720)
		await stable()

func run():
	canvas.size=Vector2i(1280,720)
	canvas.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	canvas.own_world_3d=true
	canvas.gui_disable_input=true
	root.add_child(canvas)
	flight=load("res://flight.tscn").instantiate()
	var g=flight
	g.profile_path=ProjectSettings.globalize_path(DEST+"isolated.cfg")
	canvas.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.hosted=true
	g.english=false
	g.muted=true
	g.campaign.music=false
	g.campaign.stage=0
	g.campaign.difficulty=0
	g.combat=true
	await stable()
	for scene in ["chase","turn","boost","brake"]:
		g.state="start"
		g.change_mode("restart")
		for j in 76:
			if scene=="turn" and j>=49:g.panel.stick=Vector2(.86,-.13)
			if scene in ["boost","brake"] and j>=12:g.panel.touches[3]=scene
			g._physics_process(1./60.)
		for dist in DISTANCES:await measure(scene,dist)
		await measure(scene+"_lower",1.42)
		if scene=="chase":await measure("wide",1.21,true)
	var f=FileAccess.open(DEST+"measurements.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(results,"  "))
	f.close()
	canvas.queue_free()
	await create_timer(.3).timeout
	quit()
