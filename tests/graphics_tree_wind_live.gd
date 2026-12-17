extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	await game.visit_region(["Pinecrest", -49.0,-1233.0])
	game.settings.set_graphics_choice(2)
	game.set_physics_process(false)
	var wind:RefCounted=game.stream.tree_wind
	if not wind or wind.active.is_empty():push_error("No eligible Tevy woodland geometry");quit(2);return
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var camera:Camera3D=game.camera
	var near:MeshInstance3D
	var distance:=INF
	var tree_count:int=wind.active.size()
	for row:Array in wind.active.values():
		var leaf:MeshInstance3D=row[0].get_ref()
		if not is_instance_valid(leaf):continue
		var d:float=leaf.global_position.distance_to(game.player.position)+(0.0 if "needles" in str(leaf.name) else 160.0)
		if d<distance:
			distance=d
			near=leaf
	if not near:quit(2);return
	var target:=near.global_position
	var aim:=target-Vector3.UP*2.2
	for direction:Vector3 in [Vector3(13,4,17),Vector3(-16,6,18),Vector3(18,4,-14),Vector3(-15,4,-15)]:
		var position:=target+direction
		var ray:=PhysicsRayQueryParameters3D.create(position,aim,3,[game.player.get_rid()])
		if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			camera.position=position
			break
		camera.position=target+Vector3(13.0,10.0,17.0)
	camera.look_at(aim)
	camera.fov=56.0
	var base_transform:=near.global_transform
	var parent:=near.get_parent()
	var trunk_unchanged:=false
	for branch:Node in parent.get_children():
		if str(branch.name).to_lower().begins_with("trunk") and branch is MeshInstance3D:
			trunk_unchanged=branch.material_override==null and branch.get_surface_override_material(0)==null
	var movie:= "--tree-movie" in OS.get_cmdline_user_args()
	for i in (120 if movie else 48):
		wind.step(.05,1.0,.0)
		await RenderingServer.frame_post_draw
	if not movie:root.get_texture().get_image().save_jpg("/tmp/Tevy-Wind-in-Pinecrest.jpg",.95)
	var okay:bool=trunk_unchanged and wind.current_gust>.78 and near.global_transform==base_transform
	var row:Array=wind.active[near.get_instance_id()]
	game.settings.set_graphics_choice(0)
	okay=okay and not wind.enabled and wind.active.is_empty()
	for entry:Array in row[2]:okay=okay and near.get_surface_override_material(entry[0])==entry[1]
	DirAccess.remove_absolute(game.settings.path)
	print("TREE WIND QA ", "PASS" if okay else "FAIL", "; ",tree_count," original leaf meshes; anchored trunks and exact restore.")
	game.queue_free()
	await process_frame
	quit(0 if okay else 2)
