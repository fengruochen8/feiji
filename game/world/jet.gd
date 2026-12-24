extends Node3D
var exhausts:Array[ShaderMaterial]=[]
var trails=[[],[]]
var lines:ImmediateMesh
var wingbat:MeshInstance3D
var pilot:MeshInstance3D
var demo=true
var trail_opacity=0.
var airframe:ShaderMaterial
var upgrades=[1,1,1,1,1,1]
var gun_pods:Node3D
var missile_racks:Node3D
var motor_lights:Array[MeshInstance3D]=[]
var nozzle_rings:Array[MeshInstance3D]=[]

var stacks=preload("res://ply/stack.gd").new()

func _ready():
	pilot=stacks.create("stormwing")
	airframe=pilot.material_override
	add_child(pilot)
	gun_pods=stacks.create("pods")
	missile_racks=stacks.create("rails")
	add_child(gun_pods)
	add_child(missile_racks)
	# The compositor supplies the single-pixel outer contour.
	for s in [-1.,1.]:
		var motor=MeshInstance3D.new()
		var plume=ShaderMaterial.new()
		plume.shader=preload("res://world/flame.gdshader")
		plume.set_shader_parameter("phase",s*1.3)
		motor.mesh=make_flame()
		motor.material_override=plume
		exhausts.append(plume)
		add_child(motor)
		motor.position=Vector3(s*.79,-.22,6.545)
		# Two compact metal lips sit in front of the flame. Their stepped torus
		# silhouette reads as a nozzle ring in the chase camera without widening
		# the aircraft body.
		var ring=MeshInstance3D.new()
		var torus=TorusMesh.new()
		torus.inner_radius=.205
		torus.outer_radius=.335
		torus.ring_segments=12
		torus.rings=6
		ring.mesh=torus
		ring.rotation.x=PI*.5
		ring.position=Vector3(s*.79,-.22,6.49)
		var metal=StandardMaterial3D.new()
		metal.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		metal.albedo_color=Color("8297b5")
		ring.material_override=metal
		add_child(ring)
		nozzle_rings.append(ring)
		var light=MeshInstance3D.new()
		light.mesh=SphereMesh.new()
		light.mesh.radius=.285
		light.mesh.height=.57
		light.mesh.radial_segments=14
		light.mesh.rings=7
		light.scale.z=.34
		light.position=motor.position
		var hot=StandardMaterial3D.new()
		hot.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		hot.albedo_color=Color(1.,.988,.679)
		light.material_override=hot
		add_child(light)
		motor_lights.append(light)
	wingbat=MeshInstance3D.new()
	wingbat.top_level=true
	add_child(wingbat)
	lines=ImmediateMesh.new()
	wingbat.mesh=lines
	var white=StandardMaterial3D.new()
	white.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	white.cull_mode=BaseMaterial3D.CULL_DISABLED
	white.vertex_color_use_as_albedo=true
	white.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	wingbat.material_override=white
	wingbat.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_upgrades(upgrades)

# Levels are display-only here. Combat rules consume the same loadout in the
# sortie controller, while this node presents it without changing transforms.
func set_upgrades(levels:Array):
	for i in 6:
		upgrades[i]=clampi(int(levels[i]) if i<levels.size() else 1,1,5)
	if airframe:
		var uniforms=["gun_level","missile_level","cooling_level","armor_level","","repair_level"]
		for i in uniforms.size():
			if uniforms[i]=="":continue
			for part in [pilot,gun_pods,missile_racks]:
				part.material_override.set_shader_parameter(uniforms[i],upgrades[i])
	for ex in exhausts:ex.set_shader_parameter("engine_level",upgrades[4])
	if gun_pods:gun_pods.visible=upgrades[0]>=2
	if missile_racks:missile_racks.visible=upgrades[1]>=2
	for light in motor_lights:
		var hot:StandardMaterial3D=light.material_override
		hot.albedo_color=Color(1.,.988,.679).lerp(Color("dffcff"),float(upgrades[4]-1)*.25)
	for ring in nozzle_rings:
		var metal:StandardMaterial3D=ring.material_override
		metal.albedo_color=Color("8297b5").lerp(Color("a4d9e1"),float(upgrades[4]-1)*.11)

func set_sky_light(index:int):
	for part in [pilot,gun_pods,missile_racks]:
		part.material_override.set_shader_parameter("light_theme",index)

func set_livery(index:int):
	for part in [pilot,gun_pods,missile_racks]:
		part.material_override.set_shader_parameter("livery",index)

func make_flame():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 16:
		for j in 5:
			for offset in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var a=(k+offset.x)*TAU/16.
				var t=(j+offset.y)/5.
				var r=.46*pow(1.-t,0.67)
				st.set_uv(Vector2((k+offset.x)/16.,t))
				st.set_normal(Vector3(cos(a),sin(a),t*.56).normalized())
				st.add_vertex(Vector3(cos(a)*r,sin(a)*r,t))
	return st.commit()

func clear_traces():
	trails=[[],[]]
	lines.clear_surfaces()

func vfx(cam:Camera3D,thrust:float,load_g:float,_delta:float):
	for ex in exhausts:
		ex.set_shader_parameter("thrust",thrust)
	lines.clear_surfaces()
	if not wingbat.visible:
		trail_opacity=0.
		return
	trail_opacity=move_toward(trail_opacity,1.,_delta*4.) if demo and OS.has_feature("web") else 1.
	for k in 2:
		var tip=global_transform*Vector3((-1. if k==0 else 1.)*6.15,.06,2.05)
		var path=trails[k]
		if demo:
			path.clear()
			for j in 22:
				path.append(tip+Vector3((-.024 if k==0 else .024)*j,0.0,j*1.55))
		elif path.is_empty() or tip.distance_squared_to(path[0])>.85:
			path.push_front(tip)
		if path.size()>44:
			path.pop_back()
		if path.size()<2:
			continue
		lines.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in path.size():
			var p:Vector3=path[i]
			var delta_p:Vector3=path[maxi(0,i-1)]-path[mini(path.size()-1,i+1)]
			var side=delta_p.cross(cam.global_position-p).normalized()
			var age=i/43.
			# Keep the contrails readable, but let them taper and fade rather than
			# drawing two opaque guide wires across the whole scene.
			var thick=(.034+.006*load_g+.006*thrust+age*.014)*clampf(cam.global_position.distance_to(p)/23.,.78,1.25)
			var color=Color(.92,.95,1.,trail_opacity*.46*pow(1.-age,1.82))
			for signum in [-1.,1.]:
				lines.surface_set_color(color)
				lines.surface_add_vertex(p+side*thick*signum)
		lines.surface_end()
