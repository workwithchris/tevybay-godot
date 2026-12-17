extends SceneTree
## Tevy LOD2 skin snapshots. Absolute local positions keep the runtime mesh rigid,
## with one GPU vertex lookup per interpolated pose and no streamed NPC skeletons.
const FRAMES:=12
const ROW_WIDTH:=1024
const FAMILIES:=["casual-walker","hiker","dog-walker","road-worker"]
func _initialize()->void:run.call_deferred()

func run()->void:
	var count:=0
	for family:String in FAMILIES:
		if await bake(family):count+=1
	print("CROWD VAT BAKE ",count,"/",FAMILIES.size()," Tevy models")
	quit(0 if count==FAMILIES.size() else 2)

func bake(family:String)->bool:
	var base:="res://assets/graphics-crowd/"+family
	var source:=load(base+"-lod2.glb") as PackedScene
	if not source:return false
	var model:=source.instantiate() as Node3D
	root.add_child(model)
	await process_frame
	var shells:=model.find_children("*","MeshInstance3D",true,false)
	var clips:=model.find_children("*","AnimationPlayer",true,false)
	if shells.size()!=1 or clips.size()!=1:
		model.free()
		return false
	var render:MeshInstance3D=shells[0]
	var player:AnimationPlayer=clips[0]
	var rig:=render.get_node_or_null(render.skeleton) as Skeleton3D
	if not rig or not render.skin:
		push_error("No bound skeleton at "+str(render.skeleton)+" for "+family)
		model.free()
		return false
	if render.mesh.get_surface_count()!=1 or not player.has_animation("walk") or not player.has_animation("idle"):
		model.free()
		return false
	var rest:Array=render.mesh.surface_get_arrays(0)
	var base_positions:PackedVector3Array=rest[Mesh.ARRAY_VERTEX]
	var bones:PackedInt32Array=rest[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=rest[Mesh.ARRAY_WEIGHTS]
	var stride:=bones.size()/base_positions.size()
	if stride not in [4,8] or bones.size()!=weights.size():
		model.free()
		return false
	var triangles:int=(rest[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
	var vertices:int=(rest[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if vertices>5500 or triangles>5000 or vertices<100:
		push_error("crowd geometry outside budget: "+str([family,vertices,triangles]))
		model.free()
		return false
	var rows:=ceili(float(vertices)/ROW_WIDTH)
	var tex:=Image.create_empty(ROW_WIDTH,rows*(FRAMES+1),false,Image.FORMAT_RGBAH)
	var floor_y:=INF
	var initial:=PackedVector3Array()
	var sum_delta:=0.0
	var length:float=player.get_animation("walk").length
	var painted_name:="idle"
	player.play(painted_name)
	for frame in range(FRAMES+1):
		if frame==1:
			painted_name="walk"
			player.play(painted_name)
		player.seek(0.0 if frame==0 else float(frame-1)/FRAMES*length,true)
		await process_frame
		rig.force_update_all_bone_transforms()
		var bindings:Array[Transform3D]=[]
		for bind in render.skin.get_bind_count():
			var bone:=render.skin.get_bind_bone(bind)
			if bone<0:bone=rig.find_bone(render.skin.get_bind_name(bind))
			if bone<0 or bone>=rig.get_bone_count():
				push_error("Cannot resolve joint "+str(bind))
				model.free()
				return false
			bindings.append(rig.get_bone_global_pose(bone)*render.skin.get_bind_pose(bind))
		var to_model:=model.global_transform.affine_inverse()*rig.global_transform
		for i in vertices:
			var posed:=Vector3.ZERO
			for k in stride:
				var weight:float=weights[i*stride+k]
				if weight<=0:continue
				posed+=(bindings[bones[i*stride+k]]*base_positions[i])*weight
			var pos:=to_model*posed
			if frame==0:
				initial.append(pos)
				floor_y=minf(floor_y,pos.y)
			else:
				sum_delta+=pos.distance_to(initial[i])
			tex.set_pixel(i%ROW_WIDTH,frame*rows+i/ROW_WIDTH,Color(pos.x,pos.y,pos.z,1.0))
	if sum_delta/(vertices*FRAMES)<.012:
		push_error("Non-moving VAT poses for "+family)
		model.free()
		return false
	var clear:Array=rest.duplicate()
	clear[Mesh.ARRAY_VERTEX]=initial
	clear[Mesh.ARRAY_BONES]=null
	clear[Mesh.ARRAY_WEIGHTS]=null
	var halo:=ArrayMesh.new()
	halo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,clear)
	halo.custom_aabb=AABB(Vector3(-.9,-.15,-.9),Vector3(1.8,2.45,1.8))
	halo.surface_set_material(0,render.mesh.surface_get_material(0))
	var packed:=Resource.new()
	packed.set_meta("mesh",halo)
	packed.set_meta("poses",ImageTexture.create_from_image(tex))
	packed.set_meta("rows",rows)
	packed.set_meta("duration",length)
	packed.set_meta("floor",floor_y)
	var ok:=ResourceSaver.save(packed,base+"-vat.res",ResourceSaver.FLAG_COMPRESS)==OK
	print("VAT ",family,": ",vertices," vertices, ",triangles," triangles, ",rows," rows; floor ",floor_y,", mean delta ",sum_delta/(vertices*FRAMES))
	model.free()
	return ok
