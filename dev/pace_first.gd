extends "pace_smoke.gd"

func run():
	for mode in 2:
		for style in 3:
			create(mode,0)
			if style==0:fly_paced()
			else:
				var pressed=false
				for frame in 5400:
					if app.state!="fly":break
					if style==1 and battle.lock>=1. and battle.reload<=0. and battle.ammo>0 and battle.missiles.is_empty():
						tap(ui.pos("missile"),2)
					var shoot=style==2 or battle.can_hit and battle.missiles.is_empty() and (battle.ammo==0 or battle.reload>0.)
					if pressed!=shoot:
						touch(ui.pos("gun"),shoot,1)
						pressed=shoot
					step()
			print("PACE mode=%s style=%d result=%s elapsed=%.2f kills=%d"%[NAMES[mode],style,app.state,battle.elapsed,battle.kills])
			await destroy()
	quit()
