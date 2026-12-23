extends "campaign_test.gd"
# Exercise real touch events, including the boundary between steering and assistance.
func steer():
	touch(ui.origin,true)
	var drag=InputEventScreenDrag.new()
	drag.index=0
	drag.position=ui.origin+Vector2(60,0)
	ui._input(drag)
	for n in 24:step()
	touch(ui.origin,false)

func test():
	path=ProjectSettings.globalize_path("res://../artifacts/v190/controls.cfg")
	var cfg=ConfigFile.new()
	cfg.set_value("pilot","muted",true)
	cfg.set_value("campaign","survival",23)
	cfg.save(path)
	create()
	check(c.personal==23 and c.survival_by_mode==[0,0,0,0],"old overall record has no invented difficulty")
	c.record_survival(11)
	c.difficulty=2
	c.record_survival(8)
	c.record_survival(3)
	g.save_choices()
	await leave()
	create()
	check(c.personal==23 and c.survival_by_mode==[11,0,8,0],"per-mode bests reload independently")
	var home=ui.logbook.home_rect(ui)
	tap(home.get_center())
	check(ui.menu=="career" and ui.logbook.page==0,"career label still opens profile")
	g.action("close")
	tap(home.position+Vector2(206,27))
	check(ui.menu=="career" and ui.logbook.page==3,"daily chip opens challenges")
	g.action("close")
	c.pilots.xp[0]=120
	tap(home.position+Vector2(206,27))
	check(ui.menu=="career" and ui.logbook.page==1,"skill point chip opens talents")
	g.action("close")
	c.career.daily[0]=5
	tap(home.position+Vector2(206,27))
	check(ui.menu=="career" and ui.logbook.page==3,"claimable credits take priority")
	g.action("close")
	for mode in 4:
		c.stage=1
		c.difficulty=mode
		g.action("combat")
		steer()
		check(not b.tracking and b.resume_chase==(mode==0),"stick takeover %d"%mode)
		for n in 47:step()
		check(not b.tracking,"no abrupt pitch takeover %d"%mode)
		if mode==0:check(b.chase_tip()!="","relaxed recovery notice")
		step()
		check(b.tracking==(mode==0),"0.8 second recovery, relaxed only %d"%mode)
		if mode==1:
			# A foe falling outside the gun cone must leave a usable recovery hint.
			b.can_hit=false
			b.pilot_axes(Vector2.ZERO,.7)
			check(b.chase_tip()!="","easy recovery prompt outside tutorial")
			tap(ui.pos("follow"))
			check(b.tracking and b.chase_tip()=="","prompt disappears after manual re-engage")
		if mode==0:
			tap(ui.pos("follow"))
			steer()
			for n in 315:step()
			check(not b.tracking and not b.resume_chase,"explicit off still off after five seconds")
			tap(ui.pos("follow"))
			steer()
			g.action("pause")
			for n in 60:step()
			check(not b.tracking and b.resume_chase,"pause freezes recovery countdown")
			g.action("resume")
			for n in 48:step()
			check(b.tracking,"resume completes interrupted countdown")
		g.action("roll")
		check(b.roll_guard(),"roll begins protected %d"%mode)
		for n in 23:step()
		check(b.roll_guard()==(mode==0),"early immunity ends on time %d"%mode)
		for n in 10:step()
		check(not b.roll_guard() and g.stunt>0.,"vulnerable roll tail %d"%mode)
		g.action("home")
	await leave()
	quit(0 if issues.is_empty() else 1)
