extends SceneTree
func _initialize()->void:run.call_deferred()
func snapshot(filename:String)->void:
	for i in 18:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/Tevy-Skyline-"+filename+".jpg",.95)

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.settings.set_graphics_choice(2)
	game.set_physics_process(false)
	var skyline:Node3D=game.stream.sky_blocks
	if not skyline or not skyline.enabled:quit(2);return
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var focus:=Vector3(-40,30,101)
	game.stream.prime(focus,2)
	await physics_frame
	game.camera.position=focus
	game.camera.look_at(Vector3(-30,2,-385))
	game.camera.fov=55.0
	game.stream.set_skyline_preview(false)
	await snapshot("Before")
	game.stream.set_skyline_preview(true)
	for i in 145:
		await process_frame
		skyline.step(focus,.034)
	var count:int=skyline.visible_tiles.size()
	var draw_groups:=0
	var ok:=count>0 and count<=6
	for key:Vector2i in skyline.visible_tiles.keys():
		var display:Node3D=skyline.visible_tiles[key]
		var building:MeshInstance3D=display.get_node("Buildings")
		draw_groups+=building.mesh.get_surface_count()
		ok=ok and not game.stream.active.has(key) and display.find_children("*","CollisionObject3D",true,false).is_empty()
	ok=ok and draw_groups<=72
	await snapshot("After")
	if count>0:
		var selected:Vector2i=skyline.visible_tiles.keys()[0]
		var p:=Vector3(selected.x*100+50,0,selected.y*100+50)
		game.stream.prime(p,0)
		await physics_frame
		ok=ok and game.stream.active.has(selected) and not skyline.visible_tiles.has(selected) and game.stream.active[selected].get_node_or_null("Terrain")!=null
	game.settings.set_graphics_choice(0)
	ok=ok and not skyline.enabled and skyline.visible_tiles.is_empty()
	DirAccess.remove_absolute(game.settings.path)
	print("SKYLINE QA ", "PASS" if ok else "FAIL", "; ",count," distant tiles / ",draw_groups," building draw groups, one real sector handoff, no proxy collision.")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
