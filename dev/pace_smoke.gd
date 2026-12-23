extends SceneTree

# A repeatable timing probe for the two assisted tiers.  It supplies normal
# touch input only.  It neither changes enemy state nor forces a result.
const PROFILE_PREFIX="res://../artifacts/v190/pace_smoke"
const NAMES=["轻松","简单"]
var app
var ui
var battle
var campaign

func _initialize():
	call_deferred("run")

func touch(pos:Vector2,down:bool,index=0):
	var event=InputEventScreenTouch.new()
	event.index=index
	event.position=pos
	event.pressed=down
	ui._input(event)

func tap(pos:Vector2,index=0):
	touch(pos,true,index)
	touch(pos,false,index)

func create(mode:int,stage:int):
	var cfg=ConfigFile.new()
	var path=ProjectSettings.globalize_path(PROFILE_PREFIX+"-%d-%d.cfg"%[mode,stage])
	cfg.set_value("pilot","difficulty",mode)
	cfg.set_value("pilot","muted",true)
	cfg.save(path)
	app=load("res://flight.tscn").instantiate()
	app.profile_path=path
	root.add_child(app)
	app.set_physics_process(false)
	ui=app.panel
	campaign=app.campaign
	campaign.stage=stage
	app.action("combat")
	battle=app.battle

func destroy():
	app.queue_free()
	for frame in 4: await process_frame

func step():
	app._physics_process(1.0/60.0)

func fly_paced():
	var trigger=false
	var green_since=-1.0
	var lock_since=-1.0
	var danger_since=-1.0
	for frame in 6600: # 110 seconds lets failures report instead of aborting the suite.
		if app.state!="fly":break
		if battle.can_hit:
			if green_since<0.:green_since=battle.time
		else:green_since=-1.
		if battle.lock>=1.:
			if lock_since<0.:lock_since=battle.time
		else:lock_since=-1.
		if battle.danger():
			if danger_since<0.:danger_since=battle.time
			if battle.time-danger_since>=.45 and app.stunt<=0.:
				tap(ui.pos("roll"),2)
				danger_since=-1.
		else:danger_since=-1.
		# A new player sees the green cue first and then commits to a short burst.
		var gun_ready=green_since>=0. and battle.time-green_since>=.20 and not battle.jam
		if gun_ready!=trigger:
			touch(ui.pos("gun"),gun_ready,1)
			trigger=gun_ready
		# Leave a perceptible pause after full lock before using the missile.
		if lock_since>=0. and battle.time-lock_since>=.30 and battle.reload<=0. and battle.ammo>0 and battle.missiles.is_empty():
			tap(ui.pos("missile"),2)
			lock_since=-1.
		step()
	if trigger:touch(ui.pos("gun"),false,1)

func run():
	for mode in 2:
		for stage in preload("res://combat/campaign.gd").ENDLESS:
			create(mode,stage)
			fly_paced()
			var final_time=battle.elapsed if app.state=="won" else battle.time
			print("PACE mode=%s stage=%d result=%s time=%.2f kills=%d total=%d wave=%d hull=%d escort=%d"%[NAMES[mode],stage+1,app.state,final_time,battle.kills,battle.total,battle.wave,battle.hull,battle.escort.get("hp",0)])
			await destroy()
	quit()
