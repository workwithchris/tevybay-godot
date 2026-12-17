extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming:quit(3);return
	game.settings.set_graphics_choice(2)
	var life:Node3D=game.native_graphics.harbour_life
	if not life or not life.enabled:quit(3);return
	var people:int=game.people.walkers.size() if game.people else 0
	var traffic:int=game.traffic.drivers.size() if game.traffic else 0
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var camera:Camera3D=game.camera
	var anchor:=Vector3(82,16,73)
	camera.position=anchor+Vector3(9,1,-32)
	camera.fov=47
	camera.look_at(anchor+Vector3.UP*3)
	life.update(anchor,0.0,0.0,1.42)
	var ok:bool=life.flock.visible and life.flock.multimesh.instance_count==7
	for i in 30:await RenderingServer.frame_post_draw
	var bird_image:=root.get_texture().get_image()
	bird_image.save_jpg("/tmp/Tevy Bay - Working Quay Gulls.jpg",.94)
	life.flock.hide()
	for i in 10:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-harbour-without-gulls.jpg",.94)
	life.update(anchor,.77,0.0,.10)
	ok=ok and not life.flock.visible
	life.update(anchor,.1,.97,.10)
	ok=ok and not life.flock.visible
	life.update(Vector3(-405,12,217),.1,0.0,.10)
	ok=ok and life.flock.visible and life.flock.position==Vector3(-405,12,217)
	game.settings.set_graphics_choice(0)
	ok=ok and not life.flock.visible and not life.enabled
	ok=ok and game.people.walkers.size()==people and game.traffic.drivers.size()==traffic
	DirAccess.remove_absolute(game.settings.path)
	print("HARBOUR LIFE ", "PASS" if ok else "FAIL",": seven gulls in one batch, two sites, no changes to ",traffic," traffic or ",people," pedestrian routes")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
