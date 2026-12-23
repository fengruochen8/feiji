extends Node
var motor=AudioStreamPlayer.new()
var air=AudioStreamPlayer.new()
var effects={}
var music={}
var current_score=""
var active=false:
	set(on):
		active=on
		if not on:
			for node in effects.values():node.stop()
			for node in music.values():node.stop()
			current_score=""
		for a in [motor,air]:
			if on:
				if not a.playing:a.play()
			else:a.stop()

func effect(key:String):
	if active and effects.has(key):effects[key].play()

# The caller owns the game-state decision.  Audio focus loss uses active=false,
# which also stops the title cue even though title music can play while flying
# engine sound is inactive.
func score(state:String,enabled:bool,combat:bool):
	var desired=""
	if enabled and state=="start":desired="title"
	elif enabled and state=="fly":desired="battle" if combat else "title"
	if desired==current_score:return
	for node in music.values():node.stop()
	current_score=desired
	if desired!="" and music.has(desired):music[desired].play()

# Call once when a won or lost debrief opens.  It intentionally does not depend
# on background music being enabled.  The caller already suppresses it for mute.
func stinger(won:bool):
	var key="win" if won else "loss"
	if music.has(key):music[key].play()

func _ready():
	var levels={"gun":-11.,"hit":-15.,"launch":-9.,"kill":-7.,"hurt":-10.,"lock":-17.,"alert":-18.}
	for key in levels:
		var node=AudioStreamPlayer.new()
		node.stream=load("res://audio/"+key+".wav")
		node.volume_db=levels[key]
		node.max_polyphony=3
		add_child(node)
		effects[key]=node
	var score_levels={"title":-18.,"battle":-16.,"win":-11.,"loss":-13.}
	for key in score_levels:
		var node=AudioStreamPlayer.new()
		node.stream=load("res://audio/score_"+key+".wav")
		node.volume_db=score_levels[key]
		if key in ["title","battle"]:
			node.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			node.stream.loop_begin=0
		node.stream.loop_end=roundi(node.stream.get_length()*node.stream.mix_rate)
		add_child(node)
		music[key]=node
	motor.stream=preload("res://audio/motor.wav")
	air.stream=preload("res://audio/wind.wav")
	for a in [motor,air]:
		a.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		a.stream.loop_begin=0
		a.stream.loop_end=96000
		add_child(a)
		a.volume_db=-20.

func update_sound(speed,boost,bank):
	if not active:return
	motor.pitch_scale=.64+speed/440.+boost*.29
	motor.volume_db=-14.+boost*5.4
	air.pitch_scale=.67+speed/505.
	air.volume_db=-24.+speed*.034+absf(bank)*2.6
