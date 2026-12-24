extends Node3D

const Land=preload("res://world/islands.gd")
const Airframe=preload("res://world/jet.gd")
const Controls=preload("res://ui/instruments.gd")
const Sound=preload("res://audio/engine.gd")
var campaign=preload("res://combat/campaign.gd").new()
var profile_path="user://pilot.cfg"
var saved=true
var sync_status="local"
var day_check=0.
var english=false
var host
var host_event
var hosted=false
var portable=preload("res://ui/playables.gd").new()
var combat=false
var battle=preload("res://combat/sortie.gd").new()
var effects=preload("res://combat/visuals.gd").new()
var world=Land.new()
var jet=Airframe.new()
var cam=Camera3D.new()
var scene_pixels=SubViewport.new()
var plane_pixels=SubViewport.new()
var landscape=SubViewport.new()
var resolve=TextureRect.new()
# One transform for scenery, sights, wing trails and the pixel aircraft.
const CHASE_DISTANCE_SCALE=1.21
const WEB_CHASE_DISTANCE=1.42
const WEB_LIFT=1.40
var web_framing=0.0
var chase_blend=0.0
var web_deck=false
var plane_cam=Camera3D.new()
var backdrop=TextureRect.new()
var fighter=TextureRect.new()
var panel=Controls.new()
var mix=Sound.new()
var state="start"
var speed=155.
var throttle=0.
var heading=0.
var bank=0.
var pitch=0.
var telemetry_start=0
var frames=0
var menu_warmup=-1
var warmup_delay=0.

func _process(_dt):
	day_check+=_dt
	if day_check>=1. and state!="fly":
		day_check=0.
		if campaign.career.roll_day(campaign.career.today()):panel.logbook.received=0
		if panel.menu=="career":panel.queue_redraw()
	if web_deck:portable.tick(self,_dt)
	if menu_warmup>=0 and menu_warmup<4:
		if state!="start":menu_warmup=-1
		elif panel.menu=="":
			warmup_delay-=_dt
			if warmup_delay<=0.:
				if menu_warmup==0:world.add_shoreline()
				else:effects.warmup(cam,menu_warmup-1)
				menu_warmup+=1
				warmup_delay=.18
	if state!="fly":return
	if frames==0:telemetry_start=Time.get_ticks_msec()
	frames+=1
	if frames==481:
		print("Flight sample | 480 frames | ",Time.get_ticks_msec()-telemetry_start," ms | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws")

var camera_head=0.
var camera_pitch=0.
var camera_roll=0.
var stunt=0.
var roll_dir=1.
var distance=0.
var flight_time=0.
var demo_time=0.
var return_turn=0.
var warning=""
var safe=true
var muted=false
var invert=false
var clearance=0.
var alert_time=0.
var start_position=Vector3(0,151,2400)
var settings=ConfigFile.new()
var controls=preload("res://ui/bindings.gd").new()
var best_kills=0
var personal_best=0.
var boost=false
var braking=false

# The independent browser export flushes user:// to IndexedDB asynchronously.
# Prefer a newer completed local snapshot if the tab was reloaded during that gap.
func load_local_profile():
	settings.load(profile_path)
	if not OS.has_feature("web") or host==null:return
	var cached=host.readLocal()
	if typeof(cached)!=TYPE_STRING or cached.is_empty():return
	var recent=ConfigFile.new()
	if recent.parse(cached)!=OK or not recent.has_section("pilot"):return
	var revision=recent.get_value("pilot","local_revision",0)
	if typeof(revision)==TYPE_INT and revision>int(settings.get_value("pilot","local_revision",0)):
		settings=recent
		settings.save(profile_path)

func save_local_profile()->bool:
	if not OS.has_feature("web") or host==null:return settings.save(profile_path)==OK
	settings.set_value("pilot","local_revision",int(settings.get_value("pilot","local_revision",0))+1)
	var mirrored=host.writeLocal(settings.encode_to_text())
	return settings.save(profile_path)==OK or mirrored

func _ready():
	get_tree().auto_accept_quit=false
	get_tree().quit_on_go_back=false
	if OS.has_feature("web"):
		host=JavaScriptBridge.get_interface("SkyHost")
		hosted=host!=null and host.playable
		web_deck=host!=null and host.framing!=null
		if web_deck:web_framing=clampf(float(host.framing),0.,1.)
	if hosted:
		var data=host.readSave()
		saved=host.canSave and (data=="" or settings.parse(data)==OK)
		sync_status="ready" if saved else "blocked"
		if not saved:
			settings.clear()
			host.blockSave()
		if settings.has_section_key("pilot","language"):settings.erase_section_key("pilot","language")
		AudioServer.set_bus_mute(0,not host.sound)
	elif OS.has_feature("playables"):
		push_error("Missing Playables bridge")
		return
	else:load_local_profile()
	# Pre-1.6 profiles were Chinese. Keep them in Chinese until the pilot switches.
	var new_pilot=not settings.has_section("pilot")
	var default_lang="zh" if settings.has_section("pilot") or (not OS.has_feature("web") and OS.get_locale_language()=="zh") else "en"
	if hosted:
		english=host.english
	elif OS.has_feature("web") and host!=null and new_pilot:
		english=host.english
	else:
		english=settings.get_value("pilot","language",default_lang)=="en"
	campaign.read_progress(settings)
	controls.read(settings)
	if hosted:
		best_kills=maxi(campaign.personal,clampi(int(settings.get_value("pilot","best_kills",0)),0,2147483647))
	safe=settings.get_value("pilot","safe",true)
	muted=settings.get_value("pilot","muted",false)
	invert=settings.get_value("pilot","invert",false)
	personal_best=settings.get_value("pilot","distance",0.)
	# Keep the fighter crisp. Only the landscape needs spatial antialiasing.
	for view in [landscape,scene_pixels,plane_pixels]:
		view.own_world_3d=true
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		view.handle_input_locally=false
		view.msaa_3d=Viewport.MSAA_DISABLED
		view.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
		view.gui_disable_input=true
		if view==scene_pixels:landscape.add_child(view)
		else:add_child(view)
	landscape.disable_3d=true
	resolve.texture=scene_pixels.get_texture()
	resolve.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	resolve.mouse_filter=Control.MOUSE_FILTER_IGNORE
	resolve.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	resolve.material=ShaderMaterial.new()
	resolve.material.shader=preload("res://world/resolve.gdshader")
	landscape.add_child(resolve)
	plane_pixels.transparent_bg=true
	scene_pixels.add_child(world)
	world.add_child(effects)
	plane_pixels.add_child(jet)
	jet.wingbat.reparent(world,false)
	jet.wingbat.transform=Transform3D.IDENTITY
	for surface in [backdrop,fighter]:
		surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
		surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		surface.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(surface)
	backdrop.texture=landscape.get_texture()
	fighter.texture=plane_pixels.get_texture()
	fighter.material=ShaderMaterial.new()
	fighter.material.shader=preload("res://world/cutout.gdshader")
	get_viewport().size_changed.connect(fit_pixels)
	fit_pixels()
	cam.near=.45
	cam.far=26500.
	cam.fov=57.
	scene_pixels.add_child(cam)
	cam.current=true
	plane_cam.near=.45
	plane_cam.far=400.
	plane_pixels.add_child(plane_cam)
	plane_cam.current=true
	add_child(mix)
	panel.game=self
	add_child(panel)
	jet.set_upgrades(campaign.gear.levels)
	reset_run()
	set_audio()
	if not web_deck and DisplayServer.get_name()!="headless":effects.warmup(cam)
	if host!=null:
		host_event=JavaScriptBridge.create_callback(_on_host_event)
		host.connectGame(host_event)
		update_keys()
		RenderingServer.frame_post_draw.connect(_game_ready,CONNECT_ONE_SHOT)
	print("SkyAssault ",ProjectSettings.get_setting_with_override("application/config/version")," Campaign | Ready | ",DisplayServer.get_name()," ",RenderingServer.get_video_adapter_name())

func update_keys():
	if not web_deck or host.keyGuide==null:return
	var guide=controls.key_label("move_up")+controls.key_label("move_left")+controls.key_label("move_down")+controls.key_label("move_right")
	var mouse="Mouse" if english else "鼠标"
	if controls.steer:guide=mouse+" / "+guide
	guide+="    "+panel.devices.mouse_label(self,true)+"/"+controls.key_label("gun")+("  Guns" if english else "  机炮")
	guide+="    "+panel.devices.mouse_label(self,false)+"/"+controls.key_label("missile")+("  Missile" if english else "  导弹")
	guide+="    "+controls.key_label("boost")+" / "+controls.key_label("brake")+("  Speed" if english else "  加减速")
	guide+="    "+controls.key_label("roll")+("  Roll" if english else "  翻滚")
	guide+="    P  "+("Pause" if english else "暂停")
	host.keyGuide(guide)

func _game_ready():
	if web_deck:
		menu_warmup=0
		warmup_delay=.32
		web_framing=clampf(float(host.framing),0.,1.)
		portable.tick(self,0.)
	host.ready()

func _on_host_event(args):
	match args[0]:
		"pause":
			if state=="fly":change_mode("pause")
			panel.reset_inputs()
			get_tree().paused=true
			AudioServer.set_bus_mute(0,true)
			RenderingServer.render_loop_enabled=false
		"resume":
			RenderingServer.render_loop_enabled=true
			get_tree().paused=false
			AudioServer.set_bus_mute(0,not host.sound)
			panel.queue_redraw()
		"sound":AudioServer.set_bus_mute(0,get_tree().paused or not host.sound)
		"pointer_exit":panel.devices.leave_canvas()
		"resize_input":panel.reset_inputs()
		"framing":web_framing=clampf(float(args[1]),0.,1.)
		"tap","down","up","axis","clear":
			portable.event(self,args)
		"failed","saved","saving","retrying":
			if sync_status!="blocked":sync_status=args[0]
			saved=sync_status not in ["failed","blocked"]
			panel.queue_redraw()

func fit_pixels():
	var logical=get_viewport().get_visible_rect().size
	# Use whole physical pixels, extending the horizon for wider Android screens.
	var physical=Vector2(DisplayServer.window_get_size())
	if physical.x<360. or physical.y<160. or physical.x<physical.y:physical=logical
	var pitch_px=maxf(1.,round(physical.y/360.))
	# Size only on resize. A fixed grid keeps detail stable during combat.
	var rows=clampi(roundi(physical.y/pitch_px),312,400)
	var grid=Vector2i(roundi(rows*logical.x/logical.y),rows)
	landscape.size=grid
	plane_pixels.size=grid
	scene_pixels.size=grid*2
	resolve.size=Vector2(grid)
	for surface in [backdrop,fighter]:
		surface.size=logical

func save_choices():
	controls.write(settings)
	update_keys()
	personal_best=maxf(personal_best,distance)
	for k in ["safe","muted","invert"]:
		settings.set_value("pilot",k,get(k))
	settings.set_value("pilot","distance",personal_best)
	if not hosted:settings.set_value("pilot","language","en" if english else "zh")
	campaign.store_progress(settings)
	if hosted:
		if combat and state=="fly":best_kills=maxi(best_kills,battle.kills)
		settings.set_value("pilot","best_kills",best_kills)
		saved=host.writeSave(settings.encode_to_text(),best_kills)
		if OS.has_feature("web"):sync_status=str(host.saveState)
		if not saved and sync_status!="blocked":sync_status="failed"
	else:
		saved=save_local_profile()
		sync_status="local" if saved else "failed"
	if not saved:push_warning("Unable to save pilot profile")

func retry_profile():
	if sync_status!="failed":return
	if hosted and OS.has_feature("web"):host.retrySave()
	else:save_choices()
	panel.queue_redraw()

# Fail closed on rejected writes. Asynchronous failures retain the newest
# in-memory profile so that an explicit retry can send the whole snapshot.
func career_action(key:String)->int:
	if panel.menu!="career" or state not in ["start","won","lost","crash"]:return 0
	if hosted and not host.canSave:return 0
	var logbook=campaign.career
	var p=campaign.pilots
	var before=logbook.ranks[p.active].duplicate()
	var points=campaign.gear.points
	logbook.roll_day(logbook.today())
	var prior=logbook.claimed
	var amount=1
	if key=="claim":
		amount=logbook.collect(campaign.gear)
		if amount==0:return 0
	elif key=="respec":
		if logbook.spent(p.active)==0:return 0
		logbook.ranks[p.active].fill(0)
	elif key in ["train0","train1","train2"]:
		if not logbook.train(p,int(key.right(1))):return 0
	else:return 0
	save_choices()
	if not saved:
		logbook.ranks[p.active]=before
		campaign.gear.points=points
		logbook.claimed=prior
		campaign.store_progress(settings)
		return 0
	if not muted:mix.effect("lock")
	return amount

func buy_part(part:int)->bool:
	if panel.menu!="workshop" or state not in ["start","won","lost","crash"]:return false
	var gear=campaign.gear
	var balance=gear.points
	if not gear.buy(part):return false
	save_choices()
	if not saved:
		gear.points=balance
		gear.levels[part]-=1
		gear.save_pilot(settings)
		return false
	jet.set_upgrades(gear.levels)
	if not muted:mix.effect("lock")
	return true

func reset_run():
	speed=155.
	heading=0.
	pitch=0.
	bank=0.
	flight_time=0.
	frames=0
	distance=0.
	alert_time=0.
	return_turn=0.
	warning=""
	stunt=0.
	start_position=campaign.START[campaign.stage] if combat else campaign.START[0]
	var sky=campaign.ATMOS[campaign.stage] if combat else campaign.free_sky
	set_look(sky,campaign.paint)
	jet.position=start_position
	jet.rotation=Vector3.ZERO
	camera_head=0.
	camera_pitch=0.
	camera_roll=0.
	throttle=.60
	clearance=jet.position.y
	panel.reset_inputs()
	jet.clear_traces()
	chase_blend=web_framing if state=="fly" else 0.
	apply_pose(0.)
	effects.clear()
	battle.reset(self,combat)
	if state=="fly":
		# An immediate launch can bypass the menu idle frames.
		world.add_shoreline()
		campaign.career.begin()
		if combat:campaign.pilots.begin_sortie()
	if combat:effects.sync(battle,cam)

# Commit the reward as soon as the final target is destroyed. The short
# explosion sequence remains cosmetic, so pausing or leaving it cannot erase a win.
func confirm_victory():
	if not combat or campaign.stage==campaign.ENDLESS or battle.committed:return
	battle.committed=true
	campaign.pilots.settle(battle.kills,true,campaign.is_boss_stage(campaign.stage),battle.rules.level)
	campaign.grade(battle,true)
	campaign.career.finish(campaign,battle,battle.elapsed,true,true)
	save_choices()

# Every Endless wave is a save point. Its incremental reward survives an app
# close, while the eventual sortie close only pays the unrecorded remainder.
func checkpoint_survival():
	if not combat or campaign.stage!=campaign.ENDLESS:return
	campaign.pilots.checkpoint(battle.kills)
	campaign.record_survival(battle.kills)
	campaign.career.checkpoint(campaign,battle,flight_time)
	save_choices()

func set_look(sky:int,paint:int):
	world.set_theme_id(sky)
	jet.set_livery(paint)
	jet.set_sky_light(sky)

func change_mode(next:String):
	# The kill has already been credited. Keep the outcome visible if a ground
	# contact happens while the short victory explosion is still playing.
	if combat and battle.committed and next in ["lost","crash"]:next="won"
	var leaving=state in ["fly","pause"] and next not in ["fly","pause"]
	if state=="fly":frames=0
	if leaving and not battle.committed:
		var won=next=="won" and combat
		if combat:
			campaign.pilots.settle(battle.kills,won,won and campaign.is_boss_stage(campaign.stage),battle.rules.level)
			if battle.survival:campaign.record_survival(battle.kills)
			elif next in ["won","lost","crash"]:campaign.grade(battle)
		campaign.career.finish(campaign,battle,battle.elapsed if won else flight_time,combat,won)
		save_choices()
	elif state=="fly" and not battle.committed:
		if combat and battle.survival:checkpoint_survival()
		else:
			campaign.career.clock_flight(flight_time)
			save_choices()
	panel.reset_inputs()
	panel.cinematic=false
	if next=="restart":
		state="fly"
		panel.menu=""
		panel.clean=false
		panel.cinematic=false
		reset_run()
		next="fly"
	if next=="start":
		combat=false
		state="start"
		panel.menu=""
		campaign.stage=mini(campaign.completed,campaign.ENDLESS-1)
		panel.clean=false
		panel.cinematic=false
		reset_run()
	state=next
	mix.active=state=="fly" and not muted
	set_audio()
	if state in ["won","lost","crash"] and not muted:mix.stinger(state=="won")
	if state in ["won","lost","crash"]:print("Debrief | ",state," | stage ",campaign.stage+1," | kills ",battle.kills," | hull ",battle.hull," | stars ",campaign.stars)
	panel.queue_redraw()

func select_pilot(id:int)->bool:
	if state!="start" or panel.menu!="pilots":return false
	var previous=campaign.pilots.active
	if not campaign.pilots.select_pilot(id):return false
	save_choices()
	if saved:return true
	campaign.pilots.select_pilot(previous)
	campaign.store_progress(settings)
	return false

func set_audio():
	mix.score(state,campaign.music and (hosted or not muted),combat)

func action(key:String):
	if panel.menu!="" or key in ["map","hangar","options","controls","next","target","difficulty","workshop","pilots","career","daily","talents","retry_save"]:
		if panel.menu_action(key):return
	match key:
		"combat","launch":
			combat=key=="combat"
			change_mode("restart")
		"restart":
			if state!="start":change_mode("restart")
		"missile":
			if state=="fly" and combat:battle.fire_missile()
		"follow":
			if state=="fly" and combat:battle.toggle_follow()
		"pause":
			if state=="fly":change_mode("pause")
		"resume":change_mode("fly")
		"home":change_mode("start")
		"mute","safe","invert","music","gain","sky":
			if key=="music":campaign.music=not campaign.music
			if key=="gain":campaign.sensitivity=(campaign.sensitivity+1)%3
			if key=="sky":
				campaign.free_sky=(campaign.free_sky+1)%3
				world.set_theme_id(campaign.free_sky)
			if key=="mute":
				muted=not muted
				if hosted:mix.active=state=="fly" and not muted
			if key=="safe": safe=not safe
			if key=="invert": invert=not invert
			save_choices()
			set_audio()
			panel.queue_redraw()
		"roll":
			if state=="fly" and stunt<=0.:
				var turn=panel.axes().x
				roll_dir=-1. if (turn<-.12 or bank<-.15 and turn<.12) else 1.
				stunt=battle.ROLL_LENGTH
				if combat:battle.evade()
		"lang_en","lang_zh":
			if state=="start" and panel.menu=="":
				english=key=="lang_en"
				save_choices()
				panel.queue_redraw()
		"cinematic":
			if state!="fly":return
			panel.reset_inputs()
			panel.cinematic=not panel.cinematic
			panel.camera_hint=2.2
			panel.queue_redraw()
		"hud":
			panel.reset_inputs()
			if panel.cinematic:panel.cinematic=false
			else:panel.clean=not panel.clean
			panel.queue_redraw()
		"quit":
			if state in ["fly","pause"]:change_mode("start")
			else:save_choices()
			get_tree().quit()

func _notification(what):
	if what==NOTIFICATION_WM_MOUSE_EXIT and is_instance_valid(panel):
		panel.devices.leave_canvas()
	if hosted:return
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state=="fly":change_mode("pause")
		elif is_instance_valid(mix):mix.active=false
	if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready() and state=="start":set_audio()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST or what==NOTIFICATION_WM_CLOSE_REQUEST:
		if state=="fly":change_mode("pause")
		elif panel.menu!="":action("close")
		elif state=="start":action("quit")
		else:change_mode("start")

func _physics_process(dt):
	if panel.menu=="workshop":
		# Render the live jet to the workshop's instrument panel. Keep the
		# campaign view, result and simulation time frozen behind it.
		demo_time+=dt
		jet.basis=Basis.from_euler(Vector3(.04,.72+.66*sin(demo_time*.45),.08))
		plane_cam.position=jet.position+Vector3(0.,20.,25.)
		plane_cam.look_at(jet.position,Vector3.UP)
		plane_cam.fov=46.
		panel.queue_redraw()
		return
	if state=="start":
		demo_time+=dt
		jet.position=start_position+Vector3(sin(demo_time*.31)*5.,sin(demo_time*.6)*3.,-(1.-cos(demo_time*.105))*39.)
		bank=.14+.095*sin(demo_time*.6)
		camera_head=sin(demo_time*.37)*.037
		apply_pose(dt)
		if panel.menu=="hangar":
			jet.basis=Basis.from_euler(Vector3(.06,demo_time*.44,.08))
			var arm=Vector3(0.,17.9,20.9)
			var offset=Vector3(-8.4,-2.68,0.)
			plane_cam.position=jet.position+arm+offset
			plane_cam.look_at(jet.position+offset,Vector3.UP)
			plane_cam.fov=47.
		panel.queue_redraw()
		return
	if state!="fly":return
	flight_time+=dt
	panel.devices.tick(dt)
	panel.camera_hint=maxf(0.,panel.camera_hint-dt)
	# Glide across viewport changes, but never move the camera while paused.
	chase_blend=move_toward(chase_blend,web_framing,dt*3.)
	var stick=panel.axes()*[.74,1.,1.24][campaign.sensitivity]
	stick.x=clampf(stick.x,-1.,1.)
	stick.y=clampf(stick.y,-1.,1.)
	if combat:stick=battle.pilot_axes(stick,dt)
	boost=panel.held("boost")
	braking=panel.held("brake")
	var x=stick.x
	var lift=(-1. if not invert else 1.)*stick.y
	var pos=jet.position
	warning=""
	alert_time=maxf(0.,alert_time-dt)
	# Edge steering retains altitude control while gently steering back inland.
	var radius=Vector2(pos.x,pos.z).length()
	if radius>5440. and return_turn==0.:
		var toward=wrapf(atan2(-pos.x,pos.z)-heading,-PI,PI)
		return_turn=1. if toward>=0. else -1.
	if return_turn!=0.:
		var aim=wrapf(atan2(-pos.x,pos.z)-heading,-PI,PI)
		x=return_turn*clampf(absf(aim)*2.6,.08,1.)
		warning="正在返回群岛"
		if radius<5150. and absf(aim)<.36:return_turn=0.
	var cruise_speed=78. if braking else (battle.assisted_speed() if combat else 153.)
	var full_boost=boost and not braking
	if full_boost:cruise_speed=battle.equipment.boost
	cruise_speed-=sin(pitch)*36.+absf(bank)*6.
	var rate=74. if braking else (battle.equipment.accel if full_boost else 46.)
	speed=move_toward(speed,clampf(cruise_speed,70.,battle.equipment.boost+11.),rate*dt)
	throttle=lerpf(throttle,1. if boost else (.0 if braking else .28),1.-exp(-dt*5.))
	bank=lerpf(bank,x*1.19,1.-exp(-dt*5.1))
	# Banking changes the horizontal velocity over time instead of rotating the map.
	heading+=sin(bank)*clampf(121./speed,.56,1.3)*dt
	var dir=Vector3(sin(heading),0.,-cos(heading))
	var target_pitch=lift*1.06
	if safe or return_turn!=0.:
		for t in [.36,.82,1.38,2.05]:
			var ahead=pos+dir*speed*t
			var sea_floor=world.surface(ahead.x,ahead.z)
			if sea_floor < -40. and t>.83:continue
			var floor_safe=maxf(0.,sea_floor)+17.+smoothstep(-40.,12.,sea_floor)*44.
			var demand=atan2(floor_safe-pos.y,speed*t)
			if demand>target_pitch:
				target_pitch=minf(demand,1.10 if t<.4 else (.71 if t<1. else .42))
				if demand>.07 or lift<-.04:alert_time=.5
		if alert_time>0. and warning=="":warning="低空保护"
	if pos.y>1700.:
		target_pitch=minf(target_pitch,(1820.-pos.y)*.005)
		warning="已接近高度上限"
	pitch=lerpf(pitch,target_pitch,1.-exp(-dt*3.8))
	stunt=maxf(0.,stunt-dt)
	var velocity=dir*cos(pitch)+Vector3.UP*sin(pitch)
	pos+=velocity*speed*dt
	distance+=speed*dt
	var field=world.surface(pos.x,pos.z)
	var ground=maxf(0.,field)
	clearance=pos.y-ground
	if safe or return_turn!=0.:
		pos.y=maxf(pos.y,ground+15.+smoothstep(-40.,10.,field)*42.)
		clearance=pos.y-ground
	elif clearance<4. or intersects_ground(jet.position,pos):
		change_mode("crash")
		return
	elif clearance<60.:
		warning="拉起机头"
	jet.position=pos
	camera_head=lerp_angle(camera_head,heading,1.-exp(-dt*5.85))
	camera_pitch=lerpf(camera_pitch,pitch,1.-exp(-dt*5.6))
	camera_roll=lerpf(camera_roll,-bank*.34,1.-exp(-dt*3.75))
	apply_pose(dt)
	if combat:
		battle.tick(dt,velocity*speed,panel.held("gun"))
		effects.sync(battle,cam)
		if battle.ended!="":
			change_mode(battle.ended)
			return
	mix.update_sound(speed,throttle,bank)
	panel.queue_redraw()

func intersects_ground(start:Vector3,end:Vector3)->bool:
	var segments=ceili(start.distance_to(end)/1.6)
	for k in range(1,segments):
		var spot=start.lerp(end,float(k)/segments)
		if spot.y-world.height_at(spot.x,spot.z)<4.0:return true
	return false

func apply_pose(dt:float):
	var spin=0.
	if stunt>0.:spin=TAU*roll_dir*smoothstep(0.,1.,1.-stunt/.9)
	jet.basis=Basis.from_euler(Vector3(pitch,-heading,-bank-spin))
	var frame=Basis.from_euler(Vector3(camera_pitch,-camera_head,camera_roll))
	var d=29.4+throttle*2.3
	var framing=0. if state=="start" else chase_blend
	var distance_scale=lerpf(CHASE_DISTANCE_SCALE,WEB_CHASE_DISTANCE,framing)
	var eye=jet.position+frame*Vector3(0.,7.95,d)*distance_scale
	eye.y=maxf(eye.y,world.height_at(eye.x,eye.z)+12.)
	cam.position=eye
	var up=frame.y
	cam.look_at(jet.position+frame*Vector3(0,2.30,-2.2)*distance_scale,up)
	if framing>0.:
		# Translate along camera up AFTER aiming. A pitch change would also
		# shift the horizon. Recheck the ground at the new eye on steep ridges.
		var raised=cam.position+cam.basis.y*(WEB_LIFT*framing)
		raised.y=maxf(raised.y,world.height_at(raised.x,raised.z)+12.)
		cam.position=raised
	cam.fov=52.5+throttle*6.5
	plane_cam.transform=cam.transform
	plane_cam.fov=cam.fov
	jet.demo=state=="start"
	jet.wingbat.visible=panel.menu!="hangar" and (not web_deck or state!="start" or demo_time>=.23)
	jet.vfx(cam,throttle,absf(bank)*.8,dt)
