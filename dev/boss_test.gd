extends SceneTree

# V1.3 campaign regression.  This suite uses a dedicated profile and drives the
# live sortie controller only far enough to reach the boss hand-off points.
var app
var campaign
var battle
var issues=[]
var profile=ProjectSettings.globalize_path("res://../artifacts/v182/boss-test.cfg")

func _initialize():
	call_deferred("run")

func check(ok,label):
	if ok:
		print("PASS ",label)
	else:
		print("FAIL ",label)
		issues.append(label)

func tick(frames=1):
	for frame in frames:
		if app.state=="fly":app._physics_process(1./60.)

func leave():
	if is_instance_valid(app):app.queue_free()
	for frame in 4:await process_frame

func create():
	app=load("res://flight.tscn").instantiate()
	app.profile_path=profile
	root.add_child(app)
	app.set_physics_process(false)
	campaign=app.campaign
	battle=app.battle

func destroy_contacts():
	while not battle.foes.is_empty():
		var target=battle.foes.front()
		battle.take_hit(target,99999.,target.pos,"missile")

func wait_for_next_wave():
	for frame in 240:
		if battle.waiting<=0. and not battle.foes.is_empty():return true
		tick()
	return false

func reach_boss(stage_id:int):
	if app.state!="start":app.action("home")
	campaign.stage=stage_id
	app.action("combat")
	for prior_wave in battle.waves-1:
		destroy_contacts()
		if not wait_for_next_wave():return false
	return not battle.boss.is_empty()

func make_v12_finisher_profile():
	DirAccess.make_dir_recursive_absolute(profile.get_base_dir())
	if FileAccess.file_exists(profile):DirAccess.remove_absolute(profile)
	var cfg=ConfigFile.new()
	for i in 5:
		cfg.set_value("campaign","stars%d"%i,3)
		cfg.set_value("campaign","time%d"%i,6.5+float(i))
	cfg.set_value("campaign","survival",47)
	cfg.set_value("pilot","skin",3)
	cfg.set_value("pilot","difficulty",0)
	# These were the V1.2 per-mode route records.  They must remain distinct
	# from the older campaign time fields after the V1.3 chapter migration.
	cfg.set_value("waves","mode0_time0",21.25)
	cfg.set_value("waves","mode0_time4",18.75)
	check(cfg.save(profile)==OK,"dedicated boss regression profile written")

func check_formations():
	var data=load("res://combat/campaign.gd").new()
	for tier in 4:
		data.difficulty=tier
		var seen=[]
		for stage_id in data.ENDLESS:
			var flights=data.formation(stage_id)
			var boss_stage=data.is_boss_stage(stage_id)
			var boss_flight=data.BOSSES[data.chapter_index(stage_id)].flight if boss_stage else ""
			var instances=0
			for flight in flights:
				if flight in ["raven","crown"]:instances+=1
			check((flights.back()==boss_flight and instances==1) if boss_stage else instances==0,"tier %d stage %d has exactly its chapter-end boss"%[tier+1,stage_id+1])
			if boss_stage:seen.append(boss_flight)
		check(seen==["raven","crown"],"tier %d keeps Raven then Crown as unique boss flights"%(tier+1))

func test_boss_phase_and_retry(stage_id:int):
	check(reach_boss(stage_id),"stage %d reaches its boss wave"%(stage_id+1))
	var name=campaign.boss_name(stage_id)
	var boss=battle.boss
	if stage_id==campaign.ESCORT:
		check(battle.escort.is_empty() and app.state=="fly","escort safely exits before the Raven boss phase")
	var full_hp=float(boss.hp)
	check(boss.phase==1 and boss.role=="ace" and full_hp==boss.maxhp,"%s enters with a full phase-one boss"%name)
	battle.take_hit(boss,full_hp*.5+1.,boss.pos,"gun")
	check(boss.phase==2 and boss.hp<full_hp*.5 and not battle.boss.is_empty(),"%s enters phase two after crossing half HP"%name)
	battle.take_hit(boss,99999.,boss.pos,"missile")
	check(battle.boss.is_empty(),"%s removal clears active boss state"%name)
	app.action("restart")
	check(app.state=="fly" and battle.wave==1 and battle.boss.is_empty() and battle.foes.size()>0,"%s retry clears phase, target and boss state"%name)

func run():
	make_v12_finisher_profile()
	create()
	check_formations()
	check(campaign.medals.slice(0,4)==[3,3,3,3] and campaign.medals[4]==0 and campaign.medals[5]==3,"V1.2 five-mission medals migrate around the new fifth mission")
	check(campaign.completed==4 and campaign.available(campaign.ENDLESS) and campaign.paint==3 and campaign.personal==47,"legacy finale keeps endless access, livery and survival record")
	check(campaign.legacy_times[0]==6.5 and campaign.legacy_times[5]==10.5 and campaign.records[0]==21.25 and campaign.records[5]==0.,"legacy course times remain separate from migrated route records")

	# The former Eclipse finisher now needs only Nightfall.  Completing it fills
	# the ordered gap and should immediately count all six campaign missions.
	campaign.stage=4
	campaign.grade({"ended":"won","elapsed":59.5,"hull":60,"kills":0})
	check(campaign.completed==campaign.ENDLESS and campaign.total_stars()==18,"completing new mission five counts all six missions")
	app.save_choices()
	await leave()
	create()
	check(campaign.completed==campaign.ENDLESS and campaign.total_stars()==18 and campaign.paint==3 and campaign.personal==47,"six-mission progress, livery and endless record persist")
	check(campaign.legacy_times[0]==6.5 and campaign.legacy_times[5]==10.5 and campaign.records[4]==59.5,"legacy times and new fifth-mission record persist separately")

	for stage_id in [2,5]:
		test_boss_phase_and_retry(stage_id)

	if app.state!="start":app.action("home")
	campaign.stage=campaign.ENDLESS
	app.action("combat")
	destroy_contacts()
	wait_for_next_wave()
	destroy_contacts()
	wait_for_next_wave()
	var survival_ace=false
	for foe in battle.foes:
		if foe.role=="ace":survival_ace=true
	check(battle.survival and survival_ace and battle.boss.is_empty(),"endless ace waves do not inherit campaign boss state")
	await leave()
	quit(0 if issues.is_empty() else 1)
