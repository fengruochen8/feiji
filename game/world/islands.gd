extends Node3D
var heights:PackedFloat32Array
var land:ShaderMaterial
var clouds:ShaderMaterial
var sea:ShaderMaterial
var theme_materials:Array[ShaderMaterial]=[]
var theme_id=0

func _ready():
	heights=FileAccess.get_file_as_bytes("res://world/height.bin").to_float32_array()
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	clouds=ShaderMaterial.new()
	clouds.shader=preload("res://world/sunset.gdshader")
	clouds.set_shader_parameter("vapor",preload("res://world/vapor.png"))
	clouds.set_shader_parameter("ply_vapor",preload("res://world/ply_vapor.png"))
	theme_materials.append(clouds)
	env.sky.sky_material=clouds
	env.sky.radiance_size=Sky.RADIANCE_SIZE_32
	env.sky.process_mode=Sky.PROCESS_MODE_REALTIME
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED
	var node=WorldEnvironment.new()
	node.environment=env
	add_child(node)
	sea=ShaderMaterial.new()
	sea.shader=preload("res://world/bay.gdshader")
	sea.set_shader_parameter("air",preload("res://world/air.png"))
	sea.set_shader_parameter("shore",preload("res://world/lagoon.png"))
	theme_materials.append(sea)
	var plane=MeshInstance3D.new()
	plane.mesh=PlaneMesh.new()
	plane.mesh.size=Vector2(50000,50000)
	plane.material_override=sea
	add_child(plane)
	land=ShaderMaterial.new()
	land.shader=preload("res://world/hills.gdshader")
	land.set_shader_parameter("shade",preload("res://world/shade.png"))
	land.set_shader_parameter("air",preload("res://world/air.png"))
	theme_materials.append(land)
	read_batches("res://world/islands.bin",land,false)
	var far=land.duplicate()
	far.set_shader_parameter("backdrop",true)
	theme_materials.append(far)
	read_batches("res://world/horizon.bin",far,true)
	set_theme_id(0)

# 0 is the familiar sunset bay.  1 is the clear snow ridge.  2 is moonlit
# night.  The meshes and textures remain shared, only palette uniforms change.
func set_theme_id(id:int):
	theme_id=clampi(id,0,2)
	for material in theme_materials:
		material.set_shader_parameter("theme_id",float(theme_id))

func read_batches(path:String,m:Material,far:bool):
	var file=FileAccess.open(path,FileAccess.READ)
	var batch_id=0
	var foliage=ShaderMaterial.new()
	foliage.shader=preload("res://world/grove.gdshader")
	# 8x8 cells intentionally match the old atlas/mesh encoding.  The texture is
	# baked offline by dev/ply/land.mjs with Ply2D; no runtime tree animation is
	# introduced, which keeps low-altitude flight free of foliage shimmer.
	foliage.set_shader_parameter("atlas",preload("res://world/ply_grove.png"))
	theme_materials.append(foliage)
	while file.get_position()<file.get_length():
		var n=file.get_32()
		var ni=file.get_32()
		var verts:PackedVector3Array=bytes_to_var(PackedByteArray([TYPE_PACKED_VECTOR3_ARRAY,0,0,0])+int_buffer(n)+file.get_buffer(n*12))
		var cols:PackedColorArray=bytes_to_var(PackedByteArray([TYPE_PACKED_COLOR_ARRAY,0,0,0])+int_buffer(n)+file.get_buffer(n*16))
		var inds=file.get_buffer(ni*4).to_int32_array()
		var arr=[]
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=verts
		arr[Mesh.ARRAY_INDEX]=inds
		arr[Mesh.ARRAY_COLOR]=cols
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		var p=MeshInstance3D.new()
		p.mesh=mesh
		p.material_override=m
		p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if batch_id>0 and not far:
			p.material_override=foliage
			p.extra_cull_margin=92.
			p.visibility_range_end=4500.
		add_child(p)
		batch_id+=1

func int_buffer(n:int)->PackedByteArray:
	var b=PackedByteArray()
	b.resize(4)
	b.encode_u32(0,n)
	return b

func height_at(x:float,z:float)->float:
	return maxf(0.,surface(x,z))

# Sample the same diagonal as the actual terrain triangles.
func surface(x:float,z:float)->float:
	var xx=clampf(x/40.+192.,0.,383.999)
	var zz=clampf(z/40.+192.,0.,383.999)
	var i=int(zz)*385+int(xx)
	var a=xx-int(xx)
	var b=zz-int(zz)
	if a+b<1.:
		return heights[i]*(1.-a-b)+heights[i+1]*a+heights[i+385]*b
	return heights[i+386]*(a+b-1.)+heights[i+1]*(1.-b)+heights[i+385]*(1.-a)
