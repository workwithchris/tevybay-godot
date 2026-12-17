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
	var weather:Node3D=game.weather
	if not weather.timed():quit(3);return
	var cycle:RefCounted=weather.cycle
	var sky:ShaderMaterial=game.art.sky
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	game.camera.position=Vector3(39,2.85,28.5)
	game.camera.look_at(Vector3(66,.85,35.1))
	var ok:=true
	var count:=0
	for phase:float in [6.02,12.0,17.85,22.5]:
		weather.set_clock_hour(phase)
		weather.cycle_paused=true
		for i in 118:
			weather.update(1.0/45.0,Vector3(40,2.8,29))
			game.art.step(1.0/45.0)
		for i in 18:await RenderingServer.frame_post_draw
		ok=ok and sky.get_shader_parameter("cloud_layers")==true
		ok=ok and not weather.nameplate().is_empty() and is_equal_approx(float(cycle.hour),phase)
		ok=ok and root.get_texture().get_image().save_jpg("/tmp/tevy-hour-%d.jpg" % count,.95)==OK
		count+=1
	var tick:float=cycle.hour
	var old:Vector2=cycle.cloud_travel
	weather.cycle_paused=false
	for i in 181:weather.update(1.0/60.0,Vector3(40,2.8,29))
	ok=ok and absf(float(cycle.hour)-tick-181.0/3600.0)<.001 and old.distance_to(cycle.cloud_travel)>.005
	weather.next_lighting_phase()
	ok=ok and absf(float(cycle.hour)-6.02)<.001
	weather.next_lighting_phase()
	ok=ok and absf(float(cycle.hour)-12.0)<.001
	weather.toggle_night()
	ok=ok and weather.night and absf(float(cycle.hour)-23.0)<.001
	game.settings.set_graphics_choice(0)
	ok=ok and not weather.timed() and sky.get_shader_parameter("cloud_layers")==false
	weather.next_lighting_phase()
	ok=ok and not weather.night
	DirAccess.remove_absolute(game.settings.path)
	print("DAY CLOCK ","PASS" if ok else "FAIL",": four matched phases, elapsed time, moving cloud layers, next phase, and restore.")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
