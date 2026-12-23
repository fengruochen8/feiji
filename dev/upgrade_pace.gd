extends "difficulty_route.gd"

# Drive the same controls as difficulty_route, but start with all parts maxed.
func test():
	for mode in 4:
		path=ProjectSettings.globalize_path("res://../artifacts/v180/max%d.cfg"%mode)
		var cfg=ConfigFile.new()
		cfg.set_value("pilot","difficulty",mode)
		cfg.set_value("pilot","muted",true)
		cfg.set_value("upgrades","points",0)
		var parts=preload("res://combat/upgrades.gd")
		for key in parts.KEYS:cfg.set_value("upgrades",key,parts.MAX_LEVEL)
		cfg.save(path)
		create()
		tap(ui.play_area().get_center())
		for i in c.ENDLESS:
			if mode==3:manual_sortie()
			else:fly(i)
			print("MAX mode=%d stage=%d result=%s elapsed=%.2f kills=%d hull=%d"%[mode,i+1,g.state,b.elapsed if g.state=="won" else b.time,b.kills,b.hull])
			check(g.state=="won" and c.completed==i+1,"upgraded tier %d mission %d"%[mode+1,i+1])
			if g.state!="won":break
			if i<c.ENDLESS-1:tap(Vector2(ui.column+150,ui.H*.5+153))
		await leave()
	quit(0 if issues.is_empty() else 1)
