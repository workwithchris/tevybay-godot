extends RefCounted
## Only original leaf surfaces and only within the existing scenery radius.
const LEAF_NAMES:=["olive_leaves_lod1","olive_leaves_lod2","pine_needles_lod1","pine_needles_lod2"]
var enabled:=false
var materials:Dictionary={}
var active:Dictionary={}
var clock:=0.0
var update_wait:=0.0
var current_gust:=.28

func configure(on:bool)->void:
	if enabled==on:return
	enabled=on
	if on:return
	for id:int in active.keys():
		var row:Array=active[id]
		var node:MeshInstance3D=row[0].get_ref()
		if not is_instance_valid(node):continue
		node.extra_cull_margin=row[1]
		for entry:Array in row[2]:node.set_surface_override_material(entry[0],entry[1])
	active.clear()
	materials.clear()

func apply(lot:Node)->void:
	if not enabled or not lot is Node3D or lot is MeshInstance3D or lot.get_child_count()==0:return
	var model:Node=lot.get_child(0)
	var family:=model.scene_file_path.get_file().get_basename()
	var cloth:bool=family=="crimson-hanging-banner"
	if not cloth and family not in ["olive-tree","scots-pine"]:return
	for leaf:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not leaf.mesh or leaf.material_override!=null:continue
		var id:=leaf.get_instance_id()
		if active.has(id):continue
		var overrides:Array=[]
		var aabb:=leaf.global_transform*leaf.get_aabb()
		if aabb.size.y<.1:continue
		for i in leaf.mesh.get_surface_count():
			var mat:=leaf.get_active_material(i) as StandardMaterial3D
			if not mat or (mat.resource_name not in LEAF_NAMES and not (cloth and mat.resource_name=="banner_blank_2")) or not mat.albedo_texture:continue
			if not materials.has(mat):materials[mat]=build(mat,cloth)
			overrides.append([i,leaf.get_surface_override_material(i)])
			leaf.set_surface_override_material(i,materials[mat])
		if overrides.is_empty():continue
		active[id]=[weakref(leaf),leaf.extra_cull_margin,overrides]
		leaf.extra_cull_margin+=.30
		leaf.set_instance_shader_parameter("canopy_band",Vector2(aabb.position.y,1.0/aabb.size.y))
		var clear:=_retire.bind(id)
		leaf.tree_exiting.connect(clear,CONNECT_ONE_SHOT)

func _retire(id:int)->void:
	active.erase(id)

func build(orig:StandardMaterial3D,cloth:bool)->ShaderMaterial:
	var variant:=ShaderMaterial.new()
	variant.shader=preload("res://graphics_banner_wind.gdshader") if cloth else preload("res://graphics_tree_wind.gdshader")
	variant.set_shader_parameter("leaf_color",orig.albedo_texture)
	variant.set_shader_parameter("leaf_normal",orig.normal_texture)
	variant.set_shader_parameter("use_normal",orig.normal_enabled and orig.normal_texture!=null)
	variant.set_shader_parameter("tint",orig.albedo_color)
	if not cloth:variant.set_shader_parameter("cutoff",orig.alpha_scissor_threshold)
	variant.set_shader_parameter("gust",current_gust)
	variant.set_shader_parameter("wind_time",clock)
	return variant

func step(dt:float,wet:float,cold:float)->void:
	if not enabled:return
	clock=fposmod(clock+dt,3600.0)
	current_gust=lerpf(current_gust,clampf(.28+wet*.57+cold*.18,.0,1.0),minf(dt*1.2,1.0))
	update_wait-=dt
	if update_wait>0.0:return
	update_wait=1.0/32.0
	for finish:ShaderMaterial in materials.values():
		finish.set_shader_parameter("gust",current_gust)
		finish.set_shader_parameter("wind_time",clock)
