extends SceneTree

# V0.2 combat acceptance.  Most scenarios enter through the same touch targets
# the player uses.  A few set up a safe, centred bandit so that the checks do
# not depend on a particular island, frame rate or enemy opening manoeuvre.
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

func touch(id,p,pressed):
	var event=InputEventScreenTouch.new()
	event.index=id
	event.position=p
	event.pressed=pressed
	ui._input(event)

func tap(p):
	touch(0,p,true)
	touch(0,p,false)

func drag_stick(to):
	touch(0,ui.origin,true)
	var motion=InputEventScreenDrag.new()
	motion.index=0
	motion.position=to
	ui._input(motion)

func tick(frames):
	for i in frames:
		if app.state=="fly":app._physics_process(1./60.)

func foe_at(index:int)->Dictionary:
	return app.battle.foes[index]

func pose_foe(e:Dictionary,offset:Vector3):
	# Point the bandit across the player's bow and keep it over open water.  The
	# game still evaluates its own lock cone, bullets, homing and hit radius.
	e.pos=app.jet.position+offset
	e.yaw=0.
	e.roll=0.
	e.climb=0.
	e.extend=9.
	e.evade=0.
	e.speed=1.
	e.bearing=0.
	e.basis=Basis.IDENTITY
	e.vel=Vector3.ZERO
	e.reload=99.
	e.firing=0

func arrange_primary(range_m=420.):
	if app.battle.foes.size()<3:return {}
	var nose=-app.jet.basis.z
	var side=app.jet.basis.x
	var e=foe_at(0)
	pose_foe(e,nose*range_m+Vector3.UP*24.)
	pose_foe(foe_at(1),-nose*1550.+side*850.+Vector3.UP*180.)
	pose_foe(foe_at(2),-nose*1820.-side*850.+Vector3.UP*240.)
	app.battle.selected={}
	app.battle.lock=0.
	app.battle.choose(0.)
	return e

func acquire_lock(limit=150):
	for i in limit:
		tick(1)
		if app.battle.lock>=1.:return true
	return false

func run():
	app=load("res://flight.tscn").instantiate()
	app.profile_path=ProjectSettings.globalize_path("res://../artifacts/v172/test-combat.cfg")
	if FileAccess.file_exists(app.profile_path):DirAccess.remove_absolute(ProjectSettings.globalize_path(app.profile_path))
	root.add_child(app)
	app.set_physics_process(false)
	ui=app.panel
	app.campaign.difficulty=2 # Retain V1.0 manual pursuit and strict cone for legacy tests.
	app.safe=true
	app.muted=true
	check(app.state=="start" and not app.combat and app.battle.foes.is_empty(),"title opens before a sortie")

	# Title's main action starts a combat sortie through the live UI hit target.
	tap(ui.play_area().get_center())
	check(app.state=="fly" and app.combat and app.battle.foes.size()==3,"combat action spawns three bandits")
	check(not app.battle.selected.is_empty() and app.battle.ammo==4 and app.battle.hull==100,"sortie starts with selected contact, missiles and hull")

	var primary=arrange_primary()
	check(not primary.is_empty() and app.battle.selected==primary and app.battle.lock==0.,"lock begins only inside the acquisition cone")
	check(acquire_lock(),"steady contact reaches missile lock")
	# A target outside the nose cone drops lock immediately rather than carrying it
	# through a turn.
	primary.pos=app.jet.position+app.jet.basis.x*650.+Vector3.UP*32.
	app.battle.choose(0.)
	check(app.battle.lock==0.,"lock drops outside the tracking cone")
	tap(ui.pos("missile"))
	check(app.battle.ammo==4 and app.battle.missiles.is_empty(),"unlocked launch rejected without consuming ammo")
	primary.pos=app.jet.position+Vector3.FORWARD*1700.
	app.battle.choose(1.5)
	check(app.battle.lock==0.,"lock cannot form outside 1650m")
	check(not app.battle.clear_view(Vector3(0.,120.,500.),Vector3(0.,-150.,0.)),"terrain or water occludes a target")

	primary=arrange_primary(350.)
	check(acquire_lock(),"lock reacquires on a centred close target")
	var old_ammo=app.battle.ammo
	tap(ui.pos("missile"))
	check(app.battle.ammo==old_ammo-1 and app.battle.reload>0. and app.battle.missiles.size()==1,"locked missile consumes one round and starts reload")
	tap(ui.pos("missile"))
	check(app.battle.missiles.size()==1 and app.battle.ammo==3,"cooldown rejects repeated launches")
	var started_missile=app.battle.missiles[0]
	for i in 420:
		tick(1)
		if app.battle.kills>0:break
	check(app.battle.kills>0 and app.battle.missiles.is_empty(),"homing missile tracks and destroys its intended bandit")
	check(app.battle.rockets_used==1 and app.battle.reload>0. and started_missile.target==primary.id,"missile retains target identity and cooling state")

	# Refresh a predictable second bandit and use the actual held gun touch.
	if app.battle.foes.size()>0:
		var gun_target=app.battle.foes[0]
		pose_foe(gun_target,-app.jet.basis.z*280.+Vector3.UP*18.)
		gun_target.hp=27.
		app.battle.selected={}
		app.battle.choose(0.)
		touch(1,ui.pos("gun"),true)
		for i in 260:
			tick(1)
			if app.battle.gun_kills>0:break
		touch(1,ui.pos("gun"),false)
		check(app.battle.gun_rounds>0 and app.battle.hits>0 and app.battle.gun_kills>0,"held cannon fires, hits and can destroy a bandit")
	else:
		check(false,"gun bandit remains after missile target")

	# Heat is intentionally tested after releasing the trigger so the normal
	# cooling path, and its lockout threshold, are both exercised.
	app.battle.heat=.985
	app.battle.gun_wait=-.01
	touch(2,ui.pos("gun"),true)
	tick(3)
	touch(2,ui.pos("gun"),false)
	check(app.battle.jam and app.battle.heat>.9,"cannon overheats under sustained fire")
	for i in 210:
		tick(1)
		if not app.battle.jam:break
	check(not app.battle.jam and app.battle.heat<.12,"cannon cools and returns from overheat")

	# Pursuit is a UI action.  A player stick drag must take over on the next tick.
	if not app.battle.foes.is_empty():
		arrange_primary(570.)
		tap(ui.pos("follow"))
		check(app.battle.tracking,"pursuit assist engages from the combat control")
		drag_stick(ui.origin+Vector2(62.,-18.))
		tick(1)
		check(not app.battle.tracking,"manual stick input cancels pursuit assist")
		touch(0,ui.origin,false)
	else:
		check(false,"pursuit has a surviving contact")

	# White-box placement supplies a hostile round.  Collision, hull deduction and
	# evasive roll decision remain the sortie's real update code.
	app.battle.shots.append({"pos":app.jet.position-app.jet.basis.z*6.,"vel":-app.jet.basis.z*465.,"age":0.,"hostile":true})
	var hull_before=app.battle.hull
	tick(2)
	check(app.battle.hull<hull_before and app.battle.hurt>0.,"enemy shot damages the player when not rolling")
	app.battle.shots.append({"pos":app.jet.position-app.jet.basis.z*6.,"vel":-app.jet.basis.z*465.,"age":0.,"hostile":true})
	app.stunt=.72
	var hull_rolling=app.battle.hull
	tick(2)
	check(app.battle.hull==hull_rolling,"active roll evades an otherwise colliding hostile shot")
	app.stunt=0.

	# Pausing through the HUD freezes the flight controller and releases gun input.
	tap(ui.pos("pause"))
	var frozen=app.jet.position
	var combat_time=app.battle.time
	tick(45)
	check(app.state=="pause" and app.jet.position==frozen and app.battle.time==combat_time and ui.touches.is_empty(),"pause freezes combat and releases controls")
	tap(Vector2(ui.column+100,ui.H*.5+153))
	check(app.state=="fly","pause resume returns to the same sortie")

	# Finish the remaining contacts with the live damage routine.  The final delay
	# and debrief transition are part of tick, rather than forced by the test.
	var flights=app.battle.waves
	for flight in flights:
		while not app.battle.foes.is_empty():
			var remaining=app.battle.foes[0]
			app.battle.take_hit(remaining,400.,remaining.pos,"missile")
		if flight+1<flights:
			check(app.battle.waiting>0. and app.state=="fly","reinforcements before victory")
			app.battle.fire_gun()
			check(app.battle.shots.is_empty(),"no frozen shot between waves")
		for i in 180:
			tick(1)
			if app.state=="won" or not app.battle.foes.is_empty():break
	check(app.state=="won" and app.battle.kills==app.campaign.count_for(0),"clearing every flight reaches the victory debrief")
	tap(Vector2(ui.column,ui.H*.5+231))
	check(app.state=="fly" and app.combat and app.battle.kills==0 and app.battle.foes.size()==3,"victory restart resets a fresh sortie")

	app.battle.hull=5
	app.battle.shots.append({"pos":app.jet.position-app.jet.basis.z*6.,"vel":-app.jet.basis.z*465.,"age":0.,"hostile":true})
	tick(2)
	check(app.state=="lost" and app.battle.hull==0,"fatal hit opens the defeat debrief")
	tap(Vector2(ui.column+150,ui.H*.5+153))
	check(app.state=="fly" and app.battle.hull==100 and app.battle.ammo==4 and not app.battle.tracking,"retry after loss replenishes weapons and hull")
	# Home and the secondary title action must leave no combat objects in free flight.
	app.action("home")
	check(app.state=="start" and not app.combat and app.battle.foes.is_empty() and app.battle.missiles.is_empty() and app.battle.shots.is_empty(),"returning home clears sortie data")
	tap(ui.free_area().get_center())
	check(app.state=="fly" and not app.combat and app.battle.foes.is_empty() and app.battle.missiles.is_empty() and app.battle.lock==0.,"free flight starts without combat residue")

	app.queue_free()
	for frame in 6:await process_frame
	quit(0 if failures.is_empty() else 1)
