extends RefCounted
## One repeated Civic lot, measured against the original sector. Keep the
## established storefront setback and fit within the empty side-yard clearance.
const LOT:="town-noodle-shop_2222"
const REPLACEMENT:="res://assets/corner-shop-block.glb"
const SCALE:=.50
const KEEP_OUT_X:=77.0

static func apply(sector:Node3D)->bool:
	var site:=sector.get_node_or_null(LOT) as Node3D
	if not site or site.get_child_count()<2:return false
	var prior:=site.get_child(0) as Node3D
	if not prior or not prior.scene_file_path.ends_with("/noodle-shop.glb"):return false
	var shapes:=site.find_children("*","CollisionShape3D",true,false)
	var shape:=shapes[0] as CollisionShape3D if not shapes.is_empty() else null
	if not shape or not shape.shape is BoxShape3D:return false
	var model:Node3D=load(REPLACEMENT).instantiate()
	var model_bounds:=bounds(model,Transform3D.IDENTITY)
	if not model_bounds.has_volume():model.free();return false
	model.scale=Vector3.ONE*SCALE
	model.position.y=-model_bounds.position.y*SCALE
	# The lot is rotated west toward Civic Boulevard. Keep its street edge
	# entirely behind the already surveyed 77 m setback.
	var local:=model.transform*model_bounds
	var placed:=sector.transform*site.transform*local
	if placed.position.x<KEEP_OUT_X or placed.position.z < -141.0 or placed.end.z > -129.0:
		model.free()
		return false
	site.remove_child(prior)
	prior.free()
	site.add_child(model)
	site.move_child(model,0)
	var hit:=BoxShape3D.new()
	hit.size=local.size*Vector3(.94,.99,.95)
	shape.shape=hit
	shape.position=(shape.get_parent() as Node3D).transform.affine_inverse()*local.get_center()
	site.set_meta("civic_frontage_variant",REPLACEMENT)
	return true

static func bounds(node:Node3D,local:Transform3D)->AABB:
	var result:=AABB()
	if node is MeshInstance3D and node.mesh:result=local*node.get_aabb()
	for child:Node in node.get_children():
		if not child is Node3D:continue
		var sample:=bounds(child,local*child.transform)
		if sample.has_volume():result=result.merge(sample) if result.has_volume() else sample
	return result
