extends RefCounted
# Each sortie takes a snapshot. The player's setting never drifts between waves.
enum Level { RELAXED, EASY, HARD, REALISTIC }
const NAMES=["轻松","简单","困难","现实"]
const GUIDES=[
	"自动追击，松杆后恢复，机炮辅助范围大",
	"自动追击，保留瞄准辅助，敌机逐步加强",
	"手动开启追击，敌机反击更频繁",
	"手动飞行，需瞄准提前量，锁定更严格"
]
const LOCK_TIMES=[.50,.80,1.20,1.60]
const LOCK_ANGLES=[34.,27.,20.,14.]
const GUN_ANGLES=[15.,11.,7.5,0.]
var level:int
var assisted:bool
var manual:bool
var pressure:float
var lock_time:float
var lock_cos:float
var retention_cos:float
var grace:float
var aim_cos:float
var gun_range:float
var damage:int
var escort_damage:int
var rocket_damage:int
var turn_rate:float
var enemy_reload:float
var first_shot:float
var heat_per_round:float
var burst_size:int

func _init(mode:int,stage:int):
	level=clampi(mode,Level.RELAXED,Level.REALISTIC)
	assisted=level<=Level.EASY
	manual=level==Level.REALISTIC
	# More time to line up early sorties. The chosen level's assistance is kept
	# for the whole campaign, including the ace fight and survival.
	pressure=[0.,.25,.5,.75,.9,1.,1.][stage]
	lock_time=LOCK_TIMES[level]
	lock_cos=cos(deg_to_rad(LOCK_ANGLES[level]))
	retention_cos=cos(deg_to_rad(LOCK_ANGLES[level]+[10.,6.,0.,0.][level]))
	grace=[.65,.35,0.,0.][level]
	aim_cos=cos(deg_to_rad(GUN_ANGLES[level]))
	gun_range=[1100.,980.,860.,860.][level]
	damage=[2,3,5,6][level]
	escort_damage=[3,3,4,4][level]
	rocket_damage=[10,16,23,30][level]
	turn_rate=[.65+.19*pressure,.81+.13*pressure,1.,1.07][level]
	enemy_reload=[7.2-1.8*pressure,5.6-1.2*pressure,3.8,3.4][level]
	first_shot=[10.-7.*pressure,7.-5.*pressure,1.5,1.2][level]
	heat_per_round=[.009,.014,.0205,.0205][level]
	burst_size=[3,4,0,6][level]
