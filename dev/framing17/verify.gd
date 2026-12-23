extends SceneTree
# Visual QA only. Load an isolated profile and render into the web canvas dimensions.
const DEST="res://../artifacts/v190/framing/"
var canvas=SubViewport.new()
var flight
var results=[]
func _initialize():
	call_deferred("run")

func stable():
	for i in 3:await RenderingServer.frame_post_draw

func measure(scene:String,dist:float):
	var g=flight
	# Observe the gameplay camera exactly as the last simulation tick left it.
	assert(g.cam.transform.is_equal_approx(g.plane_cam.transform))
	assert(is_equal_approx(g.cam.fov,g.plane_cam.fov))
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
	assert(g.web_framing==0. and g.chase_blend==0.)
	var intro=g.cam.transform
	g._on_host_event(["framing",1.0])
	g.apply_pose(0.)
	assert(g.cam.transform.is_equal_approx(intro))
	print("PASS original native framing and title")
	for scene in ["chase","turn","boost","brake"]:
		var first
		for mix in [0.,1.]:
			g.state="start"
			g._on_host_event(["framing",mix])
			g.change_mode("restart")
			for j in 76:
				if scene=="turn" and j>=49:g.panel.stick=Vector2(.86,-.13)
				if scene in ["boost","brake"] and j>=12:g.panel.touches[3]=scene
				g._physics_process(1./60.)
			var outcome=[g.jet.transform,g.cam.fov,g.battle.lock,g.battle.time,g.speed]
			if mix==0.:first=outcome
			else:assert(first==outcome)
			assert(is_equal_approx(g.chase_blend,mix))
			await measure(scene,1.21 if mix==0 else 1.42)
		var previous=results[-2]
		var current=results[-1]
		assert(current.wing_pct<previous.wing_pct and current.center_y>previous.center_y)
		assert(current.exhaust_bottom<720)
		if scene=="chase":
			assert(current.grid_w==640 and current.grid_h==360)
			assert(current.body_w==208. and previous.body_w==248.)
			assert(current.sky_gap>previous.sky_gap+18.)
		print("PASS ",scene," paired poses, lock, FOV and exhaust clearance")
	g.state="pause"
	var frozen=g.cam.transform
	g._on_host_event(["framing",-1.0])
	g._physics_process(1./60.)
	assert(g.chase_blend==1. and g.cam.transform==frozen)
	g.state="fly"
	for target in [0.,1.,0.5]:
		g._on_host_event(["framing",target])
		for k in 21:
			var before=g.chase_blend
			g._physics_process(1./60.)
			assert(absf(before-g.chase_blend)<=.050001)
			assert(g.cam.transform.is_equal_approx(g.plane_cam.transform))
		assert(is_equal_approx(g.chase_blend,target))
	print("PASS pause, resize, resume and intermediate window")
	g.jet.position.y=g.world.height_at(g.jet.position.x,g.jet.position.z)+2.
	for i in 24:
		g.camera_head=i*TAU/24
		g.camera_pitch=.56
		g.camera_roll=.31
		g.apply_pose(0.)
		var eye=g.cam.position
		assert(eye.y>=g.world.height_at(eye.x,eye.z)+11.999)
	print("PASS low-altitude camera clearance at 24 headings")
	var f=FileAccess.open(DEST+"measurements.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(results,"  "))
	f.close()
	canvas.queue_free()
	await create_timer(.3).timeout
	quit()
