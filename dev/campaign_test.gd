extends SceneTree
var g
var ui
var c
var b
var issues=[]
var path=ProjectSettings.globalize_path("res://../artifacts/v190/test-campaign.cfg")
func _initialize():call_deferred("test")
func check(ok,desc):
	if ok:print("PASS ",desc)
	else:
		print("FAIL ",desc)
		issues.append(desc)
func touch(pos,down,index=0):
	var e=InputEventScreenTouch.new()
	e.index=index
	e.position=pos
	e.pressed=down
	ui._input(e)
func tap(pos):
	touch(pos,true)
	touch(pos,false)
func create():
	g=load("res://flight.tscn").instantiate()
	g.profile_path=path
	root.add_child(g)
	g.set_physics_process(false)
	ui=g.panel
	c=g.campaign
	b=g.battle
func step():
	g._physics_process(1./60.)
func leave():
	g.queue_free()
	for i in 4:await process_frame
func fly(level:int,limit=7000):
	var on_trigger=false
	for n in limit:
		if g.state!="fly":break
		if not b.foes.is_empty() and not b.tracking:tap(ui.pos("follow"))
		if b.danger() and g.stunt<=0.:tap(ui.pos("roll"))
		if b.lock>=1. and b.reload<=0. and b.ammo>0. and b.missiles.is_empty():tap(ui.pos("missile"))
		var shoot=b.can_hit and b.missiles.is_empty() and (b.ammo==0 or b.reload>0. or not b.selected.is_empty() and b.selected.role=="ace")
		if shoot!=on_trigger:
			touch(ui.pos("gun"),shoot,1)
			on_trigger=shoot
		step()
		if level==c.ENDLESS and b.wave>=3:break
	print("ROUTE ",level+1," ",g.state," time ",b.time," kills ",b.kills," HP ",b.hull," escort ",b.escort.get("hp",0)," wave ",b.wave)
func test():
	# Isolated profile with only legacy pilot keys.
	var cfg=ConfigFile.new()
	cfg.set_value("pilot","distance",9456.)
	cfg.set_value("pilot","muted",true)
	cfg.set_value("campaign","time0",6.37)
	cfg.save(path)
	create()
	check(g.muted and g.personal_best==9456. and c.completed==0,"legacy migration")
	check(c.legacy_times[0]==6.37 and c.records[0]==0.,"old short time preserved outside new records")
	tap(ui.top_action(0).get_center())
	tap(ui.item_rect(4).get_center())
	tap(ui.confirm_rect().get_center())
	check(ui.menu=="map" and g.state=="start","locked mission does not launch")
	tap(ui.close_rect().get_center())
	tap(ui.top_action(1).get_center())
	tap(ui.item_rect(3).get_center())
	tap(ui.confirm_rect().get_center())
	check(ui.menu=="hangar" and c.paint==0,"locked livery is preview-only")
	tap(ui.close_rect().get_center())
	tap(ui.top_action(2).get_center())
	tap(ui.item_rect(2).get_center())
	tap(ui.item_rect(1).get_center())
	check(not c.music and c.sensitivity==2,"control and audio preferences")
	tap(ui.close_rect().get_center())
	tap(ui.play_area().get_center())
	for i in c.ENDLESS:
		check(g.state=="fly" and c.stage==i and g.world.theme_id==c.ATMOS[i],"mission %d enters with correct palette"%(i+1))
		fly(i)
		check(g.state=="won" and b.kills==c.count_for(i) and c.medals[i]>0 and c.records[i]>0 and c.completed==i+1,"mission %d can be won using controls"%(i+1))
		if g.state!="won":break
		tap(Vector2(ui.column+150,ui.H*.5+153))
	if c.completed==c.ENDLESS:
		check(ui.menu=="map" and ui.preview==c.ENDLESS,"endless unlocked after finale")
		tap(ui.confirm_rect().get_center())
		fly(c.ENDLESS,10000)
		check(b.wave>=3 and c.personal>=6,"endless reinforcements and best record")
		g.action("home")
		tap(ui.top_action(1).get_center())
		tap(ui.item_rect(3).get_center())
		tap(ui.confirm_rect().get_center())
		check(c.paint==3 and ui.menu=="","final livery selectable")
		var old_stars=c.total_stars()
		var record=c.records[0]
		await leave()
		create()
		check(c.records[0]==record and c.legacy_times[0]==6.37,"new and legacy times survive reload")
		c.difficulty=2
		check(c.records[0]==0. and c.total_stars()==old_stars,"switching difficulty keeps medals but separates times")
		c.difficulty=0
		check(c.completed==c.ENDLESS and c.paint==3 and c.total_stars()==old_stars and c.personal>=6 and c.sensitivity==2 and not c.music,"progress survives new instance")
		tap(ui.top_action(0).get_center())
		tap(ui.item_rect(0).get_center())
		tap(ui.confirm_rect().get_center())
		check(g.state=="fly" and c.stage==0 and b.foes.size()==3,"replay selected mission")
		var prev=b.selected.id
		tap(Vector2(109,227))
		check(b.selected.id!=prev and b.lock==0.,"radar changes target and clears lock")
		g.action("home")
		tap(ui.free_area().get_center())
		check(b.foes.is_empty() and g.state=="fly" and not g.combat,"free flight retained")
		g.action("home")
		check_failures()
	check_grades()
	await leave()
	quit(0 if issues.is_empty() else 1)

func check_grades():
	var p=load("res://combat/campaign.gd").new()
	p.grade({"ended":"lost","elapsed":20.,"hull":85,"kills":0})
	check(p.completed==0 and p.total_stars()==0 and p.records[0]==0.,"defeat does not award progress")
	p.grade({"ended":"won","elapsed":55.,"hull":60})
	check(p.stars==3 and p.completed==1 and p.freshly_unlocked==p.PAINT_NAMES[1],"three stars at inclusive time and hull limits")
	p.grade({"ended":"won","elapsed":56.,"hull":59})
	check(p.stars==1 and p.medals[0]==3 and p.records[0]==55. and p.freshly_unlocked=="","worse replay preserves prior record")
	p.grade({"ended":"won","elapsed":35.,"hull":58})
	check(p.stars==2 and p.medals[0]==3 and p.records[0]==35. and p.completed==1,"time record independent of rating")

func check_failures():
	var previous=c.medals.duplicate()
	c.stage=2
	g.action("combat")
	# The raiders are still in range of the transport even if the pilot flies away.
	g.jet.position+=Vector3(3500.,0.,0.)
	b.choose(0.)
	for n in 60*90:
		if g.state!="fly":break
		step()
	print("IDLE escort HP ",b.escort.hp," hull ",b.hull," state ",g.state," time ",b.time)
	check(g.state=="lost" and b.escort.hp==0 and b.hull>0 and c.medals==previous,"abandoned escort causes defeat without erasing stars")
	g.action("restart")
	check(g.state=="fly" and b.escort.hp==100 and b.wave==1 and b.kills==0,"escort retry resets transport")
	g.action("home")
	c.stage=3
	g.action("combat")
	for n in 300:
		step()
		if b.danger():break
	check(b.danger(),"incoming missile in fjord")
	var before=b.time
	g.action("pause")
	for n in 120:step()
	check(g.state=="pause" and b.time==before and b.danger() and not g.mix.active,"pause freezes inbound threat and sound")
	g.action("resume")
	tap(ui.pos("roll"))
	check(not b.danger() and g.stunt>0.,"roll counters inbound missile")
	g.action("home")
