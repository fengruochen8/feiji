extends SceneTree

# V1.4 workshop regression.  This suite deliberately owns one profile only.
# It covers persistent economy and live sortie snapshots.  The UI flow itself
# is exercised separately because a purchase button must also test its layout.
const PROFILE="res://../artifacts/v180/upgrade-test.cfg"
const Upgrade=preload("res://combat/upgrades.gd")
var app
var campaign
var battle
var issues=[]
var path=""

func _initialize():
	path=ProjectSettings.globalize_path(PROFILE)
	call_deferred("run")

func check(ok:bool,label:String):
	if ok:print("PASS ",label)
	else:
		print("FAIL ",label)
		issues.append(label)

func reset_profile():
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if FileAccess.file_exists(path):DirAccess.remove_absolute(path)

func write_profile(configure:Callable):
	reset_profile()
	var cfg=ConfigFile.new()
	configure.call(cfg)
	check(cfg.save(path)==OK,"upgrade test profile written")

func create():
	app=load("res://flight.tscn").instantiate()
	app.profile_path=path
	root.add_child(app)
	app.set_physics_process(false)
	campaign=app.campaign
	battle=app.battle

func leave():
	if is_instance_valid(app):app.queue_free()
	for frame in 4:await process_frame

func tick(frames:int=1):
	for frame in frames:
		if app.state=="fly":app._physics_process(1./60.)

func restart_sortie(stage_id:int=0,mode:int=0):
	if app.state!="start":app.action("home")
	campaign.stage=stage_id
	campaign.difficulty=mode
	app.action("combat")

func test_legacy_grant_once():
	write_profile(func(cfg):
		cfg.set_value("campaign","stars0",3)
		cfg.set_value("campaign","stars1",2)
		cfg.set_value("campaign","stars2",1)
		cfg.set_value("campaign","stars4",3)
	)
	create()
	var expected=Upgrade.INITIAL+(3+2+1+3)*Upgrade.STAR_BONUS+4*Upgrade.FIRST_CLEAR+2*Upgrade.BOSS_BONUS
	check(campaign.gear.points==expected,"legacy medals receive one deterministic workshop grant")
	check(campaign.gear.levels==[1,1,1,1,1,1],"legacy grant starts every part at rank one")
	app.save_choices()
	await leave()
	create()
	check(campaign.gear.points==expected,"saved legacy grant is not issued twice after reload")
	await leave()

func test_store_guards():
	var gear=Upgrade.new()
	gear.points=gear.price(Upgrade.Part.GUN)-1
	check(not gear.buy(Upgrade.Part.GUN) and gear.levels[Upgrade.Part.GUN]==1,"insufficient points cannot change a part")
	check(not gear.buy(-1) and not gear.buy(gear.levels.size()),"invalid part indexes cannot purchase")
	gear.points=99999
	var spent=gear.price(Upgrade.Part.GUN)
	check(gear.buy(Upgrade.Part.GUN) and gear.levels[Upgrade.Part.GUN]==2 and gear.points==99999-spent,"purchase consumes the displayed next-rank price")
	for n in 8:gear.buy(Upgrade.Part.GUN)
	check(gear.levels[Upgrade.Part.GUN]==Upgrade.MAX_LEVEL and gear.price(Upgrade.Part.GUN)==0 and not gear.buy(Upgrade.Part.GUN),"max-level part has no further purchase")
	check(gear.deposit(-50)==0 and gear.points>=0,"negative deposits cannot drain points")

func test_purchase_api_and_save_rollback():
	write_profile(func(cfg):
		cfg.set_value("upgrades","points",500)
	)
	create()
	check(app.has_method("buy_part"),"game exposes the workshop purchase API")
	var before=campaign.gear.points
	check(not app.buy_part(Upgrade.Part.GUN),"purchases require the workshop")
	app.action("workshop")
	check(app.buy_part(Upgrade.Part.GUN),"purchase API succeeds in the workshop")
	check(campaign.gear.levels[Upgrade.Part.GUN]==2 and campaign.gear.points==before-Upgrade.PRICES[0],"purchase API updates the in-memory fitting and balance")
	await leave()
	create()
	check(campaign.gear.levels[Upgrade.Part.GUN]==2 and campaign.gear.points==before-Upgrade.PRICES[0],"purchase API persists a successful transaction")
	# A ConfigFile cannot be written onto a directory. The API must restore both
	# values and report false when persistence fails.
	var stable_points=campaign.gear.points
	var stable_level=campaign.gear.levels[Upgrade.Part.MISSILE]
	app.action("workshop")
	app.profile_path=path.get_base_dir()
	check(not app.buy_part(Upgrade.Part.MISSILE),"failed profile save rejects a workshop transaction")
	check(campaign.gear.points==stable_points and campaign.gear.levels[Upgrade.Part.MISSILE]==stable_level,"failed profile save rolls back balance and level")
	app.profile_path=path
	await leave()

func test_campaign_economy():
	write_profile(func(cfg):pass)
	create()
	var gear=campaign.gear
	var start=gear.points
	for mode in 4:
		campaign.stage=[0,1,3,4][mode]
		campaign.difficulty=mode
		var before=gear.points
		campaign.grade({"ended":"won","elapsed":1.,"hull":100,"kills":99})
		var expected=60+20*mode+Upgrade.STAR_BONUS*3+Upgrade.FIRST_CLEAR
		check(gear.points-before==expected,"tier %d victory has one rank reward"%(mode+1))
		before=gear.points
		campaign.grade({"ended":"won","elapsed":1.,"hull":100,"kills":99})
		check(gear.points-before==expected-Upgrade.FIRST_CLEAR,"tier %d replay omits first-clear reward"%(mode+1))
		before=gear.points
		campaign.grade({"ended":"lost","kills":4,"hull":0,"elapsed":9.})
		check(gear.points-before==4*Upgrade.SALVAGE,"tier %d defeat grants only salvage"%(mode+1))
	# A boss reward adds to the ordinary clear reward exactly once.
	campaign.stage=5
	campaign.difficulty=0
	var boss_before=gear.points
	campaign.grade({"ended":"won","elapsed":1.,"hull":100,"kills":0})
	check(gear.points-boss_before==60+Upgrade.STAR_BONUS*3+Upgrade.FIRST_CLEAR+Upgrade.BOSS_BONUS,"boss clear includes the one boss reward")
	# Endless pays per kill in sortie, then grade must not duplicate it.
	campaign.stage=campaign.ENDLESS
	var endless_before=gear.points
	campaign.grade({"ended":"lost","kills":8,"hull":0,"elapsed":9.})
	check(gear.points==endless_before,"endless debrief cannot award a duplicate campaign reward")
	check(gear.points>=start,"campaign rewards never reduce workshop points")
	await leave()

func test_sortie_snapshot_and_stats():
	write_profile(func(cfg):
		cfg.set_value("upgrades","points",99999)
		for key in Upgrade.KEYS:cfg.set_value("upgrades",key,1)
	)
	create()
	restart_sortie(0,0)
	check(battle.equipment.hull==100 and battle.equipment.gun==9. and battle.equipment.missile==100.,"rank-one sortie reads baseline combat values")
	# Change the persistent fitting during flight. The current battle remains a
	# snapshot; restart picks the new build up for the next sortie only.
	for i in Upgrade.KEYS.size():campaign.gear.levels[i]=Upgrade.MAX_LEVEL
	check(battle.equipment.hull==100 and battle.equipment.gun==9.,"mid-sortie refit does not mutate active combat values")
	app.action("restart")
	check(battle.equipment.hull==140 and battle.equipment.gun==11. and battle.equipment.missile==120.,"next sortie applies armour and weapon ranks")
	check(is_equal_approx(battle.equipment.reload,2.25) and is_equal_approx(battle.equipment.heat,.76),"next sortie applies missile cooldown and cooling ranks")
	# Wave servicing uses the upgraded hull cap plus the repair rank.
	battle.hull=100
	battle.prepare_wave()
	check(battle.hull==110 and battle.hull<=battle.equipment.hull,"relaxed wave restores 6 base plus 4 repair")
	# Direct projectile updates use the equipped gun and missile values.
	var target=battle.foes.front()
	var gun_hp=float(target.hp)
	battle.shots.append({"pos":target.pos-Vector3(0.,0.,10.),"vel":Vector3(0.,0.,800.),"age":0.,"hostile":false})
	battle.update_bullets(1./60.)
	check(is_equal_approx(gun_hp-target.hp,battle.equipment.gun),"gun projectile applies upgraded gun damage")
	# Use a target with enough health to observe all 120 damage.
	target.maxhp=400.
	target.hp=target.maxhp
	battle.missiles.append({"pos":target.pos-Vector3(0.,0.,2.),"vel":Vector3(0.,0.,200.),"age":.2,"target":target.id,"trail":[]})
	battle.update_rockets(1./60.)
	check(is_equal_approx(target.maxhp-target.hp,battle.equipment.missile),"missile impact applies upgraded missile damage")
	# The public firing path exposes the upgraded cooldown too.
	battle.selected=target
	battle.lock=1.
	battle.ammo=1
	battle.reload=0.
	battle.fire_missile()
	check(is_equal_approx(battle.reload,2.25),"missile launch starts upgraded reload duration")
	# Make boost input active for one simulation window. The flight controller
	# consumes the engine cap and acceleration from the sortie snapshot.
	battle.tracking=false
	app.panel.touches[99]="boost"
	app.speed=155.
	tick(30)
	check(is_equal_approx(app.speed,190.),"upgraded engine adds 35 m/s in the first half second")
	tick(240)
	check(absf(app.speed-316.)<.25,"boost reaches the upgraded level-flight speed")
	app.panel.touches.erase(99)
	await leave()

func test_escort_is_independent():
	write_profile(func(cfg):
		cfg.set_value("upgrades","points",99999)
		cfg.set_value("upgrades","armor",5)
		cfg.set_value("upgrades","repair",5)
	)
	create()
	restart_sortie(campaign.ESCORT,0)
	check(battle.hull==140 and battle.escort.hp==100,"armour raises only player hull at escort launch")
	battle.hurt_player(17)
	check(battle.hull==123 and battle.escort.hp==100,"player armour and damage never modify escort health")
	# A normal next wave may repair the player, but keeps the transport's model
	# separate from the player repair fitting.
	battle.hull=100
	battle.prepare_wave()
	check(battle.hull==110 and battle.escort.hp==100,"repair module leaves escort health independent")
	await leave()

func run():
	await test_legacy_grant_once()
	test_store_guards()
	await test_purchase_api_and_save_rollback()
	await test_campaign_economy()
	await test_sortie_snapshot_and_stats()
	await test_escort_is_independent()
	await create_timer(.25).timeout
	quit(0 if issues.is_empty() else 1)
