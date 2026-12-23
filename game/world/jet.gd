extends Node3D
var exhausts:Array[ShaderMaterial]=[]
var trails=[[],[]]
var lines:ImmediateMesh
var wingbat:MeshInstance3D
var pilot:MeshInstance3D
var demo=true
var airframe:ShaderMaterial
var upgrades=[1,1,1,1,1,1]
var gun_pods:Node3D
var missile_racks:Node3D
var motor_lights:Array[MeshInstance3D]=[]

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
		var light=MeshInstance3D.new()
		light.mesh=SphereMesh.new()
		light.mesh.radius=.395
		light.mesh.height=.79
		light.mesh.radial_segments=14
		light.mesh.rings=7
		light.scale.z=.42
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
			var thick=(.063+.009*load_g+.010*thrust+age*.033)*clampf(cam.global_position.distance_to(p)/23.,.76,1.45)
			var color=Color(.99,.894,.746,(1.0)*pow(1.-age,1.56))
			for signum in [-1.,1.]:
				lines.surface_set_color(color)
				lines.surface_add_vertex(p+side*thick*signum)
		lines.surface_end()
