extends SceneTree
var app
var ui
var failures=[]
func check(ok,label):
	if ok:print("PASS ",label)
	else:
		failures.append(label)
		print("FAIL ",label)

func _initialize():
	call_deferred("run")
func touch(id,p,press):
	var event=InputEventScreenTouch.new()
	event.index=id
	event.position=p
	event.pressed=press
	ui._input(event)
func tap(p):
	touch(0,p,true)
	touch(0,p,false)
func move_stick(p):
	var motion=InputEventScreenDrag.new()
	motion.index=0
	motion.position=p
	ui._input(motion)
func tick(n):
	for i in n:app._physics_process(1./60.)
func run():
	app=load("res://flight.tscn").instantiate()
	app.profile_path=ProjectSettings.globalize_path("res://../artifacts/v190/test-flight.cfg")
	root.add_child(app)
	app.set_physics_process(false)
	ui=app.panel
	check(app.state=="start" and app.world.heights.size()==385*385,"title and height data")
	check(app.plane_pixels.size==app.landscape.size and app.landscape.size*2==app.scene_pixels.size and app.resolve.size==Vector2(app.landscape.size),"2x landscape samples resolve to the fighter grid")
	var atlas_settings=ConfigFile.new()
	var shadow_settings=ConfigFile.new()
	check(atlas_settings.load("res://world/grove.png.import")==OK and shadow_settings.load("res://world/shade.png.import")==OK and atlas_settings.get_value("params","mipmaps/generate",false) and shadow_settings.get_value("params","mipmaps/generate",false),"tree and shadow mipmap import settings")
	tap(ui.free_area().get_center())
	var old_arm=Vector3(0.,7.95,29.4+app.throttle*2.3)
	var old_look=Vector3(0.,2.30,-2.2)
	var new_arm=app.cam.position-app.jet.position
	var ratio=(old_arm.z-2.05)/(new_arm.z-2.05)
	check(ratio>.79 and ratio<.85 and new_arm.normalized().dot(old_arm.normalized())>.9999 and (-app.cam.basis.z).dot((old_look-old_arm).normalized())>.9999 and app.plane_cam.transform.is_equal_approx(app.cam.transform),"smaller jet retains sightline and trail alignment")
	app.safe=true
	app.invert=false
	var anchor=ui.origin
	touch(0,anchor,true)
	move_stick(anchor+Vector2(78,-34))
	touch(1,ui.pos("boost"),true)
	tick(106)
	check(app.speed>210 and app.jet.position.y>190 and app.heading>.62 and app.bank>.65,"multi-touch bank climb afterburner")
	touch(1,ui.pos("boost"),false)
	touch(0,anchor,false)
	tap(ui.pos("roll"))
	tick(20)
	check(app.stunt>0. and app.jet.basis.y.y<.2,"roll")
	tick(64)
	check(app.stunt==0. and absf(app.bank)<.02 and absf(app.pitch)<.02,"auto level")
	touch(1,ui.pos("brake"),true)
	tick(120)
	check(app.speed<85,"air brake")
	tap(ui.pos("pause"))
	var where=app.jet.position
	tick(65)
	check(app.jet.position==where and ui.touches.is_empty() and app.state=="pause","pause releases input and freezes aircraft")
	tap(Vector2(ui.column+100,ui.H*.5+153))
	check(app.state=="fly","resume")
	check(not app.get_tree().quit_on_go_back,"system back managed by flight")
	check(app.mix.motor.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and app.mix.air.stream.loop_end==96000,"engine and wind loop configuration")
	app.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(app.state=="pause" and not app.mix.active,"focus loss suspends inputs and sound")
	app.action("resume")
	app.action("restart")
	touch(0,anchor,true)
	move_stick(anchor+Vector2(0,92))
	tick(220)
	print("sea y=",app.jet.position.y," input=",ui.stick," clearance=",app.clearance," z=",app.jet.position.z)
	check(app.jet.position.y>=14 and app.state=="fly" and app.jet.position.y<30,"sea safety floor")
	ui.reset_inputs()
	app.action("restart")
	var min_clear=1000.
	var farthest=0.
	var returning=false
	for frame in 5400:
		tick(1)
		var pos=app.jet.position
		farthest=maxf(farthest,Vector2(pos.x,pos.z).length())
		min_clear=minf(min_clear,pos.y-app.world.height_at(pos.x,pos.z))
		returning=returning or app.return_turn!=0.
	check(min_clear>12. and app.state=="fly" and app.jet.position.is_finite(),"90s assisted terrain sweep")
	check(returning and farthest<6600. and app.return_turn==0.,"boundary recovery")
	print("90s min clearance=",min_clear," max radius=",farthest)
	app.action("restart")
	app.safe=false
	touch(0,anchor,true)
	move_stick(anchor+Vector2(0,90))
	tick(230)
	check(app.state=="crash","manual flight collision")
	tap(Vector2(ui.column+125,ui.H*.5+161))
	check(app.state=="fly" and app.jet.position.is_equal_approx(app.start_position),"crash restart")
	app.safe=true
	touch(0,anchor,true)
	move_stick(anchor+Vector2(0,-88))
	tick(960)
	check(app.jet.position.y<1830. and app.jet.position.y>1700.,"ceiling intervention")
	ui.reset_inputs()
	app.action("restart")
	touch(1,ui.pos("boost"),true)
	var max_r=0.
	for n in 4800:
		tick(1)
		max_r=maxf(max_r,Vector2(app.jet.position.x,app.jet.position.z).length())
	check(max_r<6700. and app.state=="fly","continuous boost auto-return")
	print("boost max radius=",max_r)
	app.safe=true
	app.action("home")
	app.queue_free()
	quit(0 if failures.size()==0 else 1)
