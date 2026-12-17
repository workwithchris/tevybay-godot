extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	var human:RefCounted=game.human_preview
	if not human or not human.motion_preview:quit(2);return
	await game.visit_region(["Tidewalk",31.2,15.99])
	for i in 18:await physics_frame
	var capsule:CollisionShape3D=game.player.get_child(0)
	var shape:=capsule.shape
	var first:Vector3=game.player.position
	game.player_yaw=1.40-game.cam_orbit
	Input.action_press("ahead")
	Input.action_press("sprint")
	for i in 59:await physics_frame
	var sprinted:bool=human.last==2 and human.clips.current_animation=="tevy_motion/sprint"
	var ran:float=first.distance_to(game.player.position)
	var ok:bool=sprinted and ran>3.0 and human.clips.get_animation("tevy_motion/sprint").get_track_count()>20
	root.get_texture().get_image().save_jpg("/tmp/Tevy-Human-Sprint.jpg",.94)
	Input.action_release("ahead")
	Input.action_release("sprint")
	var start:=Vector3(34.0,float(game.map.sea)-.51,40.0)
	game.player.position=start
	game.player.velocity=Vector3.ZERO
	game.player_yaw=-game.cam_orbit
	Input.action_press("ahead")
	for i in 85:await physics_frame
	Input.action_release("ahead")
	var swam:float=game.player.position.distance_to(start)
	ok=ok and swam>2.0 and game.marine.swimming and human.last==3 and human.visual.visible and not human.base.visible and human.swim_effort>.65
	game.set_physics_process(false)
	var at:Vector3=game.player.global_position
	game.camera.global_position=at+Vector3(3.2,2.1,3.8)
	game.camera.look_at(at+Vector3.UP*.60)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	for i in 12:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/Tevy-Human-Crawl.jpg",.94)
	human.update_motion(true,.0,false,.0,1.0/60.0,.0,false)
	ok=ok and human.last==0 and human.visual.rotation==Vector3.ZERO and capsule.shape==shape
	DirAccess.remove_absolute(game.settings.path)
	print("HUMAN MOTION QA ", "PASS" if ok else "FAIL", "; sprint ",ran," m; real swim ",swam," m; unchanged player collider.")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
