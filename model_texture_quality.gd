extends Node
## Swap only texture resources, preserving shared materials, UVs, meshes,
## alpha modes, animation rigs and collision. Stream upgrades in small batches.
const SLOTS:=[&"albedo_texture",&"normal_texture",&"ao_texture",&"roughness_texture",&"metallic_texture",&"emission_texture"]
var enabled:=false
var upgrades:Dictionary={}
var meshes:Array[WeakRef]=[]
var seen:Dictionary={}
var jobs:Dictionary={}
var applied:Dictionary={}
var switched:=0
var source_paths:Dictionary={}
var tick:=0

func _ready()->void:
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/model-textures-hd.json"))
	if parsed is Dictionary:upgrades=parsed
	get_tree().node_added.connect(queue_mesh)
	set_process(false)

func set_hd(value:bool)->void:
	if enabled==value:return
	enabled=value
	if enabled:
		for n:Node in get_parent().find_children("*","MeshInstance3D",true,false):queue_mesh(n)
		set_process(true)
	else:
		meshes.clear()
		seen.clear()
		source_paths.clear()
		jobs.clear()
		restore()
		set_process(false)

func queue_mesh(node:Node)->void:
	if enabled and node is MeshInstance3D and node.mesh and get_parent().is_ancestor_of(node):
		meshes.append(weakref(node))
		set_process(true)

func index_mesh(mesh:MeshInstance3D)->void:
	if not mesh or not mesh.mesh:return
	for i in mesh.mesh.get_surface_count():
		var material:=mesh.get_active_material(i) as StandardMaterial3D
		if not material:continue
		var id:=material.get_instance_id()
		if seen.has(id):continue
		var ref:WeakRef=weakref(material)
		seen[id]=ref
		for prop:StringName in SLOTS:
			var tex:=material.get(prop) as Texture2D
			if not tex:continue
			var hd:String=upgrades.get(tex.resource_path,"")
			if hd.is_empty():continue
			if not jobs.has(hd):jobs[hd]=[]
			jobs[hd].append([ref,prop,tex.resource_path])

func _process(_dt:float)->void:
	# Clear identifiers for retired sectors without holding their materials alive.
	tick+=1
	if tick%300==0:
		for id in seen.keys():
			if not seen[id].get_ref():seen.erase(id)
		for id in applied.keys():
			if not applied[id][0].get_ref():applied.erase(id)
	var started:=Time.get_ticks_usec()
	for _i in 28:
		if meshes.is_empty() or Time.get_ticks_usec()-started>1300:break
		index_mesh(meshes.pop_back().get_ref())
	# Godot's global threaded loader is already used for sector scenes. Stage
	# one compressed atlas per frame here instead of adding another set of
	# worker-pool requests during a sector transition or preset switch.
	if enabled and not jobs.is_empty() and Time.get_ticks_usec()-started<=2400:
		var path:String=jobs.keys()[0]
		var tex:=load(path) as Texture2D
		if tex:apply_texture(path,tex)
		jobs.erase(path)
	if jobs.is_empty() and meshes.is_empty():set_process(false)

func apply_texture(path:String,hd:Texture2D)->void:
	for row:Array in jobs.get(path,[]):
		var material:StandardMaterial3D=row[0].get_ref()
		if not material:continue
		var prop:StringName=row[1]
		var current:=material.get(prop) as Texture2D
		if not current or current.resource_path!=row[2]:continue
		var id:=material.get_instance_id()
		if not applied.has(id):applied[id]=[row[0],{},material.texture_filter]
		applied[id][1][prop]=current
		material.set(prop,hd)
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		source_paths[row[2]]=hd.get_size()
		switched+=1

func restore()->void:
	for entry:Array in applied.values():
		var material:StandardMaterial3D=entry[0].get_ref()
		if not material:continue
		for prop in entry[1]:material.set(prop,entry[1][prop])
		material.texture_filter=entry[2]
	applied.clear()

func _exit_tree()->void:
	restore()
