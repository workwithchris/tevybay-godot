extends SceneTree
## Run in Forward+ with -- --qa-graphics. Optional --baseline=/absolute/old.gdshader.
var game:Node3D
var failed:=false

func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->void:
	if ok:return
	push_error("WATER QA: "+label)
	failed=true

func measure(label:String)->void:
	for i in 65:await process_frame
	var samples:Array[float]=[]
	await RenderingServer.frame_post_draw
	var last:=Time.get_ticks_usec()
	for i in 180:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		samples.append((now-last)/1000.0)
		last=now
	var total:=0.0
	for sample in samples:total+=sample
	samples.sort()
	print("WATER %s %.2f FPS p99 %.2f ms worst %.2f ms %s" % [label,180000.0/total,samples[178],samples[-1],str(root.get_texture().get_size())])
	check(root.get_texture().get_image().save_jpg("/tmp/Tevy-Water-"+label+".jpg",.94)==OK,"capture "+label)

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming or not game.art or not game.native_graphics:quit(3);return
	await game.visit_region(["Tidewalk",46.0,19.20])
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.settings.set_render_choice(2)
	var water:ShaderMaterial=game.art.surface
	for i in [0,1,2]:
		game.settings.set_graphics_choice(i)
		check(is_equal_approx(float(water.get_shader_parameter("water_detail")),[0.0,.65,1.0][i]),"water profile "+str(i))
	var new_shader:=water.shader
	var original_height:float=game.sea_view.position.y
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	game.camera.position=Vector3(39.0,2.05,28.5)
	game.camera.look_at(Vector3(66.0,.05,35.1))
	var loader:Node=game.native_graphics.model_textures
	while not (loader.meshes.is_empty() and loader.jobs.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--baseline="):
			var source:=FileAccess.get_file_as_string(arg.trim_prefix("--baseline="))
			if not source.is_empty():
				var before:=Shader.new()
				before.code=source
				water.shader=before
				game.art.step(.1)
				await measure("Before")
	water.shader=new_shader
	water.set_shader_parameter("water_detail",1.0)
	game.art.step(.1)
	await measure("Day")
	game.weather.toggle_night()
	game.weather.next_weather()
	for i in 75:
		game.weather.update(1.0/30.0,game.player.position)
		game.art.step(1.0/30.0)
		game.update_harbour_materials()
		await process_frame
	check(float(water.get_shader_parameter("night"))>0.9 and float(water.get_shader_parameter("storminess"))>0.2,"weather changes reach water")
	await measure("Rainy-Night")
	check(is_equal_approx(game.sea_view.position.y,original_height),"visual water level unchanged")
	if "--qa-graphics" in OS.get_cmdline_user_args():DirAccess.remove_absolute(game.settings.path)
	if not failed:print("WATER LIVE PASS: presets, weather, visual level and captures")
	quit(2 if failed else 0)
