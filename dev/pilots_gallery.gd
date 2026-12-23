extends "campaign_test.gd"
# Generate real menu and post-flight views from an isolated pilot profile.
const OUT="res://../artifacts/v172/"
var canvas=SubViewport.new()

func snap(label):
	ui.queue_redraw()
	for n in 4:await RenderingServer.frame_post_draw
	var img=canvas.get_texture().get_image()
	assert(img.save_png(ProjectSettings.globalize_path(OUT+label+".png"))==OK)

func press(k):
	var event=InputEventKey.new()
	event.keycode=k
	event.pressed=true
	ui._input(event)

func test():
	canvas.size=Vector2i(1280,720)
	canvas.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	canvas.own_world_3d=true
	canvas.gui_disable_input=true
	root.add_child(canvas)
	path=ProjectSettings.globalize_path(OUT+"crew-preview.cfg")
	var ini=ConfigFile.new()
	ini.set_value("pilot","muted",true)
	ini.set_value("pilot","language","zh")
	ini.save(path)
	g=load("res://flight.tscn").instantiate()
	g.profile_path=path
	canvas.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	ui=g.panel
	c=g.campaign
	b=g.battle
	g._on_host_event(["framing",1.0])
	for n in 30:step()
	await snap("home")
	tap(ui.roster.home_rect(ui).get_center())
	check(ui.menu=="pilots" and ui.preview==0,"open from the portrait chip")
	tap(ui.roster.card(ui,1).get_center())
	check(ui.preview==1 and c.pilots.active==0,"preview female without changing current selection")
	await snap("select")
	tap(ui.close_rect().get_center())
	check(ui.menu=="" and c.pilots.active==0,"back keeps original pilot")
	press(KEY_I)
	press(KEY_RIGHT)
	press(KEY_ENTER)
	check(ui.menu=="" and c.pilots.active==1 and g.saved,"keyboard select and save female pilot")
	tap(ui.play_area().get_center())
	fly(0)
	check(g.state=="won" and b.kills==14 and c.pilots.earned==190 and c.pilots.level(1)==2,"complete first mission with 190 XP and promotion")
	await snap("debrief")
	g.english=true
	await snap("debrief-en")
	g.action("home")
	g.action("pilots")
	await snap("roster-en")
	g.english=false
	await snap("roster")
	tap(ui.roster.card(ui,0).get_center())
	tap(ui.roster.confirm_rect(ui).get_center())
	check(c.pilots.active==0 and c.pilots.xp[0]==0 and c.pilots.xp[1]==190,"touch switching preserves female XP")
	check(ini.load(path)==OK and ini.get_value("pilot","xp_1")==190 and ini.get_value("pilot","active_pilot")==0,"persist switched pilot and both totals")
	g.action("combat")
	fly(1)
	check(g.state=="won" and c.pilots.xp[0]==170 and c.pilots.xp[1]==190,"independent second win")
	g.action("home")
	g.action("pilots")
	await snap("both")
	canvas.queue_free()
	await create_timer(.4).timeout
	quit(0 if issues.is_empty() else 1)
