extends "campaign_test.gd"

func test():
	path=ProjectSettings.globalize_path("res://../artifacts/v182/stack-test.cfg")
	var cfg=ConfigFile.new()
	cfg.set_value("pilot","muted",true)
	cfg.save(path)
	create()
	var stacks=g.effects.stacks
	var unique={}
	for name in ["stormwing","dart","hunter","raider","raven","crown","carrier","missile","pods","rails"]:
		var part=stacks.create(name)
		var duplicate_part=stacks.create(name)
		var data=JSON.parse_string(FileAccess.get_file_as_string("res://ply/"+name+".stack.json"))
		var strip=part.material_override.get_shader_parameter("slices")
		var dim=data.size
		check(strip.get_width()==dim[0]*dim[2] and strip.get_height()==dim[1],name+" valid PNG stack")
		check(part.mesh==duplicate_part.mesh and part.material_override!=duplicate_part.material_override,name+" shared surface, separate state")
		check(part.mesh.get_faces().size()==data.godot.quads*6 and data.godot.quads<data.godot.area,name+" culled layer geometry")
		var bounds=part.mesh.get_aabb()
		if name=="stormwing":
			check(absf(bounds.size.x-12.3)<.25 and absf(bounds.end.z-6.55)<.1,"wing and nozzle attachments")
		unique[hash(part.mesh.get_faces())]=true
		part.free()
		duplicate_part.free()
	check(unique.size()==10,"independent silhouettes")
	g.jet.set_upgrades([5,5,5,5,5,5])
	g.jet.set_livery(2)
	for part in [g.jet.pilot,g.jet.gun_pods,g.jet.missile_racks]:
		check(part.visible and part.material_override.get_shader_parameter("livery")==2 and part.material_override.get_shader_parameter("gun_level")==5,"paint and equipment "+str(part.name))
	g.jet.set_upgrades([1,1,1,1,1,1])
	check(not g.jet.gun_pods.visible and not g.jet.missile_racks.visible,"default racks hidden")
	for role in ["raven","crown","raider","hunter","dart"]:
		var foe={"role":"ace" if role in ["raven","crown"] else role,"raven":role=="raven","id":1,"hp":100.0,"maxhp":100.0,"pos":Vector3(0,120,0)}
		var sample={"time":0.0,"foes":[foe],"bursts":[],"shots":[],"escort":{},"missiles":[{"pos":Vector3.ZERO,"vel":Vector3.UP*100.,"target":1,"trail":[]}]}
		g.effects.sync(sample,g.cam)
		check(g.effects.foes[1].model==role,role+" assigned by simulation role")
		check(g.effects.rockets.size()==1 and g.effects.rockets[0].global_transform.is_finite(),"vertical missile flight")
	g.effects.clear()
	check(g.effects.foes.is_empty() and not g.effects.rockets[0].visible,"no stale flight models")
	await leave()
	quit(0 if issues.is_empty() else 1)
