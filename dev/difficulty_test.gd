extends SceneTree

# V1.1 difficulty acceptance. The original tuning is available as Hard.
const PROFILE="res://../artifacts/v180/difficulty-test.cfg"
const NAMES=["轻松","简单","困难","现实"]
var failures=[]

func _initialize(): call_deferred("run")
func check(ok:bool,label:String):
	if ok: print("PASS ",label)
	else:
		print("FAIL ",label)
		failures.append(label)
func create():
	var app=load("res://flight.tscn").instantiate()
	app.profile_path=ProjectSettings.globalize_path(PROFILE)
	root.add_child(app)
	app.set_physics_process(false)
	app.safe=true
	app.muted=true
	return app
func destroy(app):
	app.queue_free()
	for frame in 4: await process_frame
func touch(app,id:int,position:Vector2,pressed:bool):
	var event=InputEventScreenTouch.new()
	event.index=id
	event.position=position
	event.pressed=pressed
	app.panel._input(event)
func tap(app,position:Vector2):
	touch(app,0,position,true)
	touch(app,0,position,false)
func tick(app,frames:int,hold_gun=false)->Dictionary:
	var out={"window":0,"lock":0,"kills":0,"time":0.,"target_changes":0}
	var prior_id=-1
	if hold_gun:touch(app,1,app.panel.pos("gun"),true)
	for frame in frames:
		if app.state!="fly":break
		app._physics_process(1./60.)
		if app.battle.can_hit:out.window+=1
		if app.battle.lock>=1.:out.lock+=1
		var current_id=app.battle.selected.get("id",-1)
		if prior_id>=0 and current_id>=0 and current_id!=prior_id:out.target_changes+=1
		prior_id=current_id
	if hold_gun:touch(app,1,app.panel.pos("gun"),false)
	out.kills=app.battle.kills
	out.time=app.battle.time
	return out
func open_first_sortie(app,level:int):
	app.campaign.stage=0
	app.campaign.difficulty=level
	app.action("combat")

func run():
	var config=ConfigFile.new()
	config.set_value("pilot","muted",true)
	config.save(ProjectSettings.globalize_path(PROFILE))

	# V1.1 reference: difficult uses the original V1.0 combat parameters. A
	# separate Android before/after capture supplies the literal V1.0 baseline.
	var baseline=create()
	baseline.campaign.difficulty=2
	baseline.action("combat")
	var old=tick(baseline,600,true)
	print("REFERENCE hard_gun_only seconds %.2f window_frames %d lock_frames %d kills %d tracking %s" % [old.time,old.window,old.lock,old.kills,str(baseline.battle.tracking)])
	await destroy(baseline)

	var defaults=create()
	check(defaults.campaign.difficulty==0,"new pilot defaults to 轻松")
	for level in 4:
		defaults.campaign.difficulty=level
		defaults.save_choices()
		await destroy(defaults)
		defaults=create()
		check(defaults.campaign.difficulty==level,"difficulty %s persists"%NAMES[level])
	await destroy(defaults)

	var samples=[]
	for level in 4:
		var app=create()
		open_first_sortie(app,level)
		var auto=app.battle.tracking
		var guns=tick(app,600,true)
		samples.append({"auto":auto,"guns":guns,"rules":app.battle.rules})
		print("DIFFICULTY %s gun_only seconds %.2f window_frames %d lock_frames %d kills %d auto %s" % [NAMES[level],guns.time,guns.window,guns.lock,guns.kills,str(auto)])
		check(app.state in ["fly","won","lost"],"%s opening remains playable"%NAMES[level])
		await destroy(app)
	check(samples[0].auto and samples[1].auto,"轻松和简单默认启用新手追击")
	check(not samples[2].auto and not samples[3].auto,"困难和现实默认等待手动追击")
	check(samples[0].rules.lock_time<=samples[2].rules.lock_time and samples[1].rules.lock_time<=samples[3].rules.lock_time,"新手锁定时间不长于进阶档")
	check(samples[0].rules.lock_cos<=samples[2].rules.lock_cos and samples[1].rules.lock_cos<=samples[3].rules.lock_cos,"新手锁定锥体不小于进阶档")
	check(samples[0].rules.aim_cos<=samples[2].rules.aim_cos and samples[1].rules.aim_cos<=samples[3].rules.aim_cos,"新手机炮锥体不小于进阶档")
	# Window duration also reflects kill speed. A strict raw-frame comparison
	# would penalize a tier for dispatching its first contact earlier, so assert
	# the player-facing guarantee directly against the fully manual tier.
	check(samples[0].guns.window>0 and samples[1].guns.window>0,"新手档首关会进入机炮有效射程")
	check(samples[0].guns.window>samples[3].guns.window and samples[1].guns.window>samples[3].guns.window,"新手档的机炮窗口优于现实")
	check(samples[0].guns.kills>=3 and samples[0].guns.kills>samples[2].guns.kills,"轻松首关只按机炮10秒至少完成第一波")

	# With no fire input, assistance should retain a target. This avoids counting
	# the short post-kill gap in the gun-only sample as a loss of capture.
	var retained=[]
	for level in 4:
		var app=create()
		open_first_sortie(app,level)
		var idle=tick(app,600,false)
		retained.append(idle)
		print("DIFFICULTY %s no_fire seconds %.2f target_changes %d window_frames %d lock_frames %d" % [NAMES[level],idle.time,idle.target_changes,idle.window,idle.lock])
		await destroy(app)
	check(retained[0].target_changes==0 and retained[1].target_changes==0 and retained[0].window>retained[2].window,"新手档不开火时更稳定地保留首要目标")

	var manual=create()
	open_first_sortie(manual,0)
	check(manual.battle.tracking,"轻松开局追击已接管")
	tap(manual,manual.panel.pos("follow"))
	check(not manual.battle.tracking,"追击按钮可关闭新手辅助")
	tap(manual,manual.panel.pos("follow"))
	touch(manual,0,manual.panel.origin,true)
	var drag=InputEventScreenDrag.new()
	drag.index=0
	drag.position=manual.panel.origin+Vector2(54.,-18.)
	manual.panel._input(drag)
	tick(manual,1)
	check(not manual.battle.tracking,"摇杆仍可接管新手辅助")
	touch(manual,0,manual.panel.origin,false)
	await destroy(manual)

	var progress=create()
	progress.campaign.completed=3
	progress.campaign.medals=[3,2,1,0,0,0]
	progress.campaign.difficulty=3
	progress.campaign.records=[31.,52.,70.,0.,0.,0.]
	progress.save_choices()
	await destroy(progress)
	progress=create()
	progress.campaign.stage=3
	progress.action("combat")
	check(progress.campaign.difficulty==3 and progress.campaign.completed==3 and progress.campaign.medals[0]==3 and progress.campaign.records[1]==52.,"现实难度保留战役进度")
	check(progress.battle.stage==3 and progress.battle.foes.size()>0,"后续关卡读取所选难度")
	await destroy(progress)
	var controls=create()
	verify_controls(controls)
	await destroy(controls)
	quit(0 if failures.is_empty() else 1)

func verify_controls(app):
	var panel=app.panel
	var c=app.campaign
	var b=app.battle
	tap(app,panel.difficulty_rect().get_center())
	check(panel.menu=="difficulty","home opens difficulty list")
	tap(app,panel.item_rect(1).get_center())
	check(c.difficulty==1 and panel.menu=="","simple selection closes menu")
	tap(app,panel.top_action(0).get_center())
	tap(app,panel.item_rect(1).get_center())
	tap(app,panel.difficulty_rect().get_center())
	tap(app,panel.item_rect(0).get_center())
	check(c.difficulty==0 and panel.menu=="map" and panel.preview==1,"map selection retained when changing level")
	tap(app,panel.item_rect(0).get_center())
	tap(app,panel.confirm_rect().get_center())
	check(app.state=="fly" and b.rules.level==0 and b.tracking,"selected difficulty applied on launch")
	tick(app,13)
	var target=b.foes[1]
	tap(app,panel.screen_uv(target.pos))
	check(b.selected==target and b.tracking and b.lock==0.,"tap another visible plane to follow and reset lock")
	var nose=-app.jet.basis.z
	var right=app.jet.basis.x
	var start=app.jet.position
	target.pos=start+nose*500.+Vector3.UP*60.
	b.choose(.25)
	var old=b.lock
	target.pos=start+nose*400.+right*320.+Vector3.UP*55.
	b.choose(.2)
	check(old>0. and b.lock==old,"small excursion preserves progress in relaxed")
	b.choose(.50)
	check(b.lock==0.,"extended excursion loses progress")
	target.pos=start+nose*500.+Vector3.UP*60.
	b.choose(.65)
	target.pos=start+nose*120.+Vector3.DOWN*400.
	b.choose(.01)
	check(b.lock==0.,"terrain still breaks lock")
	b.hurt_player(100)
	tick(app,1)
	check(app.state=="lost","failure debrief displayed")
	tap(app,Vector2(panel.column,panel.H*.5+229))
	check(panel.menu=="difficulty","retry offers difficulty list")
	tap(app,panel.item_rect(3).get_center())
	check(app.state=="fly" and b.stage==0 and b.rules.manual and b.hull==100 and not b.tracking,"realistic retry retains mission")
	app.action("follow")
	check(not b.tracking,"realistic requires manual control")
	app.action("home")
	tap(app,panel.top_action(2).get_center())
	tap(app,panel.difficulty_rect().get_center())
	tap(app,panel.close_rect().get_center())
	check(panel.menu=="options" and c.difficulty==3,"cancel level change restores settings")
