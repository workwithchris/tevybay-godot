extends RefCounted
## Per-instance overrides for explicitly identified, non-atlased paint, glass and tyres.
const PAINT_NAMES := ["paint_body","paint"]
const GLASS_NAMES := ["glass"]
const TYRE_NAMES := ["tire","tyre","rubber"]
var enabled:=false
var micro_detail:=false
var detail_maps:RefCounted
var last_wet:=-1
var applied:Dictionary={}
var materials:Array[Array]=[]

func configure(on:bool,vehicles:Array[CharacterBody3D])->void:
	enabled=on
	if on:
		for body:CharacterBody3D in vehicles:
			attach_vehicle(body)
		return
	for group:Array in applied.values():
		for row:Array in group:
			var instance:MeshInstance3D=row[0].get_ref()
			if is_instance_valid(instance):instance.set_surface_override_material(row[1],row[2])
	applied.clear()
	materials.clear()
	last_wet=-1

func attach_vehicle(body:CharacterBody3D)->void:
	if not enabled or not is_instance_valid(body):return
	var id:=body.get_instance_id()
	if applied.has(id):return
	var path:=str(body.get_meta("vehicle_asset","")).to_lower()
	if not ("sedan" in path or "estate" in path or "kei" in path or "coupe" in path):return
	var group:Array=[]
	# Share tuned copies between surfaces of the same vehicle without changing the import resource.
	var copies:Dictionary={}
	for node:MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		if node.mesh==null or node.material_override!=null:continue
		for i in node.mesh.get_surface_count():
			var source:=node.get_active_material(i) as StandardMaterial3D
			if source==null:continue
			var key:=source.resource_name.to_lower()
			var kind:=0 if key in PAINT_NAMES else (1 if key in GLASS_NAMES else (2 if key in TYRE_NAMES else -1))
			if kind<0:continue
			var copy:StandardMaterial3D=copies.get(source)
			if copy==null:
				copy=source.duplicate()
				if kind==1:
					# Only imported transparent glass gets a depth prepass.
					if source.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA:
						copy.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
					copy.roughness=.12
					copy.albedo_color=source.albedo_color*Color(.93,.97,1.0,1.0)
				else:
					if kind==0 and micro_detail:
						if detail_maps==null:detail_maps=preload("res://graphics_surface_detail.gd").new()
						if detail_maps.apply_to(copy,"paint",12.0):
							# The override is disposable; only shared textures are retained.
							detail_maps.forget(copy)
					materials.append([weakref(body),copy,kind,source.roughness])
				copies[source]=copy
			group.append([weakref(node),i,node.get_surface_override_material(i)])
			node.set_surface_override_material(i,copy)
	if not group.is_empty():
		applied[id]=group
		var amount:=maxi(0,last_wet)
		last_wet=-1
		update(amount/12.0)
		var retire:=_retire.bind(id)
		if not body.tree_exiting.is_connected(retire):body.tree_exiting.connect(retire,CONNECT_ONE_SHOT)

func _retire(id:int)->void:
	applied.erase(id)
	for i in range(materials.size()-1,-1,-1):
		var body:Node=materials[i][0].get_ref()
		if not is_instance_valid(body) or body.get_instance_id()==id:materials.remove_at(i)

func update(wetness:float)->void:
	if not enabled:return
	var amount:=roundi(clampf(wetness,0.0,1.0)*12.0)
	if amount==last_wet:return
	last_wet=amount
	var wet:=float(amount)/12.0
	for row:Array in materials:
		var copy:StandardMaterial3D=row[1]
		if row[2]==0:
			copy.clearcoat_enabled=true
			copy.clearcoat=.65
			copy.clearcoat_roughness=lerpf(.27,.12,wet)
			copy.roughness=clampf(float(row[3]),.35,.55)
		else:
			copy.roughness=lerpf(.87,.66,wet)
