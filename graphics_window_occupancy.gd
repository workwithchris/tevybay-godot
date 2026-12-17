extends RefCounted
## Patterned but atlas-authored emission. Never emits outside source-lit windows.
const FAMILIES:={"office-tower":"office_far","apartment-block":"apartment_far"}
var active:=false
var originals:Array[Array]=[]
var materials:Dictionary={}
var atlas:Dictionary={}
var phase:=-1.0
var tick:=0.0

func configure(on:bool)->void:
	if active==on:return
	active=on
	if on:return
	for record:Array in originals:
		var mesh:MeshInstance3D=record[0].get_ref()
		if is_instance_valid(mesh):mesh.set_surface_override_material(record[1],record[2])
	originals.clear()
	materials.clear()
	atlas.clear()
	phase=-1.0

func mount_sites(sites:Array,sector_pos:Vector3)->int:
	if not active:return 0
	var applied:=0
	for site:Node in sites:
		if not site is Node3D or site.get_child_count()==0:continue
		var model:Node3D=site.get_child(0) as Node3D
		if not model:continue
		var family:=model.scene_file_path.get_file().get_basename()
		if not FAMILIES.has(family):continue
		var position_key:Vector3=sector_pos+site.position
		var style:=posmod(int(floorf(position_key.x))*31+int(floorf(position_key.z))*113,3)
		for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if not node.mesh:continue
			for i:int in node.mesh.get_surface_count():
				var source:=node.get_active_material(i) as StandardMaterial3D
				if source==null or source.resource_name!=FAMILIES[family] or source.has_meta("window_variant"):continue
				var finish:=_variant(source,family,style)
				if finish:
					originals.append([weakref(node),i,node.get_surface_override_material(i)])
					node.set_surface_override_material(i,finish)
					applied+=1
	return applied

func _variant(source:StandardMaterial3D,family:String,style:int)->StandardMaterial3D:
	var key:="%s:%s" % [source.get_instance_id(),style]
	if materials.has(key):return materials[key]
	var texture_key:="%s-%d" % [family,style]
	if not atlas.has(texture_key):
		var file:="res://assets/night-windows/"+texture_key+".png"
		if not ResourceLoader.exists(file):return null
		atlas[texture_key]=load(file)
	var finish:StandardMaterial3D=source.duplicate()
	finish.emission_enabled=true
	finish.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	finish.emission_texture=atlas[texture_key]
	finish.emission=Color.WHITE
	finish.emission_energy_multiplier=lerpf(.05,1.14,maxf(0.0,phase))
	finish.set_meta("window_variant",style)
	materials[key]=finish
	return finish

func update(day_night:float,dt:float)->void:
	if not active:return
	var mix_value:=snappedf(smoothstep(.32,.89,day_night),.10)
	if phase!=mix_value:
		phase=mix_value
		for finish:StandardMaterial3D in materials.values():
			finish.emission_energy_multiplier=lerpf(.05,1.14,phase)
	tick+=dt
	if tick>=3.0:
		tick=0.0
		for i in range(originals.size()-1,-1,-1):
			if not is_instance_valid(originals[i][0].get_ref()):originals.remove_at(i)
