extends RefCounted

# Level determines the training budget. Both pilots start with identical equipment.
const MALE=0
const FEMALE=1
const COUNT=2
const MAX_LEVEL=20
const KILL_XP=10
const VICTORY_XP=50
const BOSS_VICTORY_XP=50
const DIFFICULTY_XP=[0,10,40,70]
const FIRST_LEVEL_XP=120
const LEVEL_STEP_XP=40
const MAX_XP:int=FIRST_LEVEL_XP*(MAX_LEVEL-1)+LEVEL_STEP_XP*(MAX_LEVEL-1)*(MAX_LEVEL-2)/2

var active=MALE
var xp=[0,0]
var earned=0
var before_level=1
var sortie_active=false
var sortie_settled=false
var checkpoint_kills=0

func _init():
	xp.resize(COUNT)
	xp.fill(0)

func sanitize(id:int)->int:
	return clampi(id,0,COUNT-1)

func stored_int(value,fallback:int)->int:
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT,TYPE_STRING]:return fallback
	return int(value)

func threshold(level:int)->int:
	var steps=clampi(level,1,MAX_LEVEL)-1
	return FIRST_LEVEL_XP*steps+LEVEL_STEP_XP*steps*(steps-1)/2

func level(id:int)->int:
	var value=clampi(xp[sanitize(id)],0,MAX_XP)
	var current=1
	while current<MAX_LEVEL and value>=threshold(current+1):
		current+=1
	return current

func progress(id:int)->int:
	var pilot=sanitize(id)
	return clampi(xp[pilot]-threshold(level(pilot)),0,required(pilot))

func required(id:int)->int:
	var current=level(id)
	if current>=MAX_LEVEL:return 0
	return FIRST_LEVEL_XP+(current-1)*LEVEL_STEP_XP

func select_pilot(id:int)->bool:
	if id<0 or id>=COUNT:return false
	active=id
	return true

func read_progress(cfg:ConfigFile):
	active=clampi(stored_int(cfg.get_value("pilot","active_pilot",MALE),MALE),MALE,FEMALE)
	for id in COUNT:
		xp[id]=clampi(stored_int(cfg.get_value("pilot","xp_%d"%id,0),0),0,MAX_XP)
	earned=0
	before_level=level(active)
	sortie_active=false
	sortie_settled=false
	checkpoint_kills=0

func store_progress(cfg:ConfigFile):
	cfg.set_value("pilot","active_pilot",active)
	for id in COUNT:
		cfg.set_value("pilot","xp_%d"%id,xp[id])

func begin_sortie():
	earned=0
	before_level=level(active)
	sortie_active=true
	sortie_settled=false
	checkpoint_kills=0

func award(amount:int)->int:
	var before=xp[active]
	xp[active]=clampi(before+maxi(0,amount),0,MAX_XP)
	var gained=xp[active]-before
	earned+=gained
	return gained

# Endless waves are durable checkpoints. The final settlement pays only kills
# that happened after the last checkpoint, so quitting cannot duplicate XP.
func checkpoint(kills:int)->int:
	if not sortie_active or sortie_settled:return 0
	var fresh=maxi(0,kills-checkpoint_kills)
	checkpoint_kills=maxi(checkpoint_kills,kills)
	return award(fresh*KILL_XP)

func settle(kills:int,won:bool,boss_victory:bool,difficulty=0)->int:
	if not sortie_active or sortie_settled:return 0
	sortie_settled=true
	var reward=maxi(0,kills-checkpoint_kills)*KILL_XP
	if won:
		reward+=VICTORY_XP+DIFFICULTY_XP[clampi(int(difficulty),0,DIFFICULTY_XP.size()-1)]
		if boss_victory:reward+=BOSS_VICTORY_XP
	return award(reward)
