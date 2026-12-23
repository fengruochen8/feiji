extends "../pace_smoke.gd"

func create(mode:int,stage:int):
	super.create(mode,stage)
	app._on_host_event(["framing",1.0])
	app.change_mode("restart")
	assert(app.chase_blend==1.)
