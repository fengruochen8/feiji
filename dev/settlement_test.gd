extends "campaign_test.gd"

# V1.8.2 stores a confirmed kill immediately, before the result animation.
# Each case uses an isolated profile so no real player progress is involved.
const PREFIX="res://../artifacts/v182/settlement-"

func profile(name:String,completed=false):
	path=ProjectSettings.globalize_path(PREFIX+name+".cfg")
	var cfg=ConfigFile.new()
	cfg.set_value("pilot","difficulty",0)
	cfg.set_value("pilot","muted",true)
	if completed:
		for i in 6:cfg.set_value("chapters","stars%d"%i,3)
	cfg.save(path)

func wait_for_final(limit=5400):
	touch(ui.pos("gun"),true,1)
	for n in limit:
		if b.finish_delay>0.:return true
		if g.state!="fly":return false
		step()
	return false

func reopen():
	await leave()
	create()

func test_xp():
	var p=preload("res://combat/pilots.gd").new()
	for mode in 4:
		p.begin_sortie()
		var wanted=p.VICTORY_XP+p.DIFFICULTY_XP[mode]
		check(p.settle(0,true,false,mode)==wanted,"difficulty XP %d"%mode)
	p.begin_sortie()
	check(p.settle(0,true,true,3)==p.VICTORY_XP+p.BOSS_VICTORY_XP+p.DIFFICULTY_XP[3],"boss victory XP")

func test_campaign_confirm():
	profile("confirmed")
	create()
	g.action("combat")
	check(wait_for_final(),"final target reached")
	check(b.committed and c.completed==1 and c.medals[0]==3,"final target commits before animation")
	check(c.pilots.earned==190 and c.gear.points==385,"full reward committed before animation")
	g.action("pause")
	check(g.state=="pause" and b.finish_delay>0.,"paused during the explosion before the results")
	g.action("home")
	await reopen()
	check(c.completed==1 and c.medals[0]==3 and c.gear.points==385,"pause and home retain campaign clear")
	check(c.pilots.xp[0]==190 and c.career.totals.kills==14 and c.career.totals.wins==1,"campaign career is persisted once")
	await leave()

func test_interrupted_win():
	for intent in ["crash","restart","resume"]:
		profile("end-"+intent)
		create()
		g.action("combat")
		check(wait_for_final(),"interruption after the last hit "+intent)
		if intent=="crash":g.change_mode("crash")
		else:
			g.action("pause")
			g.action(intent)
			if intent=="resume":
				for n in 125:step()
		check(g.state==("fly" if intent=="restart" else "won"),"expected state after "+intent)
		await reopen()
		check(c.completed==1 and c.career.totals.wins==1 and c.pilots.xp[0]==190 and c.gear.points==385,"one award after "+intent)
		await leave()

func test_endless_checkpoint():
	profile("endless",true)
	create()
	c.stage=c.ENDLESS
	g.action("combat")
	touch(ui.pos("gun"),true,1)
	for n in 3600:
		if b.wave>=1 and b.waiting>0.:break
		step()
	check(b.kills>0 and b.waiting>0.,"endless first wave reaches checkpoint")
	var wave_kills=b.kills
	check(c.pilots.xp[0]==wave_kills*10 and c.career.totals.kills==wave_kills,"checkpoint pays wave XP and career kills")
	check(c.personal==wave_kills and c.career.totals.sorties==1,"checkpoint saves best and a single sortie")
	check(c.career.new_badges>=1,"checkpoint keeps newly earned badges for results")
	var snap=ConfigFile.new()
	check(snap.load(path)==OK and snap.get_value("pilot","xp_0")==30 and snap.get_value("campaign","survival_0")==3,"wave progress on disk before leaving")
	for n in 480:
		if b.kills>wave_kills:break
		step()
	check(b.kills==4,"partial second wave")
	wave_kills=b.kills
	g.action("pause")
	check(snap.load(path)==OK and snap.get_value("pilot","xp_0")==40 and snap.get_value("career","kills")==4,"pause saves partial wave")
	g.action("resume")
	g.action("pause")
	g.action("home")
	await reopen()
	check(c.personal==wave_kills and c.pilots.xp[0]==wave_kills*10,"endless checkpoint survives pause and home")
	check(c.career.totals.kills==wave_kills and c.career.totals.sorties==1,"endless exit does not duplicate totals")
	await leave()

func test_free_flight_clock():
	profile("free")
	create()
	g.action("launch")
	for n in 180:step()
	g.action("home")
	await reopen()
	check(c.career.totals.flight_ms>=2900,"free flight time remains in profile")
	await leave()

func test():
	test_xp()
	await test_campaign_confirm()
	await test_interrupted_win()
	await test_endless_checkpoint()
	await test_free_flight_clock()
	quit(0 if issues.is_empty() else 1)
