extends Node3D
const LIMIT:=40
const NEAR:=128.0
const FAR:=385.0
var enabled:=false
var info:Dictionary={}
var sites:Dictionary={}
var switched:Dictionary={}
var batches:Dictionary={}
var wait:=0.0

func configure(on:bool)->void:
	if enabled==on:return
	enabled=on
	if on:
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/graphics-tree-lod/frames.json"))
		if data is Dictionary:info=data
	else:
		for id:int in switched.keys():restore(id)
		for batch:MultiMeshInstance3D in batches.values():batch.hide()
		sites.clear()

func add_lot(lot:Node)->void:
	if not enabled or not lot is Node3D or lot is MeshInstance3D or lot.get_child_count()==0:return
	var tree:=lot.get_child(0) as Node3D
	if not tree:return
	var kind:=tree.scene_file_path.get_file().get_basename()
	if not info.has(kind) or sites.has(tree.get_instance_id()) or not tree.visible:return
	var box:=AABB()
	for part:MeshInstance3D in tree.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:continue
		var a:=part.global_transform*part.get_aabb()
		box=a if not box.has_volume() else box.merge(a)
	if not box.has_volume():return
	var base:=box.get_center()
	base.y=box.position.y
	sites[tree.get_instance_id()]=[weakref(tree),kind,base,box.size.y]

func restore(id:int)->void:
	var node:Node3D=switched[id].get_ref()
	if is_instance_valid(node):node.show()
	switched.erase(id)

func make(kind:String)->MultiMeshInstance3D:
	var atlas:=load("res://assets/graphics-tree-lod/"+kind+".png") as Texture2D
	if not atlas:return null
	var shader:=ShaderMaterial.new()
	shader.shader=preload("res://graphics_tree_atlas.gdshader")
	shader.set_shader_parameter("frames",atlas)
	var pivot:=MultiMeshInstance3D.new()
	pivot.material_override=shader
	pivot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var proxy:=QuadMesh.new()
	proxy.size=Vector2.ONE
	proxy.center_offset=Vector3(0,.5,0)
	var group:=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.use_custom_data=true
	group.mesh=proxy
	group.instance_count=LIMIT
	group.visible_instance_count=0
	pivot.multimesh=group
	add_child(pivot)
	batches[kind]=pivot
	return pivot

func step(eye:Vector3,nightness:float,dt:float)->void:
	if not enabled:return
	wait-=dt
	if wait>0:return
	wait=.10
	var next:Dictionary={}
	var counts:Dictionary={}
	for id:int in sites.keys():
		var row:Array=sites[id]
		var tree:Node3D=row[0].get_ref()
		if not is_instance_valid(tree):
			sites.erase(id)
			switched.erase(id)
			continue
		var base:Vector3=row[2]
		var delta:=eye-base
		var distance:=Vector2(delta.x,delta.z).length()
		if distance>FAR or distance<(NEAR-7.0 if switched.has(id) else NEAR):continue
		var kind:String=row[1]
		var index:int=counts.get(kind,0)
		if index>=LIMIT:continue
		var pivot:MultiMeshInstance3D=batches.get(kind)
		if not pivot:pivot=make(kind)
		if not pivot:continue
		var yaw:=atan2(delta.x,delta.z)
		var source_yaw:=atan2(tree.global_basis.z.x,tree.global_basis.z.z)
		var angle:=posmod(roundi(fposmod(yaw-source_yaw,TAU)*8.0/TAU),8)
		var tile:Array=info[kind]
		var scale:=float(row[3])/float(tile[2])
		var dim:=Vector3(tile[0]*scale,tile[1]*scale,1)
		base.y-=dim.y*float(tile[3])
		pivot.multimesh.set_instance_transform(index,Transform3D(Basis(Vector3.UP,yaw).scaled_local(dim),base))
		pivot.multimesh.set_instance_custom_data(index,Color(float(angle)/7.0,0,0,0))
		counts[kind]=index+1
		next[id]=true
		if not switched.has(id):
			switched[id]=row[0]
			tree.hide()
	for id:int in switched.keys():
		if not next.has(id):restore(id)
	for kind:String in batches:
		var pivot:MultiMeshInstance3D=batches[kind]
		var n:int=counts.get(kind,0)
		pivot.multimesh.visible_instance_count=n
		pivot.visible=n>0
		if n:pivot.material_override.set_shader_parameter("night",nightness)
