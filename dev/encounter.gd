extends SceneTree
# Replay the original inputs for wave one, then continue through the reinforcements.
func _initialize():call_deferred("run")
func run():
	var g=load("res://flight.tscn").instantiate()
	g.profile_path=ProjectSettings.globalize_path("res://../artifacts/v181/test-encounter.cfg")
	root.add_child(g)
	g.campaign.stage=0
	g.campaign.difficulty=2 # Replay the V1.0 manual pursuit timing.
	g.set_physics_process(false)
	g.safe=true
	g.action("combat")
	var b=g.battle
	for n in 6600:
		if g.state!="fly":break
		if n==70:g.panel.touches[1]="gun"
		if n==166:g.panel.touches.erase(1)
		if n==240:g.action("follow")
		if n==288:g.action("missile")
		if n==441:g.action("roll")
		if n==951:g.action("missile")
		if b.wave>1:
			if not b.tracking and not b.selected.is_empty():g.action("follow")
			if b.lock>=1. and b.reload<=0. and b.ammo>0. and b.missiles.is_empty():g.action("missile")
			if b.can_hit and b.missiles.is_empty():g.panel.touches[1]="gun"
			else:g.panel.touches.erase(1)
		g._physics_process(1./60.)
		if n%30==0 and not b.selected.is_empty():
			var e=b.selected
			print("%.1f #%d h%d r%d aim %.3f lk%.1f pos %s hp%d"%[b.time,e.id,e.hp,e.dist,e.cosine,b.lock,str(g.panel.screen_uv(e.pos).round()),b.hull])
	var won=g.state=="won" and b.kills==g.campaign.count_for(0)
	print(g.state)
	g.queue_free()
	for frame in 6:await process_frame
	quit(0 if won else 1)
