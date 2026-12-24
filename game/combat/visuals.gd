extends Node3D

# Combat rendering is deliberately kept separate from battle simulation.  The
# battle controller owns positions, lifetimes and hit decisions.  This node
# turns those immutable snapshots into a small, stable set of pixel-friendly
# meshes once per physics tick.

const INK=Color("140f25")
const IVORY=Color("fff0cb")
const SMOKE=Color("5e405b")
var stacks=preload("res://ply/stack.gd").new()
var ink=StandardMaterial3D.new()
var foes={}
var effects=MeshInstance3D.new()
var effects_mesh=ImmediateMesh.new()
var effects_paint=StandardMaterial3D.new()
var last_time=-1.0
var cargo:MeshInstance3D
var rockets:Array[MeshInstance3D]=[]
var explosions={}
const blast=preload("res://combat/flare.png")

func _ready():
	for model in ["dart","hunter","raider","crown","raven","missile"]:
		stacks.prepare(model)
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=INK
	effects.mesh=effects_mesh
	effects.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effects_paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	effects_paint.vertex_color_use_as_albedo=true
	effects_paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	effects_paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	effects.material_override=effects_paint
	add_child(effects)
	cargo=stacks.create("carrier")
	cargo.visible=false
	add_child(cargo)

func make_foe(id:int,model:String="dart"):
	var root=Node3D.new()
	root.name="Foe_%s"%id
	var body=stacks.create(model)
	var silhouette=MeshInstance3D.new()
	silhouette.mesh=body.mesh
	silhouette.scale=Vector3.ONE*1.066
	silhouette.material_override=ink
	silhouette.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(silhouette)
	root.add_child(body)
	add_child(root)
	foes[id]={"node":root,"paint":body.material_override,"outline":silhouette,"model":model}

func sync(battle,cam:Camera3D):
	if battle==null or cam==null:return
	last_time=float(battle.time)
	cargo.visible=not battle.escort.is_empty()
	if cargo.visible:
		cargo.global_transform=Transform3D(battle.escort.basis,battle.escort.pos)
		cargo.material_override.set_shader_parameter("hit_flash",clampf(battle.escort.flash/.12,0.,1.))
	var live={}
	for foe in battle.foes:
		var id=int(foe.get("id",-1))
		if id<0:continue
		live[id]=true
		var model="raven" if foe.get("raven",false) else {"ace":"crown","hunter":"hunter","raider":"raider"}.get(foe.role,"dart")
		if foes.has(id) and foes[id].model!=model:
			foes[id].node.queue_free()
			foes.erase(id)
		if not foes.has(id):make_foe(id,model)
		var v:Dictionary=foes[id]
		var node:Node3D=v.node
		node.global_position=foe.get("pos",Vector3.ZERO)
		node.global_basis=foe.get("basis",Basis.IDENTITY)
		# A small compensating scale keeps distant rivals readable without popping.
		var distance=cam.global_position.distance_to(node.global_position)
		var aim_scale=1.07+smoothstep(135.,780.,distance)*.72
		if foe.role=="ace":aim_scale*=1.34
		node.scale=Vector3.ONE*aim_scale
		v.outline.global_position=node.global_position+(node.global_position-cam.global_position).normalized()*4.*aim_scale
		var paint:ShaderMaterial=v.paint
		paint.set_shader_parameter("hit_flash",clampf(float(foe.get("flash",0.))/.12,0.,1.))
		paint.set_shader_parameter("damage",clampf(1.-foe.hp/foe.maxhp,0.,1.))
	for id in foes.keys():
		if not live.has(id):
			foes[id].node.queue_free()
			foes.erase(id)
	build_effects(battle,cam)
	var keep={}
	for fx in battle.bursts:
		if fx.kind!="kill":continue
		keep[fx.id]=true
		if not explosions.has(fx.id):
			explosions[fx.id]=make_blast()
		var node:Sprite3D=explosions[fx.id]
		node.global_position=fx.pos+Vector3.UP*fx.age*10.
		node.global_basis=cam.global_basis
		var d=cam.global_position.distance_to(node.global_position)
		node.pixel_size=clampf(d*.0058,.13,1.87)
		node.frame=mini(15,int(16.*pow(fx.age/1.65,.82)))
		node.modulate.a=(1.-smoothstep(.76,1.52,fx.age))*smoothstep(18.,56.,d)
	for id in explosions.keys():
		if not keep.has(id):
			explosions[id].queue_free()
			explosions.erase(id)

func make_blast()->Sprite3D:
	var sprite=Sprite3D.new()
	sprite.texture=blast
	sprite.hframes=4
	sprite.vframes=4
	sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded=false
	sprite.double_sided=true
	add_child(sprite)
	return sprite

# Compile under the opaque sea. Web spreads these combat-only materials
# across title frames, avoiding a synchronous stall on the main menu.
func warmup(cam:Camera3D,part:int=-1):
	var under=Vector3(0.,-72.,1640.)
	if part in [-1,0]:
		make_foe(0)
		foes[0].node.global_position=under
	if part in [-1,1]:
		explosions[0]=make_blast()
		explosions[0].global_position=under
		explosions[0].pixel_size=.55
	if part in [-1,2]:
		effects_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		add_billboard(under,cam,14.,IVORY)
		effects_mesh.surface_end()
	await RenderingServer.frame_post_draw
	# A sortie can start before the frame completes. Never clear live effects.
	if foes.has(0):
		foes[0].node.queue_free()
		foes.erase(0)
	if explosions.has(0):
		explosions[0].queue_free()
		explosions.erase(0)
	if part in [-1,2] and last_time<0.:effects_mesh.clear_surfaces()

func build_effects(battle,cam:Camera3D):
	effects_mesh.clear_surfaces()
	for i in range(battle.missiles.size(),rockets.size()):rockets[i].visible=false
	if battle.shots.is_empty() and battle.missiles.is_empty() and battle.bursts.is_empty():
		var smoke=false
		for foe in battle.foes:
			if foe.hp<53.:smoke=true
		if not smoke:return
	effects_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for shot in battle.shots:
		var velocity:Vector3=shot.get("vel",Vector3.FORWARD)
		var direction=velocity.normalized()
		var end:Vector3=shot.get("pos",Vector3.ZERO)
		var hostile=bool(shot.hostile)
		var range_m=cam.global_position.distance_to(end)
		var width=clampf(range_m*.0033,.36,2.5)
		var length=minf(shot.age*velocity.length(),29. if hostile else 40.)
		var tail=end-direction*length
		if range_m<14.:width=.003
		var glow=Color("ff3f1c") if hostile else Color("ff9a21")
		add_ribbon(tail,end,cam,width*1.9,glow,.90)
		add_ribbon(tail.lerp(end,.25),end,cam,width,Color("ffe4bc") if hostile else Color("fffbd7"),1.)
		add_billboard(end,cam,width*1.25,Color("ffae43") if hostile else Color("fffbd7"))
	for index in battle.missiles.size():
		var missile=battle.missiles[index]
		var pos:Vector3=missile.get("pos",Vector3.ZERO)
		var vel:Vector3=missile.get("vel",Vector3.FORWARD)
		var forward=vel.normalized()
		var size=clampf(cam.global_position.distance_to(pos)*.004,1.,3.2)
		if index==rockets.size():
			rockets.append(stacks.create("missile"))
			add_child(rockets[index])
		var axis=Vector3.RIGHT if absf(forward.y)>.98 else Vector3.UP
		var rocket=rockets[index]
		rocket.visible=cam.global_position.distance_squared_to(pos)>100.
		rocket.global_transform=Transform3D(Basis.looking_at(forward,axis).scaled(Vector3.ONE*size),pos)
		var flare=pos-forward*(5.15*size)
		var right=cam.global_basis.x*size
		var up=cam.global_basis.y*size
		add_quad(flare-up*2.,flare+right*2.,flare+up*2.,flare-right*2.,Color("ff751e"))
		add_billboard(flare,cam,.88*size,Color("fff8ac"))
		var path:Array=missile.trail
		# Sample the path at 30Hz for the ribbon. Always include its last point.
		for i in range(1+(path.size()%2),path.size(),2):
			var a:Vector3=path[maxi(0,i-2)]
			var b:Vector3=path[i]
			var fade=float(i)/maxf(1.,path.size()-1.)
			var thick=clampf(cam.global_position.distance_to(a)*.004,.5,2.8)
			var smoke=Color("ffeacb").lerp(Color("ffb348"),smoothstep(.73,1.,fade))
			if missile.target<0:smoke=Color("ff453b")
			add_ribbon(a,b,cam,thick*(1.78-fade*.84),smoke,fade*.89)
	for foe in battle.foes:
		if float(foe.get("hp",100.))<53.:
			var pos:Vector3=foe.get("pos",Vector3.ZERO)
			for n in 3:
				var pulse=fposmod(last_time*.95+n*.37+int(foe.get("id",0))*.11,1.)
				var local=Vector3(sin(pulse*17.+n)*1.7,2.2+pulse*4.,cos(pulse*11.-n)*1.7)
				add_billboard(pos+foe.get("basis",Basis.IDENTITY)*local,cam,.7+pulse*1.6,Color(SMOKE,.22*(1.-pulse)))
	for burst in battle.bursts:
		var age=float(burst.get("age",0.))
		var kind=str(burst.get("kind","hit"))
		var pos:Vector3=burst.get("pos",Vector3.ZERO)
		if kind=="kill":
			var f=clampf(age/1.65,0.,1.)
			for n in 12:
				var seed=float(n*41+int(burst.id)*7)
				var radial=Vector3(sin(seed),sin(seed*1.73)*.62,cos(seed*.77)).normalized()
				var q=pos+radial*(8.+sqrt(f)*42.)+Vector3.DOWN*27.*f*f
				add_ribbon(q-radial*(13.-10.*f),q,cam,.68,Color("ffb44a"),.94*(1.-f))
				add_billboard(q,cam,.94,Color(INK,1.-f))
		else:
			var life=.32 if kind=="hit" else .55
			var f=clampf(age/life,0.,1.)
			add_billboard(pos,cam,1.6+f*1.8,Color(1.,.81,.32,.54*(1.-f)))
			for n in 4:
				var radial=Vector3(sin(n*2.4+int(burst.get("id",0))),cos(n*1.7)*.5,sin(n*1.1)).normalized()
				add_ribbon(pos+radial*f*2.,pos+radial*(2.+f*8.),cam,.18,Color("fff1a0",.8*(1.-f)),.5)
	effects_mesh.surface_end()

func add_ribbon(a:Vector3,b:Vector3,cam:Camera3D,width:float,col:Color,alpha:float):
	var middle=(a+b)*.5
	var side=(b-a).cross(cam.global_position-middle).normalized()*width
	if side.length_squared()<.0001:side=cam.global_basis.x*width
	add_quad(a-side,a+side,b+side,b-side,Color(col, col.a*alpha))

func add_billboard(pos:Vector3,cam:Camera3D,radius:float,col:Color):
	var right=cam.global_basis.x*radius
	var up=cam.global_basis.y*radius
	add_quad(pos-right-up,pos+right-up,pos+right+up,pos-right+up,col)

func add_quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
	effects_mesh.surface_set_color(col);effects_mesh.surface_add_vertex(a)
	effects_mesh.surface_set_color(col);effects_mesh.surface_add_vertex(b)
	effects_mesh.surface_set_color(col);effects_mesh.surface_add_vertex(c)
	effects_mesh.surface_set_color(col);effects_mesh.surface_add_vertex(a)
	effects_mesh.surface_set_color(col);effects_mesh.surface_add_vertex(c)
	effects_mesh.surface_set_color(col);effects_mesh.surface_add_vertex(d)

func clear():
	cargo.visible=false
	for rocket in rockets:rocket.visible=false
	for id in foes.keys():
		foes[id].node.queue_free()
	foes.clear()
	for sprite in explosions.values():sprite.queue_free()
	explosions.clear()
	effects_mesh.clear_surfaces()
	last_time=-1.
