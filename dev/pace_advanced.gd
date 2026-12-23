extends "difficulty_route.gd"
func test():
	for mode in [2,3]:
		path=ProjectSettings.globalize_path("res://../artifacts/v181/peak%d.cfg"%mode)
		var cfg=ConfigFile.new()
		cfg.set_value("pilot","difficulty",mode)
		cfg.set_value("pilot","muted",true)
		cfg.save(path)
		create()
		for i in c.ENDLESS:
			c.stage=i
			g.action("combat")
			if mode==3:manual_sortie()
			else:fly(i)
			print("PACE mode=%d stage=%d result=%s time=%.2f kills=%d total=%d hull=%d escort=%d"%[mode,i+1,g.state,b.elapsed if b.ended=="won" else b.time,b.kills,b.total,b.hull,b.escort.get("hp",0)])
			g.action("home")
		await leave()
	quit()
