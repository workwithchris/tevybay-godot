extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming:quit(3);return
	if not "--graphics-human-qa" in OS.get_cmdline_user_args():
		var original:bool=game.human_preview==null and game.player.get_child(1).scene_file_path.ends_with("/astronaut.glb")
		print("HUMAN DEFAULT ", "PASS" if original else "FAIL",": astronaut asset unchanged")
		quit(0 if original else 2)
		return
	var human:RefCounted=game.human_preview
	if not human:quit(3);return
	await game.visit_region(["Tidewalk",31.2,15.99])
	for i in 10:await physics_frame
	var start:Vector3=game.player.position
	var collider:CollisionShape3D=game.player.get_child(0)
	var shape:=collider.shape
	var idle:bool=human.clips.current_animation=="idle"
	game.player_yaw=1.40-game.cam_orbit
	Input.action_press("ahead")
	for i in 80:await physics_frame
	Input.action_release("ahead")
	var moved:float=game.player.position.distance_to(start)
	var walking:bool=human.clips.current_animation=="walk" and game.player.is_on_floor()
	game.set_physics_process(false)
	for node:Node in game.get_children():
		if node is CanvasLayer:node.hide()
	var at:Vector3=game.player.global_position
	var axis:Vector3=game.player.global_basis.z
	var camera:Camera3D=game.camera
	camera.global_position=at+(axis*.84+Vector3(axis.z,0,-axis.x)*.58)*3.6+Vector3.UP*1.42
	camera.look_at(at+Vector3.UP*.92)
	camera.fov=54.0
	for i in 8:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/Tevy Bay - Casual Walker Preview.jpg",.95)
	human.update(false,0.0)
	var fallback:bool=human.base.visible and not human.visual.visible
	human.update(true,0.0)
	var restored:bool=human.visual.visible and not human.base.visible
	var ok:bool=idle and walking and moved>2.0 and collider.shape==shape and fallback and restored and human.skeleton.get_bone_count()>=54
	DirAccess.remove_absolute(game.settings.path)
	print("HUMAN PREVIEW ","PASS" if ok else "FAIL",": native clips, ",human.skeleton.get_bone_count()," bones, walked ",moved," m, unchanged collider and original fallback")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
