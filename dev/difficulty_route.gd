extends "campaign_test.gd"
# Independent from the AVD runs. Try each mission with the same controller.
# On the manual tier use the virtual stick and the lead marker, never pursuit.
func test():
	for mode in 4:
		path=ProjectSettings.globalize_path("res://../artifacts/v180/route%d.cfg"%mode)
		var cfg=ConfigFile.new()
		cfg.set_value("pilot","difficulty",mode)
		cfg.set_value("pilot","muted",true)
		cfg.save(path)
		create()
		tap(ui.play_area().get_center())
		for i in c.ENDLESS:
			if mode==3:manual_sortie()
			else:fly(i)
			print("TRIAL mode=%d stage=%d result=%s time=%.1f kills=%d hull=%d escort=%d"%[mode,i+1,g.state,b.time,b.kills,b.hull,b.escort.get("hp",0)])
			check(g.state=="won" and c.completed==i+1,"mode %d stage %d"%[mode,i+1])
			if g.state!="won":break
			if i<c.ENDLESS-1:tap(Vector2(ui.column+150,ui.H*.5+153))
		await leave()
	quit(0 if issues.is_empty() else 1)

func manual_sortie():
	var trigger=false
	touch(ui.origin,true)
	for n in 7200:
		if g.state!="fly":break
		if not b.selected.is_empty() and n%3==0:
			var foe=b.selected
			var lead=b.intercept(g.jet.position,foe.pos,foe.vel,b.GUN_SPEED)-g.jet.position
			var offset=wrapf(atan2(lead.x,-lead.z)-g.heading,-PI,PI)
			var lift=atan2(lead.y,maxf(90.,Vector2(lead.x,lead.z).length()))
			var drag=InputEventScreenDrag.new()
			drag.index=0
			drag.position=ui.origin+Vector2(clampf(offset*2.8-g.bank*.25,-1.,1.),-clampf(lift*1.38+signf(lift)*.05,-.58,.58))*85.
			ui._input(drag)
		if b.danger() and g.stunt<=0.:touch(ui.pos("roll"),true,2);touch(ui.pos("roll"),false,2)
		if b.lock>=1. and b.reload<=0. and b.ammo>0. and b.missiles.is_empty():
			touch(ui.pos("missile"),true,2)
			touch(ui.pos("missile"),false,2)
		var shoot=b.can_hit and not b.jam
		if trigger!=shoot:
			touch(ui.pos("gun"),shoot,1)
			trigger=shoot
		step()
