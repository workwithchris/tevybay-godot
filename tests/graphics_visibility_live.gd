extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming:quit(3);return
	await game.visit_region(["Civic",65.5,-140.0])
	game.settings.set_graphics_choice(2)
	game.set_physics_process(false)
	var cores:=0
	var limited:=0
	var per_sector:=0
	var collisions:=0
	for sector:Node3D in game.stream.active.values():
		var nodes:=sector.find_children("CoreOccluderPreview","OccluderInstance3D",true,false)
		per_sector=maxi(per_sector,nodes.size())
		for item:OccluderInstance3D in nodes:
			if not item.occluder is BoxOccluder3D:quit(2);return
		cores+=nodes.size()
		for mesh:GeometryInstance3D in sector.find_children("*","GeometryInstance3D",true,false):
			if mesh.has_meta("_preview_previous_range") and mesh.visibility_range_end>0:limited+=1
		collisions+=sector.find_children("*","CollisionShape3D",true,false).size()
	var ok:bool=cores>0 and limited>0 and per_sector<=12 and root.use_occlusion_culling
	game.settings.set_graphics_choice(0)
	var after:=0
	for sector:Node3D in game.stream.active.values():
		ok=ok and sector.find_children("CoreOccluderPreview","OccluderInstance3D",true,false).is_empty()
		for mesh:GeometryInstance3D in sector.find_children("*","GeometryInstance3D",true,false):
			ok=ok and not mesh.has_meta("_preview_previous_range")
		after+=sector.find_children("*","CollisionShape3D",true,false).size()
	ok=ok and after==collisions and not root.use_occlusion_culling
	DirAccess.remove_absolute(game.settings.path)
	print("CULL QA ", "PASS" if ok else "FAIL", ": ", cores, " cores, ",limited," mesh ranges, peak sector ",per_sector,", colliders before/after ",collisions,"/",after)
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
