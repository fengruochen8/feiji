extends "pace_smoke.gd"
# Single-input test. Keep the cannon held without missiles or evasive inputs.
func run():
	for mode in 2:
		for stage in preload("res://combat/campaign.gd").ENDLESS:
			create(mode,stage)
			touch(ui.pos("gun"),true,1)
			for frame in 5400:
				if app.state!="fly":break
				step()
			touch(ui.pos("gun"),false,1)
			var final_time=battle.elapsed if app.state=="won" else battle.time
			print("PACE mode=%s stage=%d result=%s time=%.2f kills=%d total=%d hull=%d escort=%d"%[NAMES[mode],stage+1,app.state,final_time,battle.kills,battle.total,battle.hull,battle.escort.get("hp",0)])
			await destroy()
	quit()
