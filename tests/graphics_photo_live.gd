extends SceneTree
func _initialize()->void:run.call_deferred()

func key(code:int)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	Input.parse_input_event(e)
	var release:=e.duplicate() as InputEventKey
	release.pressed=false
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming:quit(3);return
	game.settings.set_graphics_choice(2)
	var photo:Node=game.photo_mode
	var old_mouse:=Input.mouse_mode
	var old_cam:Camera3D=game.camera
	var old_hud:bool=game.game_hud.is_visible_in_tree()
	var old_attributes:CameraAttributes=old_cam.attributes
	game.set_physics_process(false)
	game.camera.position=Vector3(38,2.75,30.5)
	game.camera.look_at(Vector3(55,.80,46.0))
	game.weather.set_clock_hour(6.02)
	game.weather.cycle_paused=true
	for i in 122:game.weather.update(1.0/45.0,game.player.position)
	var initial_hour:float=game.weather.cycle.hour
	key(KEY_F8)
	for i in 4:await process_frame
	var ok:bool=photo.active and paused and root.get_camera_3d()==photo.camera and not game.game_hud.is_visible_in_tree()
	print("PHOTO OPEN ",photo.active," ",paused," ",root.get_camera_3d()==photo.camera," hud ",game.game_hud.is_visible_in_tree())
	key(KEY_BRACKETRIGHT)
	key(KEY_F)
	await process_frame
	ok=ok and photo.attributes.exposure_multiplier>1.0 and photo.attributes.dof_blur_far_enabled
	print("PHOTO LENS ",photo.attributes.exposure_multiplier," ",photo.attributes.dof_blur_far_enabled)
	key(KEY_T)
	await process_frame
	ok=ok and float(game.weather.cycle.hour)>initial_hour
	print("PHOTO TIME ",game.weather.cycle.hour," initial ",initial_hour)
	game.weather.set_clock_hour(6.02)
	photo._set_photo_time(6.02)
	for i in 22:await RenderingServer.frame_post_draw
	key(KEY_K)
	for i in 12:await RenderingServer.frame_post_draw
	var image_path:String=photo.saved_image_path
	ok=ok and FileAccess.file_exists(image_path)
	if FileAccess.file_exists(image_path):
		var result:Image=Image.load_from_file(image_path)
		ok=ok and result!=null and not result.is_empty()
		if result:result.save_jpg("/tmp/Tevy Bay - Photo Mode.jpg",.94)
	key(KEY_F8)
	for i in 4:await process_frame
	ok=ok and not photo.active and not paused and root.get_camera_3d()==old_cam and Input.mouse_mode==old_mouse
	ok=ok and old_attributes==old_cam.attributes and old_hud==game.game_hud.is_visible_in_tree()
	ok=ok and absf(initial_hour-float(game.weather.cycle.hour))<.001
	print("PHOTO CLOSE ",photo.active," paused ",paused," camera ",root.get_camera_3d()==old_cam," mouse ",Input.mouse_mode," expected ",old_mouse," hours ",game.weather.cycle.hour," hud ",game.game_hud.is_visible_in_tree()," vs ",old_hud," attrib ",old_attributes==old_cam.attributes)
	DirAccess.remove_absolute(game.settings.path)
	print("PHOTO QA ","PASS" if ok else "FAIL",": real hotkeys, paused simulation, photo-only exposure & DOF, captured PNG, restored HUD and clock")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
