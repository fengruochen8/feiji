extends SceneTree

const Pilots=preload("res://combat/pilots.gd")
class FailingHost:
	var canSave=true
	func writeSave(_value:String,_best:int)->bool:
		return false

var failures=[]
var path=ProjectSettings.globalize_path("res://../artifacts/v191/pilots.cfg")

func check(ok:bool,label:String):
	if ok:print("PASS ",label)
	else:
		print("FAIL ",label)
		failures.append(label)

func _initialize():
	call_deferred("run")

func run():
	var pilots=Pilots.new()
	check(pilots.level(0)==1 and pilots.progress(0)==0 and pilots.required(0)==120,"new male pilot starts at level one")
	check(pilots.level(1)==1 and pilots.active==0,"new female pilot is independent")
	pilots.begin_sortie()
	check(pilots.settle(3,false,false)==30 and pilots.xp[0]==30,"defeat keeps kill experience")
	check(pilots.settle(99,true,true)==0 and pilots.xp[0]==30,"settlement cannot duplicate")
	pilots.begin_sortie()
	check(pilots.settle(2,true,false)==70 and pilots.xp[0]==100,"victory adds mission experience")
	pilots.begin_sortie()
	check(pilots.settle(2,true,true)==120 and pilots.xp[0]==220 and pilots.level(0)==2 and pilots.progress(0)==100 and pilots.required(0)==160,"boss victory levels male pilot")
	check(pilots.select_pilot(1) and pilots.active==1 and pilots.level(1)==1,"female pilot can be selected")
	pilots.begin_sortie()
	check(pilots.settle(8,true,true)==180 and pilots.xp[1]==180 and pilots.xp[0]==220,"experience belongs to selected pilot")
	var cfg=ConfigFile.new()
	pilots.store_progress(cfg)
	check(cfg.save(path)==OK,"pilot profile saves to isolated file")
	var loaded=Pilots.new()
	check(cfg.load(path)==OK,"pilot profile reloads")
	loaded.read_progress(cfg)
	check(loaded.active==1 and loaded.xp==[220,180],"selection and both experience tracks persist")
	var old_cfg=ConfigFile.new()
	old_cfg.set_value("pilot","difficulty",2)
	var legacy=Pilots.new()
	legacy.read_progress(old_cfg)
	check(legacy.active==0 and legacy.xp==[0,0],"old profile migrates safely")
	var corrupt=ConfigFile.new()
	corrupt.set_value("pilot","active_pilot",99)
	corrupt.set_value("pilot","xp_0",-45)
	corrupt.set_value("pilot","xp_1",99999999)
	legacy.read_progress(corrupt)
	check(legacy.active==1 and legacy.xp[0]==0 and legacy.xp[1]==Pilots.MAX_XP,"invalid profile values are clamped")
	corrupt.set_value("pilot","active_pilot",[])
	corrupt.set_value("pilot","xp_0",[])
	legacy.read_progress(corrupt)
	check(legacy.active==0 and legacy.xp[0]==0,"non-numeric profile values are safe")
	legacy.active=0
	legacy.xp[0]=Pilots.MAX_XP-10
	legacy.begin_sortie()
	legacy.settle(8,true,true)
	check(legacy.xp[0]==Pilots.MAX_XP and legacy.level(0)==Pilots.MAX_LEVEL and legacy.required(0)==0 and legacy.progress(0)==0,"level twenty cap is stable")
	check(not legacy.select_pilot(-1) and not legacy.select_pilot(2),"invalid selection is rejected")
	var flight_path=ProjectSettings.globalize_path("res://../artifacts/v191/flight-pilots.cfg")
	var flight_cfg=ConfigFile.new()
	flight_cfg.set_value("pilot","muted",true)
	flight_cfg.save(flight_path)
	var game=load("res://flight.tscn").instantiate()
	game.profile_path=flight_path
	root.add_child(game)
	game.set_physics_process(false)
	game.action("combat")
	game.battle.kills=3
	game.change_mode("lost")
	check(game.campaign.pilots.xp[0]==30 and game.campaign.pilots.earned==30,"live defeat settles kills once")
	game.action("home")
	check(game.campaign.pilots.xp[0]==30,"leaving debrief cannot duplicate settlement")
	game.campaign.stage=0
	game.action("combat")
	game.battle.kills=2
	game.action("pause")
	check(game.campaign.pilots.xp[0]==30,"pausing keeps the sortie experience pending")
	game.action("resume")
	game.battle.kills=4
	game.change_mode("lost")
	check(game.campaign.pilots.xp[0]==70,"pause resume loss settles all sortie kills once")
	game.action("home")
	game.campaign.stage=2
	game.action("combat")
	game.battle.kills=4
	game.change_mode("won")
	check(game.campaign.pilots.xp[0]==210 and game.campaign.pilots.earned==140,"live boss victory adds kill and victory experience")
	game.action("home")
	game.campaign.stage=game.campaign.ENDLESS
	game.action("combat")
	game.battle.kills=5
	game.action("pause")
	game.action("resume")
	game.change_mode("lost")
	check(game.campaign.pilots.xp[0]==260,"endless pause resume loss keeps kill experience")
	game.action("home")
	game.campaign.stage=0
	game.action("combat")
	game.battle.kills=3
	game.action("pause")
	game.action("home")
	check(game.campaign.pilots.xp[0]==290,"leaving a paused combat sortie settles its kills")
	var reloaded_cfg=ConfigFile.new()
	check(reloaded_cfg.load(flight_path)==OK,"paused sortie experience profile reloads")
	var reloaded_pilots=Pilots.new()
	reloaded_pilots.read_progress(reloaded_cfg)
	check(reloaded_pilots.xp[0]==290,"paused sortie experience persists before restart")
	game.panel.menu="pilots"
	var picked=game.select_pilot(1)
	check(picked and game.campaign.pilots.active==1,"pilot selection saves through the game")
	game.hosted=true
	game.host=FailingHost.new()
	game.panel.menu="pilots"
	check(not game.select_pilot(0) and game.campaign.pilots.active==1,"failed pilot save rolls selection back")
	game.hosted=false
	game.host=null
	game.profile_path=flight_path
	game.panel.menu=""
	game.action("launch")
	game.flight_time=90.
	game.change_mode("start")
	check(game.campaign.pilots.xp[1]==0,"free flight awards no pilot experience")
	game.queue_free()
	for frame in 3:await process_frame
	quit(0 if failures.is_empty() else 1)
