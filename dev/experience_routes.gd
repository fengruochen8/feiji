extends "difficulty_route.gd"
# Isolated offline review. Inputs go through the touch UI. No game scripts or player profiles modified.
const DIR="res://../artifacts/v181/design-review/"
func click(k):
	touch(ui.pos(k),true,2)
	touch(ui.pos(k),false,2)
func steer(v):
	var drag=InputEventScreenDrag.new()
	drag.index=0
	drag.position=ui.origin+v*85.
	ui._input(drag)

func test():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var results=FileAccess.open(DIR+"trials.csv",FileAccess.WRITE)
	results.store_line("style,mode,stage,result,seconds,kills,hull,damage,stars,xp,mod,shots,missiles,gun_kills,escort_min,boss_seconds,phase2_seconds,rolls,guard_percent,first_kill,tracking_percent")
	for style in ["hold","nudge","return","spam","maxhold","stick3","stick12","stick24","endless"]:
		for mode in ([3] if style.begins_with("stick") else ([0,1] if style in ["nudge","return"] else [0,1,2])):
			path=ProjectSettings.globalize_path(DIR+"isolated.cfg")
			var cfg=ConfigFile.new()
			cfg.set_value("pilot","difficulty",mode)
			cfg.set_value("pilot","muted",true)
			if style=="maxhold":
				cfg.set_value("upgrades","points",0)
				for key in preload("res://combat/upgrades.gd").KEYS:cfg.set_value("upgrades",key,5)
				cfg.set_value("pilot","xp_0",9120)
				for key in ["vent0","rack0","shield0"]:cfg.set_value("career",key,3)
			cfg.save(path)
			create()
			for i in ([6] if style=="endless" else range(6)):
				c.stage=i
				g.action("combat")
				var manual=mode==3
				var interval=int(style.trim_prefix("stick")) if manual else 0
				var trigger=false
				var escort_hp=100 if i==2 else -1
				var boss_start=-1.
				var phase2=-1.
				var rolls=0
				var protected_frames=0
				var follow_frames=0
				var first=-1.
				if manual:touch(ui.origin,true)
				else:
					if mode==2:click("follow")
					touch(ui.pos("gun"),true,1)
					trigger=true
				for n in (10800 if i==6 else 5400):
					if g.state!="fly" or b.finish_delay>0.:break
					if manual:
						if not b.selected.is_empty() and n%interval==0:
							var foe=b.selected
							var lead=b.intercept(g.jet.position,foe.pos,foe.vel,b.GUN_SPEED)-g.jet.position
							var offset=wrapf(atan2(lead.x,-lead.z)-g.heading,-PI,PI)
							var lift=atan2(lead.y,maxf(90.,Vector2(lead.x,lead.z).length()))
							steer(Vector2(clampf(offset*2.8-g.bank*.25,-1.,1.),-clampf(lift*1.38+signf(lift)*.05,-.58,.58)))
						if b.danger() and g.stunt<=0.:
							click("roll")
							rolls+=1
						if b.lock>=1. and b.reload<=0. and b.ammo>0. and b.missiles.is_empty():click("missile")
						var shoot=b.can_hit and not b.jam
						if trigger!=shoot:
							touch(ui.pos("gun"),shoot,1)
							trigger=shoot
					if style=="spam" and n%60==0:
						click("roll")
						rolls+=1
					if style in ["nudge","return"]:
						if n==240:
							touch(ui.origin,true)
							steer(Vector2(0.65,0.))
						if n==264:touch(ui.origin,false)
						if n==324 and style=="return" and not b.tracking:click("follow")
					if b.roll_guard():protected_frames+=1
					if b.tracking:follow_frames+=1
					step()
					if not b.escort.is_empty():escort_hp=mini(escort_hp,b.escort.hp)
					if not b.boss.is_empty():
						if boss_start<0.:boss_start=b.time
						if b.boss.phase==2 and phase2<0.:phase2=b.time
					if b.kills>0 and first<0.:first=b.time
				var t=b.time
				for f in 130:
					if b.finish_delay<=0. or g.state!="fly":break
					step()
				var data=[style,mode,i+1,g.state,snapped(t,.01),b.kills,b.hull,b.damage_taken,c.stars if g.state=="won" else 0,c.pilots.earned,c.gear.earned,b.gun_rounds,b.rockets_used,b.gun_kills,escort_hp,snapped(t-boss_start,.01) if boss_start>=0 else -1,snapped(t-phase2,.01) if phase2>=0 else -1,rolls,roundi(100.*protected_frames/(t*60.)),snapped(first,.01),roundi(100.*follow_frames/(t*60.))]
				results.store_csv_line(PackedStringArray(data.map(func(x):return str(x))))
				results.flush()
				print("PROBE ",data)
				g.action("home")
			await leave()
	results.close()
	quit()
