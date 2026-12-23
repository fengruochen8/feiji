extends RefCounted
# Flight dynamics and hit detection share the same world and 60 Hz clock.
var stage=0
var total=3
var wave=0
var waves=1
var waiting=0.
var wave_start=0.
var escort={}
var boss={}
var flights=[]
var survival=false
var focus_id=0
var focus_time=0.
var rocket_wait=0.
var elapsed=0.
const Difficulty=preload("res://combat/difficulty.gd")
var rules=Difficulty.new(0,0)
var lock_grace=0.
var equipment={}
const GUN_SPEED=890.
const MISSILE_RANGE=1650.
var game
var foes:Array[Dictionary]=[]
var shots:Array[Dictionary]=[]
var missiles:Array[Dictionary]=[]
var bursts:Array[Dictionary]=[]
var time=0.
var selected={}
var lock=0.
var heat=0.
var jam=false
var gun_wait=0.
var firing=false
var can_hit=false
var ammo=4
var reload=0.
var hull=100
var damage_taken=0
var kills=0
var gun_kills=0
var rockets_used=0
var gun_rounds=0
var hits=0
var incoming=0.
var hurt=0.
var tracking=false
# A steering correction temporarily suspends pursuit. The follow switch is explicit.
const RETURN_DELAY=.8
const ROLL_LENGTH=.9
var resume_chase=false
var stick_idle=0.
var off_aim=0.
var hit_mark=0.
var feedback=""
var notice=0.
var finish_delay=0.
var committed=false
var serial=0
var muzzle_side=1.
var ended=""
var player_vel=Vector3.ZERO
var turn_sign=1.

func reset(owner,active:bool):
	game=owner
	time=0.
	foes.clear()
	shots.clear()
	missiles.clear()
	bursts.clear()
	selected={}
	lock=0.
	heat=0.
	jam=false
	gun_wait=0.
	firing=false
	can_hit=false
	ammo=4
	reload=0.
	equipment=game.campaign.gear.stats()
	if active:game.campaign.career.tune(equipment,game.campaign.pilots)
	damage_taken=0
	hull=equipment.hull
	kills=0
	gun_kills=0
	gun_rounds=0
	rockets_used=0
	hits=0
	incoming=0.
	hurt=0.
	tracking=false
	resume_chase=false
	stick_idle=0.
	off_aim=0.
	hit_mark=0.
	feedback=""
	notice=0.
	finish_delay=0.
	committed=false
	serial=0
	muzzle_side=1.
	turn_sign=1.
	ended=""
	player_vel=Vector3.FORWARD*game.speed
	stage=game.campaign.stage
	rules=Difficulty.new(game.campaign.difficulty,stage)
	lock_grace=0.
	tracking=active and rules.assisted
	survival=stage==game.campaign.ENDLESS
	flights=game.campaign.formation(stage)
	waves=flights.size()
	total=game.campaign.count_for(stage)
	wave=0
	waiting=0.
	rocket_wait=1.3
	focus_id=0
	focus_time=0.
	escort={}
	boss={}
	elapsed=0.
	if active:
		game.campaign.gear.earned=0
		if stage==game.campaign.ESCORT:
			escort={"pos":game.jet.position+Vector3(-130.,40.,-435.),"basis":Basis.IDENTITY,"vel":Vector3.FORWARD*87.,"hp":100,"flash":0.}
		if stage>0:ammo=5
		prepare_wave()
		choose(0.)
		print("Sortie | Scramble | stage ",stage+1," | contacts ",foes.size())

func prepare_wave():
	wave+=1
	waiting=0.
	wave_start=time
	if survival:
		contact(Vector3(4,48,-510),.094,149.,"wing")
		contact(Vector3(-342,64,-950),2.7,167.,"hunter")
		contact(Vector3(560,103,-1710),-2.54,159.,"fighter" if wave%3 else "ace")
	elif stage==0 and wave==1 and rules.level==2:
		spawn(1,Vector3(-22,6,-305),.046,129.)
		spawn(2,Vector3(232,34,-690),-.215,146.)
		spawn(3,Vector3(880,72,-2050),-2.56,148.)
	else:
		var name=flights[wave-1]
		var side=-1. if wave%2==0 else 1.
		for slot in game.campaign.FLIGHTS[name]:
			if slot[5]=="intercept":
				add_raider(slot[0])
			else:
				contact(Vector3(side*slot[0],slot[1],-slot[2]),side*slot[3],slot[4],slot[5])
		if wave==waves and game.campaign.is_boss_stage(stage):
			boss=foes.front()
			var profile=game.campaign.BOSSES[game.campaign.chapter_index(stage)]
			boss.hp=profile.hp[rules.level]
			boss.maxhp=boss.hp
			boss.phase=1
			boss.raven=stage==game.campaign.ESCORT
			announce("首领来袭   "+profile.name,1.65)
			sound("alert")
			log_event("boss %s | phase 1 | hp %d"%[profile.name,boss.hp])
	if wave>1:
		var repair=18 if survival else [6,5,4,3][rules.level]
		hull=mini(equipment.hull,hull+repair+equipment.repair)
		ammo=mini(6,ammo+2)
		reload=0.
		heat=0.
		jam=false
		rocket_wait=.92 if not boss.is_empty() else 1.3
		focus_id=0
		focus_time=0.
		choose(0.)
	log_event("wave %d/%d | contacts %d"%[wave,waves,foes.size()])

func contact(offset:Vector3,turn:float,speed:float,role:String):
	var h=game.heading
	var delta=Basis(Vector3.UP,-h)*offset
	var wp=game.jet.position+delta
	delta.y=maxf(delta.y,game.world.height_at(wp.x,wp.z)+115.-game.jet.position.y)
	spawn(kills+foes.size()+1,delta,h+turn,speed,role)

func add_raider(side:float):
	var delta=escort.pos+escort.basis*Vector3(640.*side,88.,-1240.)-game.jet.position
	var heading=atan2(escort.vel.x,-escort.vel.z)
	spawn(kills+foes.size()+1,delta,heading-2.72*side,158.,"raider")

func move_escort(dt):
	# The freighter follows a broad, banked arc above the centre islands.
	var yaw=.029*time
	escort.basis=Basis.from_euler(Vector3(0.,-yaw,-.08))
	escort.vel=-escort.basis.z*87.
	escort.pos+=escort.vel*dt
	escort.pos.y=maxf(escort.pos.y,game.world.height_at(escort.pos.x,escort.pos.z)+85.)

func swap_target():
	if foes.size()<2:
		announce("当前只有一个目标" if foes.size()==1 else "等待增援")
		return
	var idx=foes.find(selected)
	focus_contact(foes[(idx+1)%foes.size()])

func focus_contact(contact):
	if not foes.has(contact):return
	if selected!=contact:
		lock=0.
		lock_grace=0.
	selected=contact
	focus_id=selected.id
	focus_time=6.
	if rules.assisted:
		resume_chase=false
		tracking=true
		turn_sign=-1. if game.jet.basis.x.dot(selected.pos-game.jet.position)<0. else 1.
	choose(0.)
	announce("已切换目标",.7)
	log_event("target #%d"%focus_id)

func launch_threat(e):
	rocket_wait=4.5 if e.get("phase",0)==2 else (6.2 if e.role=="ace" else 8.5)
	missiles.append({"pos":e.pos,"vel":-e.basis.z*268.,"age":0.,"target":-1,"trail":[]})
	sound("alert")
	log_event("threat launched")

func evade():
	var removed=0
	for i in range(missiles.size()-1,-1,-1):
		if missiles[i].target<0:
			burst(missiles[i].pos,"miss")
			missiles.remove_at(i)
			removed+=1
	if removed:
		announce("成功闪避",1.2)
		incoming=0.
		log_event("missile evaded")
	return removed

func danger():
	for missile in missiles:
		if missile.target<0:return true
	return false

func hurt_player(damage:int):
	damage_taken+=maxi(0,damage)
	hull=maxi(0,hull-damage)
	if hurt<=0.:sound("hurt")
	hurt=.24
	if hull==0:
		ended="lost"
		log_event("aircraft lost")

func advance_threat(m,dt):
	var dp=game.jet.position-m.pos
	var goal=dp+player_vel*minf(.75,dp.length()/395.)
	var dir=m.vel.normalized()
	m.vel=dir.slerp(goal.normalized(),minf(1.,dt*1.84/maxf(.001,dir.angle_to(goal))))*minf(396.,m.vel.length()+dt*89.)
	var start=m.pos
	m.pos+=m.vel*dt
	if m.age>5. or m.pos.y<game.world.height_at(m.pos.x,m.pos.z):
		burst(m.pos,"miss")
		return true
	if approach(start,m.pos,game.jet.position).distance_squared_to(game.jet.position)<225.:
		if not roll_guard():
			hurt_player(rules.rocket_damage)
			announce("导弹命中   -%d"%rules.rocket_damage,1.1)
		return true
	return false

func spawn(id:int,offset:Vector3,yaw:float,speed:float,role:String="fighter"):
	var b=Basis.from_euler(Vector3(0.,-yaw,0.))
	foes.append({"id":id,"pos":game.jet.position+offset,"basis":b,"vel":-b.z*speed,
		"hp":320. if role=="ace" else 100.,"maxhp":320. if role=="ace" else 100.,"role":role,"entry":yaw,"flash":0.,"yaw":yaw,"roll":0.,"climb":0.,"speed":speed,
		"reload":rules.first_shot if wave<=1 or survival else minf(rules.first_shot,maxf(1.25,3.25-.58*wave)),"firing":0,"next":0.,"extend":0.,"evade":0.,"pass":0,
		"bearing":yaw,"visible":false,"dist":offset.length(),"cosine":-1.})

func announce(text:String,secs=1.15):
	feedback=text
	notice=secs

func log_event(text:String):
	print("Sortie | %.2fs | "%time+text)

func sound(key:String):
	if not game.muted:game.mix.effect(key)

func toggle_follow():
	if rules.manual:
		announce("现实模式  ·  手动驾驶")
		return
	if foes.is_empty() and waiting<=0.:return
	tracking=not tracking
	resume_chase=false
	stick_idle=0.
	off_aim=0.
	turn_sign=1.
	if not selected.is_empty():
		var local=game.jet.basis.inverse()*(selected.pos-game.jet.position)
		if local.x<0.:turn_sign=-1.
	log_event("pursuit "+("on" if tracking else "off"))

func assisted_speed()->float:
	# Ease off only while following a slower, co-directional contact.
	if not tracking or not rules.assisted or selected.is_empty() or game.return_turn!=0.:return 153.
	if selected.cosine<.75 or selected.dist>430. or game.jet.basis.z.dot(selected.basis.z)<.5:return 153.
	return clampf(selected.speed+(selected.dist-295.)*.23,100.,153.)

func roll_guard()->bool:
	# The dodge triggers at roll start. The remaining animation is vulnerable.
	var window=.50 if rules.level==Difficulty.Level.RELAXED else .35
	return game.stunt>ROLL_LENGTH-window+.00001

func chase_tip()->String:
	if tracking or selected.is_empty() or finish_delay>0. or game.return_turn!=0.:return ""
	if resume_chase and stick_idle>0.:return "松杆后自动追击"
	if rules.level==Difficulty.Level.EASY and off_aim>=.65 and stick_idle>.2:return "点追击或按 T 重新跟随"
	return ""

func pilot_axes(manual:Vector2,dt:float=1./60.)->Vector2:
	if manual.length_squared()>(.014 if rules.assisted else .008):
		if tracking and rules.level==Difficulty.Level.RELAXED:resume_chase=true
		tracking=false
		stick_idle=0.
	else:
		stick_idle+=dt
		if resume_chase and stick_idle+.00001>=RETURN_DELAY and game.return_turn==0. and finish_delay<=0.:
			resume_chase=false
			tracking=true
			if not selected.is_empty():
				turn_sign=-1. if game.jet.basis.x.dot(selected.pos-game.jet.position)<0. else 1.
	off_aim=off_aim+dt if not tracking and not can_hit and not selected.is_empty() else 0.
	if game.return_turn!=0.:
		if not rules.assisted:tracking=false
		return manual
	if not tracking or selected.is_empty():return manual
	# Move the same bank and elevator as the player; no teleport or direct aim warp.
	var delta=selected.pos+selected.vel*clampf(selected.dist/780.,.14,1.18)-game.jet.position
	var yaw=wrapf(atan2(delta.x,-delta.z)-game.heading,-PI,PI)
	if absf(yaw)>2.87:yaw=turn_sign*absf(yaw)
	elif absf(yaw)>.08:turn_sign=signf(yaw)
	var aim=atan2(delta.y,maxf(90.,Vector2(delta.x,delta.z).length()))
	var elev=clampf(aim,-.68,.72)
	if absf(yaw)>1.:elev=clampf(elev,-.17,.29)
	return Vector2(clampf(yaw*2.25-game.bank*.25,-1.,1.),elev/1.06*(1. if game.invert else -1.))

func clear_view(a:Vector3,b:Vector3)->bool:
	var count=ceili(a.distance_to(b)/32.)
	for i in range(1,count):
		var q=a.lerp(b,float(i)/count)
		if q.y<=game.world.height_at(q.x,q.z)+1.:return false
	return true

func choose(dt):
	var aiming=can_hit
	var best={}
	var score=-100.
	var nose=-game.jet.basis.z
	for e in foes:
		var delta=e.pos-game.jet.position
		e.dist=delta.length()
		e.cosine=nose.dot(delta.normalized())
		e.visible=e.dist<2600. and clear_view(game.jet.position,e.pos)
		var value=e.cosine-.000135*e.dist
		if not e.visible:value-=.26
		if e==selected:
			value+=.022 if not tracking else .42
			if rules.assisted and e.visible and (tracking or lock>0.):value+=.52
		if e.id==focus_id and (focus_time>0. or tracking):value+=4.
		if e.visible and e.dist<MISSILE_RANGE and e.cosine>rules.lock_cos:value+=.15
		if value>score:
			score=value
			best=e
	if best!=selected:
		selected=best
		lock=0.
		lock_grace=0.
	can_hit=false
	if best.is_empty():
		if waiting<=0.:tracking=false
		return
	can_hit=best.visible and best.dist<rules.gun_range and best.cosine>=rules.aim_cos
	if rules.manual and best.visible and best.dist<rules.gun_range:
		var lead=intercept(game.jet.position,best.pos,best.vel,GUN_SPEED)-game.jet.position
		can_hit=lead.dot(nose)>0. and lead.cross(nose).length()<11.
	if can_hit and not aiming:log_event("in range #%d"%best.id)
	if not best.visible or best.dist>MISSILE_RANGE or best.dist<60. or ammo==0:
		lock=0.
		lock_grace=0.
	elif best.cosine>=rules.lock_cos:
		lock_grace=rules.grace
		if lock<1.:
			lock=minf(1.,lock+dt/rules.lock_time)
			if lock>=1.:
				sound("lock")
				log_event("lock #%d at %dm"%[best.id,best.dist])
	else:
		# Keep progress for small corrections only. Terrain and target changes reset it.
		lock_grace=maxf(0.,lock_grace-dt)
		if lock_grace<=0. or best.cosine<rules.retention_cos:lock=0.

func intercept(origin:Vector3,goal:Vector3,velocity:Vector3,speed:float)->Vector3:
	var dp=goal-origin
	var s=maxf(1.,speed*speed-velocity.length_squared())
	var v=dp.dot(velocity)
	var t=(v+sqrt(v*v+s*dp.length_squared()))/s
	return goal+velocity*minf(t,2.8)

func fire_missile():
	if not ended.is_empty() or foes.is_empty():return
	if ammo<=0:
		announce("导弹已用尽")
	elif reload>0.:
		announce("导弹冷却中",.65)
	elif lock<1. or selected.is_empty():
		announce("保持机头对准目标",.9)
	else:
		var b=game.jet.basis
		var p=game.jet.position+b*Vector3(3.95*(1 if ammo%2 else -1),-.64,-1.)
		var v=(-b.z+b.x*(.44 if ammo%2 else -.44)-b.y*.044).normalized()
		missiles.append({"pos":p,"vel":v*(game.speed+108.),"age":0.,"target":selected.id,"trail":[p]})
		ammo-=1
		rockets_used+=1
		reload=equipment.reload
		announce("导弹发射",.64)
		sound("launch")
		log_event("missile away #%d | remaining %d"%[selected.id,ammo])

func fire_gun():
	if waiting>0. or foes.is_empty():return
	muzzle_side=-muzzle_side
	var b=game.jet.basis
	var p=game.jet.position+b*Vector3(2.85*muzzle_side,-.02,-2.25)
	var aim=game.jet.position-b.z*520.
	if can_hit and not rules.manual and not selected.is_empty():
		aim=intercept(p,selected.pos,selected.vel,GUN_SPEED)
	var wobble=Vector3(sin(gun_rounds*2.31),cos(gun_rounds*1.7),0.)*.004
	shots.append({"pos":p,"vel":((aim-p).normalized()+b*wobble).normalized()*GUN_SPEED,"age":0.,"hostile":false})
	if gun_rounds%2==0:sound("gun")
	if gun_rounds==0:log_event("cannon fire")
	gun_rounds+=1
	gun_wait+=.069
	heat=minf(1.,heat+rules.heat_per_round*equipment.heat)
	if heat>=1.:
		jam=true
		announce("机炮过热",1.)
		log_event("cannon cooling")

func maneuver(e:Dictionary,dt:float):
	var raider=e.role=="raider"
	var ace=e.role=="ace"
	var raven=e.get("raven",false)
	var second=e.get("phase",0)==2
	var prey=escort.pos if raider else game.jet.position
	var course=escort.vel if raider else player_vel
	var dp=prey-e.pos
	var dist=dp.length()
	var facing=-e.basis.z.dot(dp.normalized())
	e.flash=maxf(0.,e.flash-dt)
	e.evade=maxf(0.,e.evade-dt)
	e.extend=maxf(0.,e.extend-dt)
	e.reload=maxf(0.,e.reload-dt)
	e.next-=dt
	var yaw=e.yaw
	var target_h=prey.y+24.+sin(time*.8+e.id*2.)*17.
	var desired=148.
	var split=stage==0 and (e.id==1 and time<5. or e.id==2 and time<8.)
	if rules.assisted and stage==0 and wave==1 and time<[16.,11.][rules.level]+e.id*1.8:
		yaw=e.entry+.055*sin(time*.71+e.id)
		target_h=150.+e.id*17.+sin(time*.43)*9.
		desired=136.+e.id*2.
	elif e.role=="wing" and time-wave_start<(5.6 if survival else [8.7,9.8,13.,14.][rules.level]) and dist<1450.:
		yaw=e.entry+.11*sin(time*1.25)
		desired=136.
	elif split and dist<1350.:
		# A pair crossing the bay. They break off and rejoin the fight.
		if e.id==1:
			yaw=.035+.098*sin(time*1.3)
			target_h=156.+9.*sin(time*1.25)
			desired=126.
		else:
			yaw=-.246+.102*cos(time*.86+.66)
			target_h=185.+14.*sin(time*.78)
			desired=142.
	else:
		desired=159. if dist>750. else 130.
		if dist<148. and e.extend<=0.:
			e.extend=1.6 if raven and second else 2.22
			e.pass+=1
			e.bearing=e.yaw+(.68 if e.id%2 else -.68)
		if e.extend>0.:
			yaw=e.bearing
			desired=168.
			target_h=prey.y+57.
		else:
			var target=dp+course*clampf(dist/500.,.14,2.35)
			yaw=atan2(target.x,-target.z)
			if dist>1250.:desired=242.
			if dist<700. and facing>.9:target_h=prey.y+8.
			if raven:
				# Raven banks across the nose, then tightens its gun passes.
				yaw+=(.33 if second else .15)*sin((time-wave_start)*1.64)
				target_h+=cos((time-wave_start)*1.6)*33.
				desired=156. if second else 143.
			elif ace and dist>410.:
				yaw+=.29*sin(time*1.74)
				target_h+=sin(time*1.78)*46.
				desired=189. if second else (182. if e.hp<165. else 153.)
		var missile_min=510. if second else 810.
		if ((ace and not raven) or e.role=="hunter") and dist<1500. and dist>missile_min and facing>.83 and e.visible and rocket_wait<=0. and not roll_guard():
			launch_threat(e)
		# Raiders aim at the transport even when the pilot is out of sight.
		if dist<875. and dist>155. and facing>.93 and e.reload<=0. and (clear_view(e.pos,prey) if raider else e.visible):
			e.reload=rules.enemy_reload*(.69 if second and raven else 1.)
			e.firing=rules.burst_size if rules.burst_size>0 else (5 if stage>=3 else 7)
			# Preserve a response window for the pilot covering the transport.
			if raider:e.firing=mini(4,e.firing)
			e.next=0.
			if not raider:incoming=.96
			sound("alert")
			log_event("hostile burst #%d"%e.id)
		if e.firing>0 and e.next<=0.:
			e.next=.115
			e.firing-=1
			if facing>.68 and dist>70.:
				var aim=intercept(e.pos,prey,course,465.)
				var offset=Vector3(cos(e.firing*2.7),sin(e.firing*1.85)*.7,0.)*(3.+dist*.008)
				shots.append({"pos":e.pos,"vel":(aim+offset-e.pos).normalized()*465.,"age":0.,"hostile":true})
	if e.evade>0.:
		yaw+=(.34 if e.id%2 else -.38)*minf(1.,e.evade*2.)
	if Vector2(e.pos.x,e.pos.z).length()>6130.:
		yaw=atan2(-e.pos.x,e.pos.z)
	var turn=wrapf(yaw-e.yaw,-PI,PI)
	var max_rate=(.65 if e.hp>165 else .76) if ace else (.47 if e.speed>175. else .61)
	if e.has("phase"):max_rate=(.82 if raven else .77) if second else (.60 if raven else .65)
	max_rate*=rules.turn_rate
	var yaw_step=clampf(turn*2.2,-max_rate,max_rate)
	e.yaw+=yaw_step*dt
	e.roll=lerpf(e.roll,clampf(-yaw_step*1.58,-1.,1.),1.-exp(-dt*4.))
	e.speed=move_toward(e.speed,desired,dt*38.)
	var dir=Vector3(sin(e.yaw),0.,-cos(e.yaw))
	for t in [.4,1.,1.7]:
		var a=e.pos+dir*e.speed*t
		target_h=maxf(target_h,game.world.height_at(a.x,a.z)+77.)
	var climb=clampf((target_h-e.pos.y)*.009,-.53,.74)
	e.climb=lerpf(e.climb,climb,1.-exp(-dt*3.5))
	e.basis=Basis.from_euler(Vector3(e.climb,-e.yaw,e.roll))
	e.vel=-e.basis.z*e.speed
	e.pos+=e.vel*dt
	e.pos.y=maxf(e.pos.y,game.world.height_at(e.pos.x,e.pos.z)+56.)

func burst(p:Vector3,kind:String):
	serial+=1
	bursts.append({"pos":p,"age":0.,"kind":kind,"id":serial})

func take_hit(e:Dictionary,amount:float,p:Vector3,weapon:String):
	hit_mark=.17
	hits+=1
	e.hp=maxf(0.,e.hp-amount)
	e.flash=.12
	if e.hp>0.:
		if e.get("phase",0)==1 and e.hp<=e.maxhp*.5:
			e.phase=2
			# No health reset, damage cap or invulnerability during the change.
			if e.raven:
				e.reload=minf(e.reload,1.1)
				e.extend=minf(e.extend,1.6)
				announce("寒鸦   ·   急转扫射",1.55)
			else:
				rocket_wait=minf(rocket_wait,.65)
				announce("赤冕   ·   加速反击",1.55)
			log_event("boss %s | phase 2 | hp %d"%[game.campaign.boss_name(stage),e.hp])
		burst(p,"hit")
		if e.hp<56. or e.role=="ace":e.evade=.84
		if int(e.hp)%27==1:sound("hit")
		return
	burst(e.pos,"kill")
	if e==selected:
		selected={}
		can_hit=false
		lock=0.
	foes.erase(e)
	kills+=1
	if survival:
		# A pilot can leave endless mode between waves without a defeat screen.
		var gear=game.campaign.gear
		gear.earned+=gear.deposit(gear.SALVAGE)
	if weapon=="gun":gun_kills+=1
	announce(("机炮击落" if weapon=="gun" else "导弹击落")+"   + 1",1.5)
	if not boss.is_empty() and e.id==boss.id:
		announce("击破首领   "+game.campaign.boss_name(stage),1.85)
		boss={}
	sound("kill")
	log_event("%s kill #%d | %d/%d"%[weapon,e.id,kills,total])
	if foes.is_empty():
		shots.clear()
		incoming=0.
		can_hit=false
		lock=0.
		# Clear only on the next tick; the last hit may be inside the missile loop.
		if wave<waves or survival:
			waiting=2.75 if survival else 2.10
			if not escort.is_empty() and wave+1==waves:
				escort={}
				announce("白鹭号已安全撤离",1.65)
				log_event("escort safe")
			if survival:game.checkpoint_survival()
		else:
			elapsed=time
			finish_delay=1.96
			tracking=false
			resume_chase=false
			game.confirm_victory()

func approach(a:Vector3,b:Vector3,p:Vector3)->Vector3:
	var ab=b-a
	return a+ab*clampf((p-a).dot(ab)/maxf(.00001,ab.length_squared()),0.,1.)

func update_bullets(dt):
	for i in range(shots.size()-1,-1,-1):
		if i>=shots.size():break
		var s=shots[i]
		var start=s.pos
		s.age+=dt
		s.pos+=s.vel*dt
		if s.age>(2.35 if s.hostile else (1.6 if rules.assisted else 1.13)) or s.pos.y<=game.world.height_at(s.pos.x,s.pos.z):
			shots.remove_at(i)
			continue
		if s.hostile:
			if approach(start,s.pos,game.jet.position).distance_squared_to(game.jet.position)<90.:
				shots.remove_at(i)
				if not roll_guard():hurt_player(rules.damage)
				if hull==0:return
			elif not escort.is_empty() and approach(start,s.pos,escort.pos).distance_squared_to(escort.pos)<400.:
				shots.remove_at(i)
				escort.hp=maxi(0,escort.hp-rules.escort_damage)
				escort.flash=.16
				announce("白鹭号遭到攻击",.8)
				if escort.hp==0:
					ended="lost"
					log_event("escort lost")
					return
		else:
			for e in foes:
				var q=approach(start,s.pos,e.pos)
				if q.distance_squared_to(e.pos)<180.:
					shots.remove_at(i)
					take_hit(e,equipment.gun,q,"gun")
					break

func update_rockets(dt):
	for i in range(missiles.size()-1,-1,-1):
		if foes.is_empty():return
		var m=missiles[i]
		if m.target<0:
			m.age+=dt
			m.trail.append(m.pos)
			if m.trail.size()>28:m.trail.pop_front()
			if advance_threat(m,dt):missiles.remove_at(i)
			continue
		var target={}
		for e in foes:
			if e.id==m.target:target=e
		var start=m.pos
		m.age+=dt
		m.trail.append(start)
		if m.trail.size()>45:m.trail.pop_front()
		if not target.is_empty() and m.age>.135:
			var lead=target.pos+target.vel*minf(.86,m.pos.distance_to(target.pos)/615.)
			var desired=(lead-m.pos).normalized()
			var current=m.vel.normalized()
			var angle=current.angle_to(desired)
			var next_dir=current.slerp(desired,minf(1.,dt*2.85/maxf(.001,angle)))
			m.vel=next_dir.normalized()*minf(598.,m.vel.length()+dt*243.)
		m.pos+=m.vel*dt
		if m.age>5.25 or m.pos.y<=game.world.height_at(m.pos.x,m.pos.z) or target.is_empty():
			burst(m.pos,"miss")
			missiles.remove_at(i)
			if not target.is_empty():announce("导弹脱靶")
			continue
		if approach(start,m.pos,target.pos).distance_squared_to(target.pos)<441.:
			missiles.remove_at(i)
			take_hit(target,equipment.missile,target.pos,"missile")

func tick(dt:float,velocity:Vector3,trigger:bool):
	time+=dt
	player_vel=velocity
	for field in ["reload","incoming","hurt","hit_mark","notice","focus_time","rocket_wait"]:
		set(field,maxf(0.,get(field)-dt))
	for i in range(bursts.size()-1,-1,-1):
		var fx=bursts[i]
		fx.age+=dt
		if fx.age>= (1.65 if fx.kind=="kill" else (.32 if fx.kind=="hit" else .55)):bursts.remove_at(i)
	if foes.is_empty():missiles.clear()
	if not escort.is_empty():
		move_escort(dt)
		escort.flash=maxf(0.,escort.flash-dt)
	if waiting>0.:
		waiting=maxf(0.,waiting-dt)
		firing=false
		if waiting<=0.:prepare_wave()
		return
	if finish_delay>0.:
		finish_delay-=dt
		firing=false
		if finish_delay<=0.:ended="won"
		return
	for e in foes:maneuver(e,dt)
	choose(dt)
	gun_wait=maxf(-.01,gun_wait-dt)
	firing=trigger and not jam
	if firing:
		if gun_wait<=0.:fire_gun()
	else:
		heat=maxf(0.,heat-dt*(.47 if jam else .32))
		if heat<=.11:jam=false
	update_bullets(dt)
	if hull>0 and not foes.is_empty() and ended=="":update_rockets(dt)
