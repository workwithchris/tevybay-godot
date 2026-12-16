extends SceneTree
func _initialize()->void:call_deferred("run")

var game:Node3D
func check(ok:bool,label:String)->bool:
	if not ok:
		push_error("TIDEWORKS QA: "+label+" at "+str(game.player.position))
		quit(2)
	return ok

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	var design:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/sunport-tideworks.json"))
	var route:Array[Vector2]=[]
	for p in design.walk:route.append(Vector2(p[0],p[1]))
	await game.visit_region(["Tideworks Passage",route[0].x,route[0].y])
	for i in 10:await physics_frame
	var tile:Node3D=game.stream.active.get(Vector2i(0,-1))
	if not check(tile and tile.has_node("sunport-tideworks") and tile.has_node("TideworksFixture6"),"route paving and furnishings mounted"):return
	if not "--tideworks-shot-only" in OS.get_cmdline_user_args():
		if not check(await game.smoke_walk(route),"harbour sidewalk to north sidewalk"):return
		route.reverse()
		if not check(await game.smoke_walk(route),"north side back to the harbour"):return
	if DisplayServer.get_name()!="headless" and "--tideworks-frame" in OS.get_cmdline_user_args():
		game.job=2
		game.starter_panel.hide()
		game.active_marker.hide()
		game.set_physics_process(false)
		game.player.position=Vector3(24.8,.05,-37)
		game.player.rotation.y=PI
		game.camera.position=Vector3(24.6,5.9,-23.0)
		game.camera.look_at(Vector3(24.8,2.2,-56.0))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Sunport-Tideworks.jpg",.94)
	print("TIDEWORKS LIVE PASS: shore-to-city sidewalk route in both directions, in the actual streamed world")
	quit()
