extends SceneTree
## Actual main scene, Godot Forward+ at 1280x720.
## godot --path . --script tests/native_map_finish_live.gd -- --qa-graphics
var game:Node3D
var failed:=false
var proofs:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->void:
	if ok:return
	push_error("MAP FINISH QA: "+label)
	failed=true

func settle(frames:int)->void:
	for i in frames:await process_frame

func capture(name:String)->void:
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg("/tmp/Tevy-Map-"+name+".jpg",.94)==OK,"capture "+name)

func enter(label:String,spot:Vector2,angle:Vector2)->void:
	game.set_physics_process(true)
	await game.visit_region([label,spot.x,spot.y])
	await settle(45)
	game.set_physics_process(false)
	var p:Vector3=game.player.position
	check(Vector2(p.x,p.z).distance_to(spot)<17.0,label+" visited")
	game.camera.position=p+Vector3(-angle.x*5.3,2.8,-angle.y*5.3)
	game.camera.look_at(p+Vector3(angle.x*22,.1,angle.y*22))
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var loaded:Node3D=game.stream.active.get(game.stream.tile(p))
	if not loaded:check(false,label+" active sector");return
	var terrain:=loaded.get_node_or_null("Terrain") as MeshInstance3D
	if not terrain:check(false,label+" terrain");return
	var seen:=0
	for j in terrain.mesh.get_surface_count():
		var m:=terrain.get_surface_override_material(j) as ShaderMaterial
		if m and m.shader==game.stream.FINISH_SHADER:seen+=1
	check(seen>0,label+" uses regional finishes")
	print("MAP FINISH TERRAIN ",label," surfaces ",seen)
	proofs+=1

func set_weather(wanted:int)->void:
	for i in 4:
		if game.weather.index==wanted:break
		game.weather.next_weather()
	for i in 92:
		game.weather.update(1.0/30.0,game.player.position)
		game.art.step(1.0/30.0)
		game.update_harbour_materials()
		await process_frame

func pace(label:String)->void:
	await settle(45)
	var samples:Array[float]=[]
	await RenderingServer.frame_post_draw
	var last:=Time.get_ticks_usec()
	for i in 90:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		samples.append((now-last)/1000.0)
		last=now
	var sum:=0.0
	for ms in samples:sum+=ms
	samples.sort()
	print("MAP PACE %s %.2f FPS p99 %.2f ms worst %.2f ms at %s" % [label,90000.0/sum,samples[88],samples[-1],str(root.get_texture().get_size())])

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming or not game.native_graphics:quit(3);return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.settings.set_render_choice(2)
	game.settings.set_graphics_choice(2)
	game.job=2
	game.destination=-1
	await enter("Crestview",Vector2(288,-519.2),Vector2(1,-.1))
	check(game.stream.foundation_finish!=null and game.stream.foundation_finish.uv1_world_triplanar,"foundations use shared world-space stone finish")
	var footing:float=game.floor_ray(Vector2(288,-519.2))
	game.stream.finish_enabled=false
	for key in game.stream.active:game.stream.apply_terrain_finish(game.stream.active[key],key)
	await pace("Crestview terrain baseline")
	await capture("Crestview-Before")
	game.stream.finish_enabled=true
	for key in game.stream.active:game.stream.apply_terrain_finish(game.stream.active[key],key)
	await pace("Crestview Ultra")
	await capture("Crestview")
	check(is_equal_approx(footing,float(game.floor_ray(Vector2(288,-519.2)))),"collision unchanged")
	game.settings.set_graphics_choice(0)
	for m in game.stream.finish_mats.values():
		check(is_zero_approx(float(m.get_shader_parameter("detail"))),"Performance skips second terrain sample")
	game.settings.set_graphics_choice(2)
	await enter("Ironhaven",Vector2(219,418),Vector2(.73,.67))
	await set_weather(1)
	check(game.stream.finish_wet>.95,"wetness assigned to ready and incoming tiles")
	await pace("Ironhaven rain Ultra")
	await capture("Ironhaven-Rain")
	await enter("Saltwick",Vector2(-242,376),Vector2(-.1,1.0))
	game.weather.toggle_night()
	await set_weather(1)
	await capture("Saltwick-Night")
	game.weather.toggle_night()
	await enter("Basantapur",Vector2(809,-463.5),Vector2(.91,-.42))
	await set_weather(0)
	await capture("Basantapur")
	await enter("Palm",Vector2(-493,-202.2),Vector2(.94,.34))
	await set_weather(3)
	check(game.stream.finish_cold>.95,"snow accumulation reached map surfaces")
	await capture("Palm-Snow")
	await enter("Sunport",Vector2(28,-12),Vector2(.15,-.98))
	check(float(game.stream.shore_mats["res://world/sand.tres"].get_shader_parameter("cold"))>.95,"Sunport shore receives snow")
	if "--qa-graphics" in OS.get_cmdline_user_args():DirAccess.remove_absolute(game.settings.path)
	if not failed:print("MAP FINISH PASS: ",proofs," regions, wet/snow, preset round trip and unchanged collision")
	quit(2 if failed else 0)
