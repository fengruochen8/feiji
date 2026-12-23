extends RefCounted
## Perspective sprite stacks. Every fragment samples the actual Ply2D PNG.
## The companion surface file only stores the visible boundaries of the layers.
## It has no baked paint, lighting or angles. Geometry is shared by a squadron.

const Paint = preload("res://ply/stack.gdshader")
const DIR = "res://ply/"
var library := {}

func _array(file:FileAccess,kind:int,count:int,stride:int):
	var header=PackedByteArray([0,0,0,0,0,0,0,0])
	header.encode_u32(0,kind)
	header.encode_u32(4,count)
	return bytes_to_var(header+file.get_buffer(count*stride))

func prepare(model:String):
	if library.has(model):return
	var data=JSON.parse_string(FileAccess.get_file_as_string(DIR+model+".stack.json"))
	assert(data.format=="ply2d-stack/1" and data.name==model)
	var strip=load(DIR+str(data.files.slices)) as Texture2D
	var dim=data.size
	assert(strip.get_width()==int(dim[0]*dim[2]) and strip.get_height()==int(dim[1]))
	var config=data.godot
	var file=FileAccess.open(DIR+str(config.surface),FileAccess.READ)
	var n=file.get_32()
	assert(n==int(config.quads)*4 and file.get_length()==4+30*n)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=_array(file,TYPE_PACKED_VECTOR3_ARRAY,n,12)
	arrays[Mesh.ARRAY_NORMAL]=_array(file,TYPE_PACKED_VECTOR3_ARRAY,n,12)
	arrays[Mesh.ARRAY_INDEX]=_array(file,TYPE_PACKED_INT32_ARRAY,n*3/2,4)
	var surface=ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var paint=ShaderMaterial.new()
	paint.shader=Paint
	paint.set_shader_parameter("slices",strip)
	paint.set_shader_parameter("grid",Vector3(dim[0],dim[2],dim[1]))
	var o=config.origin
	paint.set_shader_parameter("grid_origin",Vector3(o[0],o[1],o[2]))
	paint.set_shader_parameter("unit",float(config.unit))
	paint.set_shader_parameter("player",model in ["stormwing","rails","pods"])
	library[model]=[surface,paint]

func create(model:String)->MeshInstance3D:
	prepare(model)
	var part=MeshInstance3D.new()
	part.name=model
	part.mesh=library[model][0]
	# Shared meshes and strips, separate hit, livery and upgrade parameters.
	part.material_override=library[model][1].duplicate()
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
