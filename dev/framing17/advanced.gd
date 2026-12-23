extends "../pace_advanced.gd"

func create():
	super.create()
	g._on_host_event(["framing",1.0])
