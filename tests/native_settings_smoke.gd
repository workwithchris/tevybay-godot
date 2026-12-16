extends SceneTree

func _initialize()->void: call_deferred("run")

func require(check: bool, message: String) -> bool:
	if not check:
		push_error("SETTINGS FAIL: "+message)
		quit(2)
	return check

func run()->void:
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming: await process_frame
	for i in 6: await physics_frame
	Input.action_press("settings")
	for i in 2: await physics_frame
	Input.action_release("settings")
	if not require(game.settings.visible and not game.atlas.visible,"G must open settings, not atlas"):return
	var old:Vector3=game.player.position
	Input.action_press("ahead")
	for i in 16: await physics_frame
	Input.action_release("ahead")
	if not require(game.player.position.distance_to(old)<.001,"movement while settings shown"):return
	game.settings.set_render_choice(0)
	game.settings.set_volume(0)
	if not require(is_equal_approx(root.scaling_3d_scale,.70) and AudioServer.is_bus_mute(0),"performance scale/mute not applied"):return
	Input.action_press("unlock")
	for i in 2: await physics_frame
	Input.action_release("unlock")
	if not require(not game.settings.visible,"Escape must close settings"):return
	var path:String=game.settings.path
	game.queue_free()
	await process_frame
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming: await process_frame
	if not require(game.settings.render_choice==0 and game.settings.volume==0 and is_equal_approx(root.scaling_3d_scale,.70),"settings did not survive reload"):return
	DirAccess.remove_absolute(path)
	AudioServer.set_bus_mute(0,false)
	AudioServer.set_bus_volume_db(0,0.0)
	root.scaling_3d_scale=1.0
	print("SETTINGS PASS: G opens, play pauses, 70% and mute apply, Escape closes, preferences persist through reload")
	quit()
