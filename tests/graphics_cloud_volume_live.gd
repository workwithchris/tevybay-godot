extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.settings.set_graphics_choice(2)
	game.set_physics_process(false)
	var art:Node=game.art
	var weather:Node3D=game.weather
	var okay:bool=art.clouds_enabled and weather.timed() and art.sky!=art.regular_sky
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var focus:=Vector3(39,3,28)
	game.camera.position=focus
	game.camera.look_at(Vector3(71,19,36))
	game.camera.fov=69.0
	var daylight:=0.0
	for volume_on:bool in [false,true]:
		art.configure_cloud_volume(volume_on)
		weather.index=0
		weather.set_clock_hour(16.35)
		weather.cycle_paused=true
		weather.cycle.cloud_travel=Vector2(.3,1.2)
		for i in 140:
			weather.update(1.0/60.0,focus)
			art.step(1.0/60.0)
		for i in 26:await RenderingServer.frame_post_draw
		var shadow:Vector4=game.stream.projected_clouds
		if volume_on:daylight=shadow.z
		okay=okay and (shadow.z>.01 if volume_on else shadow.z==0.0)
		var name:="After" if volume_on else "Before"
		okay=okay and root.get_texture().get_image().save_jpg("/tmp/Tevy-Cloud-Layer-"+name+".jpg",.94)==OK
	var before:Vector4=game.stream.projected_clouds
	weather.cycle.cloud_travel+=Vector2(.36,.20)
	for i in 15:
		weather.update(1.0/60.0,focus)
		art.step(1.0/60.0)
	okay=okay and game.stream.projected_clouds!=before
	weather.set_clock_hour(23.0)
	for i in 140:
		weather.update(1.0/60.0,focus)
		art.step(1.0/60.0)
	okay=okay and game.stream.projected_clouds.z<.001
	game.settings.set_graphics_choice(0)
	okay=okay and not art.clouds_enabled and art.sky==art.regular_sky and game.stream.projected_clouds==Vector4.ZERO
	DirAccess.remove_absolute(game.settings.path)
	print("VOLUME CLOUD QA ", "PASS" if okay else "FAIL","; daylight shadow strength ",daylight,"; moving coverage, night suppression and Performance fallback.")
	game.queue_free()
	await process_frame
	quit(0 if okay else 2)
