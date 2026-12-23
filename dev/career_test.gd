extends SceneTree

const Campaign=preload("res://combat/campaign.gd")
const Career=preload("res://combat/career.gd")
const Pilots=preload("res://combat/pilots.gd")

var failures:Array[String]=[]
const PROFILE="res://../artifacts/v190/career-test.cfg"

func check(ok:bool,label:String):
	if ok:print("PASS ",label)
	else:
		print("FAIL ",label)
		failures.append(label)

func battle(kills:int,gun:int,stage:int,damage:int=0)->Dictionary:
	return {"kills":kills,"gun_kills":gun,"stage":stage,"damage_taken":damage}

func _initialize():
	call_deferred("run")

func run():
	# A pre-V1.8 slot has no [career] section. Existing player progress becomes
	# a safe baseline and never invents lifetime kill totals.
	var legacy=ConfigFile.new()
	legacy.set_value("pilot","best_kills",17)
	legacy.set_value("pilot","xp_0",Pilots.new().threshold(5))
	legacy.set_value("campaign","stars0",3)
	var old_campaign=Campaign.new()
	old_campaign.read_progress(legacy)
	check(old_campaign.career.totals.best==17 and old_campaign.career.totals.kills==0,"legacy slot migrates best score without fabricated statistics")
	check(old_campaign.career.available(old_campaign.pilots)==4,"legacy pilot XP grants the correct initial talent budget")
	check(old_campaign.career.medal_count()>=2,"legacy campaign stars unlock eligible badges")

	var c=Campaign.new()
	var p=c.pilots
	var career=c.career
	p.xp[0]=p.threshold(5)
	p.active=0
	check(career.train(p,1) and career.train(p,1) and career.ranks[0][1]==2,"male pilot can spend escalating rack talent costs")
	check(not career.train(p,1) and career.available(p)==1,"talent spending stops when the pilot budget is exhausted")
	var stats={"heat":1.0,"reload":2.65,"hull":100,"repair":0}
	career.tune(stats,p)
	check(is_equal_approx(stats.heat,1.0) and is_equal_approx(stats.reload,2.45) and stats.hull==100,"rack talent changes only the active pilot's reload stat")
	p.active=1
	var other={"heat":1.0,"reload":2.65,"hull":100,"repair":0}
	career.tune(other,p)
	check(is_equal_approx(other.reload,2.65) and career.ranks[1]==[0,0,0],"female pilot keeps separate talents and base stats")
	p.xp[1]=Pilots.MAX_XP
	for index in 3:
		for level in 3:check(career.train(p,index),"max-level pilot can learn talent %d rank %d"%[index,level+1])
	check(not career.train(p,0) and career.available(p)==0,"all three talent tracks have a firm rank-three cap and eighteen-point limit")
	var ace={"heat":1.0,"reload":2.65,"hull":100,"repair":0}
	career.tune(ace,p)
	check(is_equal_approx(ace.heat,.88) and is_equal_approx(ace.reload,2.35) and ace.hull==112 and ace.repair==1,"max-level talents and mastery perk tune combat values")

	# Daily rows are capped at their target. One flawless six-gun kill victory
	# completes all three rows on a day whose special row is gun kills.
	var test_day=career.today()
	career.day=test_day
	career.claimed=0
	career.daily=[0,0,0]
	c.stage=2
	career.begin()
	career.clock_flight(5.)
	career.clock_flight(5.) # no duplicate seconds while the clock is paused
	career.finish(c,battle(6,6,2),9.,true,true)
	check(career.totals.kills==6 and career.totals.gun==6 and career.totals.missile==0 and career.totals.wins==1 and career.totals.boss==1,"boss campaign ledger records kills, weapon split and victory")
	check(career.totals.flawless==1 and career.totals.sorties==1 and career.totals.flight_ms==9000,"flawless sortie counts once and flight time excludes duplicate clock samples")
	for i in 3:career.daily[i]=career.target(i)
	check(career.ready_mask()==7 and career.bounty()==130,"daily mission values cap at targets and all rewards become claimable")
	var before_points=c.gear.points
	check(career.collect(c.gear)==130 and c.gear.points==before_points+130 and career.claimed==7,"daily rewards pay once through the shared upgrade wallet")
	check(career.collect(c.gear)==0 and career.bounty()==0,"daily reward collection cannot be duplicated")
	check(career.roll_day(test_day+1) and career.daily==[0,0,0] and career.claimed==0,"next UTC day resets daily progress and claims")
	check(not career.roll_day(test_day) and career.claimed==0,"clock rollback does not reopen an earlier daily reward")

	# Free flight only contributes elapsed time. Endless combat still contributes
	# combat totals but has no stage-clear victory.
	career.begin()
	career.clock_flight(3.)
	career.finish(c,{},7.5,false,false)
	check(career.totals.flight_ms==16500 and career.totals.sorties==1,"free flight records duration without sortie or reward statistics")
	c.stage=c.ENDLESS
	career.begin()
	career.clock_flight(4.)
	career.finish(c,battle(9,2,c.ENDLESS,5),4.,true,false)
	check(career.totals.kills==15 and career.totals.gun==8 and career.totals.missile==7 and career.totals.sorties==2,"endless combat contributes weapon and sortie statistics without a victory")
	check(career.totals.flight_ms==20500 and career.totals.best==9,"endless run updates total flight time and lifetime best")

	# Badge triggers cover kills, stars, flawless, missiles, guns, both bosses,
	# pilot level and hundred-kill progress without needing a scene or UI.
	c.medals[2]=1
	c.medals[5]=1
	c.medals[0]=3
	career.totals.kills=100
	career.totals.gun=50
	career.totals.missile=10
	career.totals.flawless=1
	career.unlock(c)
	check(career.medal_count()==8 and career.badges==255,"all eight badges unlock when their campaign and account requirements are met")

	# Malformed values are clamped. Rank costs must be reduced until they fit the
	# matching pilot, including when the save claims impossible high skill ranks.
	var corrupt=ConfigFile.new()
	corrupt.set_value("career","kills",-9)
	corrupt.set_value("career","flight_ms",999999999999999999)
	corrupt.set_value("career","vent0",99)
	corrupt.set_value("career","rack0",-5)
	corrupt.set_value("career","shield0",[])
	corrupt.set_value("career","badges",999)
	corrupt.set_value("career","utc_day",999999)
	corrupt.set_value("career","task0",999)
	corrupt.set_value("pilot","xp_0",0)
	var safe=Campaign.new()
	safe.read_progress(corrupt)
	check(safe.career.totals.kills==0 and safe.career.totals.flight_ms==9000000000000,"invalid and excessive scalar statistics are safely clamped")
	check(safe.career.ranks[0]==[0,0,0] and safe.career.badges==255,"talent ranks are constrained by pilot XP and badge bits are clamped")
	check(safe.career.daily[0]==safe.career.target(0),"daily task counters are bounded by their target")

	# Full campaign persistence includes pilots, skills, progress, wallet and
	# account statistics. Keep the current UTC day to avoid an intentional reset.
	career.day=career.today()
	var sample=[2,1,mini(3,career.target(2))]
	career.daily=sample.duplicate()
	career.claimed=2
	var cfg=ConfigFile.new()
	c.store_progress(cfg)
	var file=ProjectSettings.globalize_path(PROFILE)
	check(cfg.save(file)==OK,"career profile writes to the isolated test slot")
	var loaded_cfg=ConfigFile.new()
	check(loaded_cfg.load(file)==OK,"career profile reloads from the isolated test slot")
	var loaded=Campaign.new()
	loaded.read_progress(loaded_cfg)
	check(loaded.pilots.xp==p.xp and loaded.career.ranks==career.ranks,"pilot XP and independent talent ranks survive a save round trip")
	check(loaded.career.totals==career.totals and loaded.career.daily==sample and loaded.career.claimed==2,"statistics and same-day daily state survive a save round trip")
	quit(0 if failures.is_empty() else 1)
