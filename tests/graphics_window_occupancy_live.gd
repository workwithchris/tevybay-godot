extends SceneTree
func _initialize()->void:run.call_deferred()

func run()->void:
	if not "--qa-graphics" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var limit:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<limit:await process_frame
	if game.warming:quit(3);return
	await game.visit_region(["Office approach",158.0,-344.0])
	game.settings.set_graphics_choice(2)
	var preview:RefCounted=game.stream.window_occupancy
	if not preview or not preview.active or preview.originals.is_empty():quit(3);return
	game.set_physics_process(false)
	for layer:Node in game.get_children():
		if layer is CanvasLayer:layer.hide()
	var best:MeshInstance3D
	var nearest:=INF
	for row:Array in preview.originals:
		var mesh:MeshInstance3D=row[0].get_ref()
		if not is_instance_valid(mesh):continue
		var distance:float=mesh.global_position.distance_to(game.player.position)
		if distance<nearest:
			nearest=distance
			best=mesh
	if not best:quit(3);return
	var box:AABB=best.global_transform*best.get_aabb()
	var pos:=box.get_center()
	var y:=minf(14.0,box.size.y*.70)
	game.camera.position=Vector3(box.position.x-18.1,box.position.y+y,box.position.z-14.0)
	game.camera.look_at(Vector3(pos.x,box.position.y+box.size.y*.54,pos.z))
	game.camera.fov=55.0
	game.weather.toggle_night()
	for i in 120:
		game.weather.update(1.0/45.0,game.player.position)
		game.art.step(1.0/45.0)
	var lights:=game.find_children("*","Light3D",true,false).size()
	preview.configure(false)
	for i in 36:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-window-before.jpg",.93)
	preview.configure(true)
	game.stream.apply_window_preview()
	preview.update(1.0,.02)
	var count:int=preview.originals.size()
	var variants:int=preview.atlas.size()
	var ok:bool=count>=1 and variants<=6 and lights==game.find_children("*","Light3D",true,false).size()
	for finish:StandardMaterial3D in preview.materials.values():
		ok=ok and is_equal_approx(finish.emission_energy_multiplier,1.14) and finish.emission_texture!=null
	for i in 36:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/tevy-window-after.jpg",.93)
	preview.update(0.0,.02)
	for finish:StandardMaterial3D in preview.materials.values():
		ok=ok and is_equal_approx(finish.emission_energy_multiplier,.05)
	game.settings.set_graphics_choice(0)
	ok=ok and not preview.active and preview.originals.is_empty()
	# Exercise a separated baked residential sector, not an extra dummy instance.
	await game.visit_region(["Residential approach",-51.0,-561.0])
	game.settings.set_graphics_choice(2)
	preview.update(1.0,.02)
	var residential:=0
	for key:String in preview.atlas:
		if key.begins_with("apartment-block"):residential+=1
	ok=ok and residential>=1
	game.settings.set_graphics_choice(0)
	ok=ok and preview.originals.is_empty()
	DirAccess.remove_absolute(game.settings.path)
	print("WINDOW OCCUPANCY ","PASS" if ok else "FAIL",": ",count," native surfaces; ",variants," atlases; no extra fixtures, original materials restored.")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
