extends RefCounted
# Account-wide flight log. Talents spend levels earned by each pilot separately.
const METRICS=["kills","wins","boss","gun","missile","flawless","sorties","flight_ms","best"]
const TRACKS=["vent","rack","shield"]
const REWARDS=[30,40,60]
const SPECIAL=["gun","missile","flawless","kills","wins"]
const GOALS={"gun":6,"missile":2,"flawless":1,"kills":20,"wins":2}
var totals={}
var ranks=[[0,0,0],[0,0,0]]
var badges=0
var day=0
var daily=[0,0,0]
var claimed=0
var new_badges=0
var running=false
var logged_ms=0
var ledger_kills=0
var ledger_gun=0
var counted_sortie=false

func _init():
	for key in METRICS:totals[key]=0

func today()->int:
	return int(Time.get_unix_time_from_system()/86400.)

func roll_day(now:int)->bool:
	# A clock change backwards must not reopen an already claimed day.
	if now<=day:return false
	day=now
	claimed=0
	daily.fill(0)
	return true

func metric(slot:int):
	return ["kills","wins",SPECIAL[day%SPECIAL.size()]][slot]

func target(slot:int):
	return [5,1,GOALS[metric(2)]][slot]

func finished(slot:int)->bool:
	return daily[slot]>=target(slot)

func collected(slot:int)->bool:
	return (claimed & (1<<slot))!=0

func ready_mask():
	var mask=0
	for i in 3:
		if finished(i) and not collected(i):mask|=1<<i
	return mask

func bounty():
	var amount=0
	for i in 3:
		if finished(i) and not collected(i):amount+=REWARDS[i]
	return amount

func collect(gear):
	roll_day(today())
	var amount=bounty()
	if amount==0 or gear.points+amount>gear.LIMIT:return 0
	claimed|=ready_mask()
	return gear.deposit(amount)

func spent(id):
	var cost=0
	for n in ranks[id]:cost+=n*(n+1)/2
	return cost

func available(p):
	return maxi(0,mini(18,p.level(p.active)-1)-spent(p.active))

func train(p,index):
	if index<0 or index>=3:return false
	var cost=ranks[p.active][index]+1
	if cost>3 or cost>available(p):return false
	ranks[p.active][index]+=1
	return true

func tune(stats,p):
	var t=ranks[p.active]
	stats.heat*=1.-t[0]*.04
	stats.reload-=t[1]*.1
	stats.hull+=t[2]*4
	# The last level is an automatic mastery perk, leaving 18 points to spend.
	if p.level(p.active)==p.MAX_LEVEL:stats.repair+=1

func begin():
	running=true
	logged_ms=0
	ledger_kills=0
	ledger_gun=0
	counted_sortie=false
	new_badges=0

func clock_flight(seconds:float):
	if not running:return
	var elapsed=maxi(0,roundi(seconds*1000.))
	totals.flight_ms+=maxi(0,elapsed-logged_ms)
	logged_ms=elapsed

func wall(c):
	return [
		[totals.kills,1], [c.total_stars(),3], [totals.flawless,1], [totals.missile,10],
		[totals.gun,50], [int(c.medals[2]>0)+int(c.medals[5]>0),2],
		[maxi(c.pilots.level(0),c.pilots.level(1)),5], [totals.kills,100]
	]

func unlock(c):
	var progress=wall(c)
	for i in progress.size():
		if progress[i][0]>=progress[i][1]:badges|=1<<i

func medal_count():
	var count=0
	for i in 8:
		if badges & (1<<i):count+=1
	return count

func record(c,b,seconds,combat,won):
	if not running:return
	clock_flight(seconds)
	if not combat:return
	roll_day(today())
	var all_kills=maxi(0,b.kills)
	var all_gun=clampi(b.gun_kills,0,all_kills)
	var kills=maxi(0,all_kills-ledger_kills)
	var gun=clampi(all_gun-ledger_gun,0,kills)
	ledger_kills=maxi(ledger_kills,all_kills)
	ledger_gun=maxi(ledger_gun,all_gun)
	var ledger={"kills":kills,"gun":gun,"missile":kills-gun,"wins":int(won),
		"boss":int(won and c.is_boss_stage(b.stage)),"flawless":int(won and b.damage_taken==0)}
	if not counted_sortie and (all_kills>0 or seconds>=1. or won):
		totals.sorties+=1
		counted_sortie=true
	totals.best=maxi(totals.best,all_kills)
	for key in ledger:totals[key]+=ledger[key]
	for i in 3:daily[i]=mini(target(i),daily[i]+ledger[metric(i)])
	var old=medal_count()
	unlock(c)
	new_badges+=medal_count()-old

func checkpoint(c,b,seconds):
	record(c,b,seconds,true,false)

func finish(c,b,seconds,combat,won):
	if not running:return
	record(c,b,seconds,combat,won)
	running=false

func number(cfg,key,cap=2147483647):
	var value=cfg.get_value("career",key,0)
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:return 0
	return clampi(int(value),0,cap)

func load_profile(cfg,c):
	running=false
	new_badges=0
	ledger_kills=0
	ledger_gun=0
	counted_sortie=false
	for key in METRICS:totals[key]=number(cfg,key,9000000000000)
	# Legacy campaigns know medals, XP and high scores, not lifetime kill counts.
	totals.best=maxi(totals.best,maxi(c.personal,c.pilots.stored_int(cfg.get_value("pilot","best_kills",0),0)))
	for id in 2:
		var budget=c.pilots.level(id)-1
		for i in 3:
			var n=number(cfg,TRACKS[i]+str(id),3)
			while n*(n+1)/2>budget:n-=1
			ranks[id][i]=n
			budget-=n*(n+1)/2
	badges=number(cfg,"badges",255)
	unlock(c)
	day=number(cfg,"utc_day",365000)
	if day>today()+366:day=today()
	claimed=number(cfg,"claimed",7)
	for i in 3:daily[i]=number(cfg,"task"+str(i),target(i))
	roll_day(today())

func store_profile(cfg):
	cfg.set_value("career","schema",1)
	for key in METRICS:cfg.set_value("career",key,totals[key])
	for id in 2:
		for i in 3:cfg.set_value("career",TRACKS[i]+str(id),ranks[id][i])
	cfg.set_value("career","badges",badges)
	cfg.set_value("career","utc_day",day)
	cfg.set_value("career","claimed",claimed)
	for i in 3:cfg.set_value("career","task"+str(i),daily[i])
