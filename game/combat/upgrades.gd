extends RefCounted
# Store named keys, so changing the workshop layout cannot swap earned parts.
enum Part { GUN, MISSILE, COOLING, ARMOR, ENGINE, REPAIR }
const KEYS=["gun","missile","cooling","armor","engine","repair"]
const NAMES=["机炮火力","导弹系统","武器散热","机身装甲","加力引擎","战地修复"]
const MAX_LEVEL=5
const PRICES=[100,150,225,325]
const INITIAL=200
const FIRST_CLEAR=80
const STAR_BONUS=15
const BOSS_BONUS=40
const SALVAGE=5
const LIMIT=9999999

var levels=[1,1,1,1,1,1]
var points=INITIAL
var earned=0

func load_pilot(cfg:ConfigFile,campaign):
	earned=0
	if cfg.has_section_key("upgrades","points"):
		points=clampi(int(cfg.get_value("upgrades","points")),0,LIMIT)
		for i in KEYS.size():
			levels[i]=clampi(int(cfg.get_value("upgrades",KEYS[i],1)),1,MAX_LEVEL)
	else:
		# Recomputed from the existing medals only until the first save.
		levels.fill(1)
		points=INITIAL+campaign.total_stars()*STAR_BONUS
		for i in campaign.medals.size():
			if campaign.medals[i]>0:
				points+=FIRST_CLEAR+(BOSS_BONUS if campaign.is_boss_stage(i) else 0)

func save_pilot(cfg:ConfigFile):
	cfg.set_value("upgrades","points",points)
	for i in KEYS.size():cfg.set_value("upgrades",KEYS[i],levels[i])

func deposit(amount:int)->int:
	var before=points
	points=clampi(points+maxi(0,amount),0,LIMIT)
	return points-before

func award(kills:int,stars:int,mode:int,first:bool,boss:bool):
	var reward=SALVAGE*kills
	if stars>0:
		reward=60+20*mode+STAR_BONUS*stars
		if first:reward+=FIRST_CLEAR
		if boss:reward+=BOSS_BONUS
	earned=deposit(reward)

func price(part:int)->int:
	if part<0 or part>=levels.size() or levels[part]>=MAX_LEVEL:return 0
	return PRICES[levels[part]-1]

func buy(part:int)->bool:
	var cost=price(part)
	if cost<=0 or points<cost:return false
	points-=cost
	levels[part]+=1
	return true

# The preview, the HUD and each new flight all read the same tuning values.
func performance(part:int,level:int)->float:
	var rank=clampi(level,1,MAX_LEVEL)-1
	match part:
		Part.GUN:return 9.+rank*.5
		Part.MISSILE:return 100.+rank*5.
		Part.COOLING:return 100.-rank*6.
		Part.ARMOR:return 100.+rank*10.
		Part.ENGINE:return 284.+rank*8.
		Part.REPAIR:return float(rank)
	return 0.

func reload_time(level:int)->float:
	return 2.65-(level-1)*.1

func boost_acceleration(level:int)->float:
	return 46.+(level-1)*6.

func stats()->Dictionary:
	return {
		"gun":performance(Part.GUN,levels[Part.GUN]),
		"missile":performance(Part.MISSILE,levels[Part.MISSILE]),
		"reload":reload_time(levels[Part.MISSILE]),
		"heat":performance(Part.COOLING,levels[Part.COOLING])*.01,
		"hull":int(performance(Part.ARMOR,levels[Part.ARMOR])),
		"boost":performance(Part.ENGINE,levels[Part.ENGINE]),
		"accel":boost_acceleration(levels[Part.ENGINE]),
		"repair":int(performance(Part.REPAIR,levels[Part.REPAIR]))
	}
