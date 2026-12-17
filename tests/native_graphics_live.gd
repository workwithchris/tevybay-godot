extends SceneTree
## Godot --path . --resolution 1280x720 --script tests/native_graphics_live.gd -- --qa-graphics
var game:Node3D
var texture:StandardMaterial3D
var failed:=false

func _initialize()->void:call_deferred("run")

func need(ok:bool, message:String)->void:
	if ok:return
	push_error("GRAPHICS FAIL: "+message)
	failed=true

func run()->void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		push_error("This capture requires a real Forward+ display.")
		quit(3)
		return
	if "--golden" in OS.get_cmdline_user_args():
		if "--qa-graphics" not in OS.get_cmdline_user_args():
			push_error("Use --qa-graphics with --golden to isolate real settings.")
			quit(3)
			return
		quit(await preload("res://tests/graphics_golden_harness.gd").new().run(self))
		return
	print("GRAPHICS loading game")
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	print("GRAPHICS game initialized")
	var deadline:=Time.get_ticks_msec()+120000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming or not game.native_graphics:
		quit(3)
		return
	print("GRAPHICS travelling to Sunport")
	await game.visit_region(["Tideworks Passage",24.25,-9.95])
	game.player.position=Vector3(46.0,.115,19.20)
	for i in 8:await physics_frame
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	game.camera.position=Vector3(34.0,2.35,15.4)
	game.camera.look_at(Vector3(58.0,1.35,17.7))
	texture=load("res://world/asphalt.tres")
	var out:="/tmp/tevy-ultra"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(out)
	game.settings.set_render_choice(2)
	for i in [0,1,2,3,1]:
		print("GRAPHICS switching to ",i)
		game.settings.set_graphics_choice(i)
		need(not game.world_env.ssr_enabled,"SSR stays off on the tested renderer")
		need(root.use_taa==(i>=2),"TAA follows the preset")
		need(texture.albedo_texture.get_width()==(1024 if i>=2 else 512),"asphalt map switches both ways")
		need(i<2 or texture.albedo_texture.get_image().has_mipmaps(),"HD color has mipmaps")
		need(game.stream.shore_mats["res://world/sand.tres"].get_shader_parameter("original_albedo").get_width()==(1024 if i>=2 else 512),"the terrain override switches with the preset")
		for j in 55:await process_frame
		var deltas:Array[float]=[]
		for j in 110:
			var start:=Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			deltas.append((Time.get_ticks_usec()-start)/1000.0)
		var total:=0.0
		for ms in deltas:total+=ms
		deltas.sort()
		print("GRAPHICS harbour preset=%d %.1f FPS p99 %.1f ms max %.1f ms scale=%.0f%% viewport=%s" % [i,1000.0*deltas.size()/total,deltas[108],deltas[-1],root.scaling_3d_scale*100,str(root.get_texture().get_size())])
		if i==0 or i>=2:
			var name:="Cinematic" if i==3 else ("Ultra" if i==2 else "Performance")
			need(root.get_texture().get_image().save_jpg(out+"/Sunport-"+name+".jpg",.94)==OK,"saved "+name+" capture")
	game.settings.set_graphics_choice(2)
	game.weather.next_weather()
	game.weather.toggle_night()
	for j in 105:
		game.weather.update(1.0/45,game.player.position)
		game.art.step(1.0/45)
		game.update_harbour_materials()
		await process_frame
	await RenderingServer.frame_post_draw
	need(root.get_texture().get_image().save_jpg(out+"/Sunport-Ultra-Rainy-Night.jpg",.94)==OK,"saved rainy night capture")
	var cfg:=ConfigFile.new()
	need(cfg.load(game.settings.path)==OK and cfg.get_value("graphics","profile",-1)==2,"Ultra persisted")
	if "--qa-graphics" in OS.get_cmdline_user_args():DirAccess.remove_absolute(game.settings.path)
	if not failed:print("GRAPHICS PASS: profile switching, restored textures, mipmaps, capture and persistence")
	quit(2 if failed else 0)
