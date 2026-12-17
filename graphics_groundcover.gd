extends RefCounted
## Reuse two original Tevy meshes as a maximum of two batches per terrain tile.
const SOURCES:=["res://assets/world/grazed-grass-tussock.glb","res://assets/world/red-oat-grass-clump.glb"]
const SHADER:=preload("res://graphics_groundcover.gdshader")
const MAX_SECTORS:=5
var active:=false
var clock:=0.0
var rows:Dictionary={}
var variants:Array[Dictionary]=[]
var mounted:Dictionary={}
var stream:Node3D
var last_wind:=-1

func bind(world_stream:Node3D)->void:
	stream=world_stream

func configure(on:bool)->void:
	if active==on:return
	active=on
	if not active:
		for key:Vector2i in mounted.keys():_drop(key)
		return
	if rows.is_empty():
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/graphics-groundcover.json"))
		if data is Dictionary:rows=data
	if variants.is_empty():
		for path:String in SOURCES:
			var template:PackedScene=load(path)
			var model:Node3D=template.instantiate() if template else null
			if not model:
				variants.append({})
				continue
			var mesh:MeshInstance3D=model as MeshInstance3D
			if not mesh:
				var found:=model.find_children("*","MeshInstance3D",true,false)
				if not found.is_empty():mesh=found[0]
			if mesh and mesh.mesh and mesh.mesh.get_surface_count()==1:
				var source:=mesh.get_active_material(0) as StandardMaterial3D
				if source and source.albedo_texture:
					var mat:=ShaderMaterial.new()
					mat.shader=SHADER
					mat.set_shader_parameter("leaves",source.albedo_texture)
					var shade:=Color(.48,.57,.36) if "grazed" in path else Color(.70,.65,.45)
					mat.set_shader_parameter("leaf_tint",source.albedo_color*shade)
					mat.set_shader_parameter("blade_base",mesh.get_aabb().position.y)
					mat.set_shader_parameter("blade_height",mesh.get_aabb().size.y)
					mat.set_shader_parameter("bend",mesh.get_aabb().size.y*.26)
					var native:=mesh.transform
					native.origin.y-=(native*mesh.get_aabb()).position.y
					variants.append({"mesh":mesh.mesh,"mat":mat,"native":native})
				else:variants.append({})
			else:variants.append({})
			model.free()

func _drop(key:Vector2i)->void:
	var current:Node3D=mounted.get(key)
	if is_instance_valid(current):
		if current.get_parent():current.get_parent().remove_child(current)
		current.queue_free()
	mounted.erase(key)

func step(focus:Vector3,wet:float,dt:float)->void:
	if not active:return
	clock+=dt
	if clock<.14:return
	clock=0.0
	var wind:=roundi(clampf(wet,0.0,1.0)*10)
	if wind!=last_wind:
		for r:Dictionary in variants:
			if not r.is_empty():r.mat.set_shader_parameter("wind",.25+.65*float(wind)/10.0)
		last_wind=wind
	var p:=Vector2(focus.x,focus.z)
	var candidates:Array=[]
	for key:Vector2i in stream.active:
		var key_name:="%d_%d" % [key.x,key.y]
		if not rows.has(key_name):continue
		var d:=p.distance_to(Vector2(key)*100.0+Vector2.ONE*50.0)
		if d<111.0:candidates.append([d,key,key_name])
	candidates.sort_custom(func(a:Array,b:Array)->bool:return a[0]<b[0])
	var near:Dictionary={}
	for candidate:Array in candidates.slice(0,MAX_SECTORS):near[candidate[1]]=candidate[2]
	for key:Vector2i in mounted.keys():
		if not near.has(key) or not is_instance_valid(mounted[key]):_drop(key)
	for key:Vector2i in near:
		if mounted.has(key):continue
		var node:=_batch(rows[near[key]])
		stream.active[key].add_child(node)
		mounted[key]=node
		break # never upload more than one sector of matrices per step

func _batch(points:Array)->Node3D:
	var node:=Node3D.new()
	node.name="GroundcoverPreview"
	for species in variants.size():
		var data:=variants[species]
		if data.is_empty():continue
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=data.mesh
		var group:=points.filter(func(row:Array)->bool:return int(row[5])==species)
		if group.is_empty():continue
		batch.instance_count=group.size()
		var native:Transform3D=data.native
		for i in group.size():
			var r:Array=group[i]
			var size:float=r[4]/100.0
			var placement:=Transform3D(Basis(Vector3.UP,TAU*r[3]/255.0).scaled(Vector3.ONE*size),Vector3(r[0],r[1]-.014,r[2]))
			batch.set_instance_transform(i,placement*native)
		var visible:=MultiMeshInstance3D.new()
		visible.multimesh=batch
		visible.material_override=data.mat
		visible.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visible.visibility_range_end=86.0
		visible.visibility_range_end_margin=12.0
		visible.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		node.add_child(visible)
	return node
