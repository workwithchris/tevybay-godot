extends SceneTree
func _initialize()->void:run.call_deferred()

func capture(view:Window,tag:String)->bool:
	for i in 36:await RenderingServer.frame_post_draw
	return view.get_texture().get_image().save_jpg("/tmp/tevy-fog-"+tag+".jpg",.94)==OK

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming:quit(3);return
	game.settings.set_graphics_choice(2)
	await game.visit_region(["Quay",45.0,19.3])
	var fog:RefCounted=game.native_graphics.fog_preview
	var camera:Camera3D=game.camera
	if not fog or not game.weather.timed():quit(3);return
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var harbour:=Vector3(46.0,2.7,27.5)
	game.weather.cycle_paused=true
	game.weather.set_clock_hour(17.85)
	for i in 116:
		game.weather.update(.036,harbour)
		game.art.step(.036)
		fog.update(harbour)
	camera.position=Vector3(77.0,2.12,28.0)
	camera.look_at(Vector3(45.0,.25,24.7))
	var sunset:bool=game.world_env.volumetric_fog_enabled and game.sunlight.global_basis.z.y>.0
	var ok:bool=await capture(root,"sunset")
	game.weather.next_weather()
	game.weather.set_clock_hour(22.65)
	var spot:=Vector2(58,-35)
	game.stream.prime(Vector3(spot.x,0.0,spot.y),2)
	await physics_frame
	var y:float=game.floor_ray(spot)
	if not is_finite(y):quit(3);return
	game.sedan.position=Vector3(spot.x,y+.045,spot.y)
	game.sedan.rotation.y=PI
	game.entered=true
	game.player.hide()
	var at:=game.sedan.position as Vector3
	camera.position=at+Vector3(4.3,2.10,-6.4)
	camera.look_at(at+Vector3(-.55,.46,-5.0))
	for i in 116:
		game.weather.update(.036,at)
		game.art.step(.036)
		fog.update(at)
	var wet_beam:bool=game.weather.headlamps[0].visible and game.weather.headlamps[0].light_volumetric_fog_energy>1.0
	ok=await capture(root,"beams-on") and ok
	fog.configure(false,2)
	ok=await capture(root,"beams-off") and ok
	var lamp_count:=0
	for lamp:SpotLight3D in game.weather.headlamps:
		if lamp.shadow_enabled:lamp_count+=1
	ok=ok and sunset and wet_beam and not game.world_env.volumetric_fog_enabled and lamp_count==1
	game.settings.set_graphics_choice(0)
	ok=ok and is_equal_approx(float(game.weather.headlamps[0].light_energy),2.2)
	DirAccess.remove_absolute(game.settings.path)
	print("FOG LIGHTS ","PASS" if ok else "FAIL",": dusk coastal scattering ",sunset,", rainy road headlamps ",wet_beam,", restore ",not game.world_env.volumetric_fog_enabled)
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
