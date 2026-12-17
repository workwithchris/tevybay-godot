extends RefCounted
## Conservative, render-only streaming pilot. No new sectors or collisions.
const PROP_END:={
	"park-bench":60.0,
	"black-steel-street-bollard":45.0,
	"city-street-lamp":250.0,
	"cooler-box":50.0,
}
# Exclude transparent towers, ruin shells, open bays, heritage courtyards and bridges.
# These are opaque exteriors; take only their inset central core.
const OPAQUE_CORE:={
	"corner-shop-block":Vector3(.60,.49,.55),
	"harbour-office":Vector3(.63,.49,.58),
	"apartment-block":Vector3(.60,.47,.56),
	"noodle-shop":Vector3(.55,.44,.53),
	"village-shop":Vector3(.56,.43,.52),
}
const OCCLUDER:="CoreOccluderPreview"
const RANGE_META:="_preview_previous_range"
const MAX_CORES:=12

static func apply_sector(sites:Array,enabled:bool,budget:int=MAX_CORES)->int:
	var attached:=0
	for node:Node in sites:
		if not node is Node3D or node is MeshInstance3D or node is StaticBody3D:continue
		if node.get_child_count()==0:continue
		var model:Node3D=node.get_child(0) as Node3D
		if not model:continue
		if model.scene_file_path.is_empty():continue
		var id:=model.scene_file_path.get_file().get_basename()
		if PROP_END.has(id):
			_set_range(model,float(PROP_END[id]),enabled)
		if not OPAQUE_CORE.has(id):continue
		var old:=node.get_node_or_null(OCCLUDER)
		if not enabled:
			if old:
				node.remove_child(old)
				old.queue_free()
			continue
		if old:
			attached+=1
			continue
		if attached>=budget:continue
		var made:=_create_core(node,OPAQUE_CORE[id])
		if made:attached+=1
	return attached

static func _create_core(site:Node3D,inset:Vector3)->bool:
	for child:Node in site.get_children():
		if not child is StaticBody3D:continue
		for shape:Node in child.get_children():
			if not shape is CollisionShape3D or not shape.shape is BoxShape3D:continue
			var raw:Vector3=shape.shape.size
			if raw.x<3 or raw.z<3 or raw.y<3.2:continue
			var geometry:=BoxOccluder3D.new()
			geometry.size=raw*inset
			var core:=OccluderInstance3D.new()
			core.occluder=geometry
			core.name=OCCLUDER
			core.position=child.position+shape.position
			# Keep below rooftop trim and above any gap beneath the foundation.
			core.position.y-=raw.y*.08
			site.add_child(core)
			return true
	return false

static func _set_range(model:Node3D,distance:float,enabled:bool)->void:
	var meshes:=model.find_children("*","GeometryInstance3D",true,false)
	if model is GeometryInstance3D:meshes.append(model)
	for item:GeometryInstance3D in meshes:
		if enabled:
			if item.has_meta(RANGE_META):continue
			var limit:=minf(item.visibility_range_end,distance) if item.visibility_range_end>0.0 else distance
			item.set_meta(RANGE_META,[item.visibility_range_end,item.visibility_range_end_margin,item.visibility_range_fade_mode])
			item.visibility_range_end=limit
			item.visibility_range_end_margin=minf(8.0,limit*.14)
			item.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		elif item.has_meta(RANGE_META):
			var old:Array=item.get_meta(RANGE_META)
			item.visibility_range_end=old[0]
			item.visibility_range_end_margin=old[1]
			item.visibility_range_fade_mode=old[2]
			item.remove_meta(RANGE_META)
