extends SceneTree
# Repeatable gameplay captures. No injected camera poses or player profile edits.
var canvas=SubViewport.new()
var flight
var target:String
var movie=false
var bench=false
var results=[]
var zero=0
func _initialize():
	call_deferred("run")

func frame(n:int):
	for i in n:await RenderingServer.frame_post_draw

func snap(name:String):
	var source=canvas.get_texture().get_image()
	var status=source.save_png(target.path_join(name+".png"))
	if status!=OK:
		push_error("Cannot write capture %s (%s)"%[name,status])
		quit(1)
	if not name.begins_with("f0"):
		print("CAPTURE ",name," ",flight.jet.position," state ",flight.state)

func run():
	var args=OS.get_cmdline_user_args()
	target=ProjectSettings.globalize_path("res://../artifacts/v182/visual/")
	DirAccess.make_dir_recursive_absolute(target)
	var combat_only="combat-only" in args
	movie="movie" in args or combat_only
	bench="bench" in args
	canvas.size=Vector2i(1280,720)
	canvas.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	canvas.own_world_3d=true
	canvas.gui_disable_input=true
	root.add_child(canvas)
	flight=load("res://flight.tscn").instantiate()
	var g=flight
	g.profile_path=target.path_join("probe.cfg")
	var cfg=ConfigFile.new()
	cfg.set_value("pilot","muted",true)
	cfg.save(g.profile_path)
	canvas.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.english=false
	g.muted=true
	g.campaign.music=false
	await frame(5)
	print("GRID ",g.landscape.size," SCENE ",g.scene_pixels.size," FIGHTER ",g.plane_pixels.size)
	if not bench:snap("home")
	for scene in ["coast","alpine","moon","combat"]:
		if combat_only and scene!="combat":
			zero+=180 if scene=="coast" else 120
			continue
		g.state="start"
		g.campaign.stage={"coast":0,"alpine":1,"moon":2,"combat":0}[scene]
		g.campaign.free_sky=g.campaign.stage
		g.campaign.difficulty=0
		g.combat=scene=="combat"
		g.web_framing=1.
		g.change_mode("restart")
		g.panel.cinematic=not g.combat
		g.panel.queue_redraw()
		await frame(4)
		var count=180 if scene=="coast" else 120
		var draws=0
		var primitives=0
		var timings=[]
		for j in count:
			var t=j/30.
			if not g.combat:
				if scene=="coast":
					g.panel.stick=Vector2(-.34*smoothstep(.6,1.7,t)+.68*smoothstep(2.1,3.2,t)-.34*smoothstep(4.,5.,t),.11 if t<1.65 else -.027)
				if scene=="alpine":
					g.panel.stick=Vector2(.48*sin(t*1.4),-.1 if t<1.65 else .06)
				if scene=="moon":
					g.panel.stick=Vector2(-.41*sin(t*1.14),-.13 if t<1.3 else .04)
			elif j>42:g.panel.touches[3]="gun"
			var start=Time.get_ticks_usec()
			for n in 2:g._physics_process(1./60.)
			if bench or movie or j in [14,37,78,109,155]:
				await frame(1 if movie or bench else 3)
				if j>12:timings.append((Time.get_ticks_usec()-start)/1000.)
				draws=maxi(draws,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
				primitives=maxi(primitives,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
				if movie:snap("f%04d"%zero)
				if not bench and j in [14,37,78,109,155]:snap("%s-%03d"%[scene,j])
			zero+=1
		timings.sort()
		var info={"scene":scene,"draws":draws,"primitives":primitives,"p50_ms":timings[timings.size()/2],"p95_ms":timings[floori(timings.size()*.95)],"position":str(g.jet.position),"kills":g.battle.kills,"grid":str(g.landscape.size),"raster":str(g.scene_pixels.size)}
		results.append(info)
		print("RENDER ",info)
	var file=FileAccess.open(target.path_join("bench.json" if bench else ("combat.json" if combat_only else "capture.json")),FileAccess.WRITE)
	file.store_string(JSON.stringify(results,"  "))
	file.close()
	canvas.queue_free()
	await frame(3)
	quit()
