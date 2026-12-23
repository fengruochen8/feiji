extends RefCounted
# Campaign data belongs to the local pilot. Numbers are persisted by stable slot.
const Difficulty=preload("res://combat/difficulty.gd")
const Pilots=preload("res://combat/pilots.gd")
const CHAPTER_SIZE=3
const CHAPTERS=["群岛防线","极夜攻势"]
const ENDLESS=CHAPTER_SIZE*2
const ESCORT=2
const TITLES=["落霞初阵","雪岭封锁","月下护航","峡湾突围","暮色猎场","极夜王牌","无尽空域"]
const CODE=["SUNSET","WHITEOUT","LIFELINE","BREAKOUT","NIGHTFALL","ECLIPSE","SURVIVAL"]
const ATMOS=[0,1,2,1,0,2,0]
const PAR=[55,55,60,60,60,65,0]
# Boss durability varies with the assistance/aim model of the selected tier.
const BOSSES=[
	{"name":"寒鸦","hp":[390.,395.,400.,235.],"flight":"raven"},
	{"name":"赤冕","hp":[460.,475.,485.,365.],"flight":"crown"}
]

func chapter_index(id:int)->int:
	return floori(float(id)/CHAPTER_SIZE)

func is_boss_stage(id:int)->bool:
	return id>=0 and id<ENDLESS and (id+1)%CHAPTER_SIZE==0

func boss_name(id:int)->String:
	return BOSSES[chapter_index(id)].name if is_boss_stage(id) else ""

# Each named flight holds its own approach geometry, relative to the pilot.
# x, altitude delta, distance ahead, course offset, speed, role.
const FLIGHTS={
	"bay":[[-16,7,395,.015,136,"wing"],[146,43,774,.075,144,"wing"],[-246,62,1000,-.046,132,"wing"]],
	"echelon":[[84,25,530,-.04,133,"wing"],[272,60,805,-.18,136,"wing"],[-362,92,995,.21,147,"wing"]],
	"cross":[[-112,24,505,.15,132,"wing"],[307,79,884,-.28,142,"wing"],[-510,84,1500,2.65,171,"fighter"]],
	"strike":[[48,29,422,-.13,140,"wing"],[-350,52,1170,2.65,177,"fighter"],[282,96,1010,-.35,129,"wing"]],
	"split":[[-92,26,570,.14,135,"wing"],[455,80,1510,-2.74,165,"fighter"],[-304,36,905,.18,139,"wing"]],
	"screen":[[85,28,490,-.16,128,"raider"],[-570,23,1320,2.60,148,"raider"]],
	"patrol":[[-44,36,408,.06,145,"wing"],[208,87,810,-.22,140,"wing"],[-448,58,1370,2.75,163,"fighter"]],
	"raid":[[-1,0,0,0,0,"intercept"],[1,0,0,0,0,"intercept"]],
	"hunt":[[-42,12,401,.084,170,"wing"],[318,71,1600,-2.72,166,"hunter"],[-286,53,802,.11,141,"wing"]],
	"claw":[[55,43,470,.055,153,"wing"],[-422,64,1550,2.76,167,"hunter"],[303,77,923,-.17,137,"wing"]],
	"guard":[[4,48,510,.094,149,"wing"],[-342,64,950,2.7,167,"hunter"],[560,103,1710,-2.54,159,"fighter"]],
	"cover":[[-58,33,450,.04,142,"wing"],[230,78,795,-.16,144,"wing"]],
	"duel":[[36,48,472,.07,147,"wing"],[-330,72,1490,2.81,154,"hunter"]],
	"pair":[[27,34,425,-.09,140,"wing"],[-350,72,1510,2.68,177,"fighter"]],
	"raven":[[-143,64,865,2.83,161,"ace"]],
	"crown":[[84,59,1250,-2.94,185,"ace"]]
}
# Manual pilots need time to lead the target between passes.
const FORMATIONS=[
	["bay","echelon","cross","cover","patrol"],
	["strike","split","cross","patrol"],
	["screen","patrol","raid","cover"],
	["hunt","cross","claw","patrol"],
	["guard","split","claw","patrol"],
	["guard","split","claw","cover"],
	[]
]
const EASY_FLIGHTS=[
	FORMATIONS[0],FORMATIONS[1],FORMATIONS[2],FORMATIONS[3],FORMATIONS[4],
	["guard","duel","claw","cover"],[]
]
const HARD_FLIGHTS=[
	["bay","echelon","cross","cover"],
	["pair","cross","patrol","pair"],
	["screen","cover","raid","raid"],
	["duel","cross","claw","duel"],
	["guard","patrol","duel","hunt"],
	["guard","cover","duel"],
	[]
]
const MANUAL_FLIGHTS=[
	["bay","cover","echelon","cover"],
	["pair","strike","cover","cover"],
	["screen","cover","cover"],
	["duel","cover","echelon","cover"],
	["pair","cover","duel","cover"],
	["duel","echelon"],
	[]
]

func formation(stage_id:int):
	var flights=[FORMATIONS,EASY_FLIGHTS,HARD_FLIGHTS,MANUAL_FLIGHTS][difficulty][stage_id]
	if is_boss_stage(stage_id):
		return flights+[BOSSES[chapter_index(stage_id)].flight]
	return flights

func count_for(stage_id:int):
	var count=0
	for name in formation(stage_id):count+=FLIGHTS[name].size()
	return count

const PLANS=[
	"拦截飞越海湾的敌机编队。\n用机炮解决近敌，锁定后再发射导弹。",
	"截击机从雪岭两侧轮番进入。\n击破前锋后，留意侧翼的增援。",
	"优先拦截橙色敌机，护送白鹭号撤离。\n迎战「寒鸦」，小心半血后的急转扫射。",
	"突破峡湾防线，击落全部敌机。\n看到红色预警就翻滚，摆脱来袭导弹。",
	"黄昏时分，猎手从两翼切入。\n优先锁定猎手，保留翻滚应对导弹。",
	"清除外围编队，迎战「赤冕」。\n半血后会加速反击，留意导弹预警。",
	"坚持迎击后续编队，刷新击落纪录。\n每波结束可修复机体并补充部分导弹。"
]
const PAINT_NAMES=["白隼","碧潮","赤焰","黑金"]
const PAINT_UNLOCK=[0,1,CHAPTER_SIZE,ENDLESS]
const START=[Vector3(0,151,2400),Vector3(2400,359,2050),Vector3(-350,330,3020),Vector3(-2350,430,1750),Vector3(1790,360,2700),Vector3(950,493,2480),Vector3(-980,365,2920)]
var medals=[]
var legacy_times=[]
var times_by_mode=[]

func _init():
	medals.resize(ENDLESS)
	medals.fill(0)
	legacy_times.resize(ENDLESS)
	legacy_times.fill(0.)
	for mode in Difficulty.NAMES.size():
		times_by_mode.append(legacy_times.duplicate())

var records:Array:
	get:return times_by_mode[difficulty]
	set(new_records):times_by_mode[difficulty]=new_records
var paint=0
var personal=0
# Keep the legacy all-mode best without guessing which difficulty it came from.
var survival_by_mode=[0,0,0,0]

func record_survival(kills:int):
	personal=maxi(personal,kills)
	survival_by_mode[difficulty]=maxi(survival_by_mode[difficulty],kills)

var stage=0
var stars=0
var new_best=false
var freshly_unlocked=""
var completed=0
var free_sky=0
var difficulty=Difficulty.Level.RELAXED
var sensitivity=1
var music=true
var gear=preload("res://combat/upgrades.gd").new()
var pilots=Pilots.new()
var career=preload("res://combat/career.gd").new()

func available(id:int)->bool:
	# A V1.2 finisher can still replay Eclipse and Survival before trying Nightfall.
	return id>=0 and id<=ENDLESS and (id<=completed or (id>=ENDLESS-1 and medals[ENDLESS-1]>0))

func paint_available(index:int)->bool:
	return available(PAINT_UNLOCK[index])

func update_completed():
	completed=0
	while completed<ENDLESS and medals[completed]>0:completed+=1

func read_progress(cfg:ConfigFile):
	difficulty=clampi(int(cfg.get_value("pilot","difficulty",0)),0,Difficulty.NAMES.size()-1)
	# Old slot 4 was Eclipse. Its medal follows that mission to slot 5. Leave
	# obsolete course times intact in [waves] and only compare identical routes.
	var legacy=not cfg.has_section("chapters")
	for i in ENDLESS:
		var old_slot=[0,1,2,3,-1,4][i]
		var score=cfg.get_value("campaign","stars%d"%old_slot,0) if legacy and old_slot>=0 else cfg.get_value("chapters","stars%d"%i,0)
		medals[i]=clampi(int(score),0,3)
		legacy_times[i]=maxf(0.,float(cfg.get_value("campaign","time%d"%old_slot,0.))) if old_slot>=0 else 0.
		for mode in times_by_mode.size():
			var key="mode%d_time%d"%[mode,i]
			var prior=cfg.get_value("waves",key,0.) if legacy and i in [0,1,3] else 0.
			times_by_mode[mode][i]=maxf(0.,float(cfg.get_value("chapters",key,prior)))
	update_completed()
	personal=maxi(0,int(cfg.get_value("campaign","survival",0)))
	for i in survival_by_mode.size():
		survival_by_mode[i]=maxi(0,int(cfg.get_value("campaign","survival_%d"%i,0)))
		personal=maxi(personal,survival_by_mode[i])
	paint=clampi(int(cfg.get_value("pilot","skin",0)),0,3)
	if not paint_available(paint):paint=0
	free_sky=clampi(int(cfg.get_value("pilot","sky",0)),0,2)
	music=bool(cfg.get_value("pilot","music",true))
	sensitivity=clampi(int(cfg.get_value("pilot","gain",1)),0,2)
	stage=mini(completed,ENDLESS-1)
	gear.load_pilot(cfg,self)
	pilots.read_progress(cfg)
	career.load_profile(cfg,self)

func store_progress(cfg:ConfigFile):
	gear.save_pilot(cfg)
	pilots.store_progress(cfg)
	career.store_profile(cfg)
	for i in ENDLESS:
		cfg.set_value("chapters","stars%d"%i,medals[i])
		for mode in times_by_mode.size():
			cfg.set_value("chapters","mode%d_time%d"%[mode,i],times_by_mode[mode][i])
	cfg.set_value("campaign","survival",personal)
	for i in survival_by_mode.size():cfg.set_value("campaign","survival_%d"%i,survival_by_mode[i])
	cfg.set_value("pilot","difficulty",difficulty)
	cfg.set_value("pilot","skin",paint)
	cfg.set_value("pilot","sky",free_sky)
	cfg.set_value("pilot","music",music)
	cfg.set_value("pilot","gain",sensitivity)

func grade(b,force_win=false):
	freshly_unlocked=""
	new_best=false
	stars=0
	if stage==ENDLESS:
		new_best=b.kills>personal
		record_survival(b.kills)
		return
	if b.ended!="won" and not force_win:
		gear.award(b.kills,0,difficulty,false,false)
		return
	stars=1+int(b.hull>=60)+int(b.elapsed<=PAR[stage])
	new_best=records[stage]<=0. or records[stage]>b.elapsed
	if new_best:records[stage]=b.elapsed
	var first_clear=medals[stage]==0
	gear.award(0,stars,difficulty,first_clear,is_boss_stage(stage))
	medals[stage]=maxi(medals[stage],stars)
	if first_clear:
		update_completed()
		for i in range(1,PAINT_UNLOCK.size()):
			if PAINT_UNLOCK[i]==stage+1 and paint_available(i):freshly_unlocked=PAINT_NAMES[i]

func total_stars():
	var n=0
	for v in medals:n+=v
	return n
