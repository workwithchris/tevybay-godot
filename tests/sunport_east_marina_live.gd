extends SceneTree

func _initialize()->void:call_deferred("run")

func run()->void:
	var game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	await game.visit_region(["Tidewalk East",76,9.45])
	for i in 10:await physics_frame
	game.job=2
	game.destination=-1
	var tidewalk=game.sunport_tidewalk
	if tidewalk.decks!=2 or game.atlas.local_walks.size()!=6:
		push_error("East Marina boardwalk or atlas is missing")
		quit(2)
		return
	if not "--photos-only" in OS.get_cmdline_user_args():
		var marina:Array[Vector2]=[Vector2(76,10.55),Vector2(80,14.6),Vector2(92,16.9),Vector2(99,16.9),Vector2(103,16.9),Vector2(111,13.0),Vector2(115.4,8.2),Vector2(120,7)]
		if not await game.smoke_walk(marina) or not game.on_dry_foot():
			push_error("East Marina landside arrival failed")
			quit(2)
			return
		var pier:Array[Vector2]=[Vector2(120,16),Vector2(120,22),Vector2(120,7)]
		if not await game.smoke_walk(pier) or not game.on_dry_foot():
			push_error("Existing East Marina ramp or pontoon is obstructed")
			quit(2)
			return
		marina.reverse()
		if not await game.smoke_walk(marina.slice(0,5)):
			quit(2)
			return
		var court:Array[Vector2]=[Vector2(100.40,18.9),Vector2(100.0,20.05),Vector2(100.40,18.9),Vector2(99,16.9)]
		if not await game.smoke_walk(court):
			push_error("East Marina court is obstructed")
			quit(2)
			return
		if not await game.smoke_walk(marina.slice(5)) or not game.on_dry_foot():
			quit(2)
			return
	if "--photo" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await game.visit_region(["East Marina",91,17])
		for i in 12:await physics_frame
		game.set_physics_process(false)
		game.player.rotation.y=PI*.5
		game.camera.position=Vector3(84,4.5,11.65)
		game.camera.look_at(Vector3(103,1.0,19.35))
		await RenderingServer.frame_post_draw
		print("DAY CAPTURE ",root.get_texture().get_image().save_jpg("/tmp/Tevy-Stone-Quay-Verified.jpg",.93))
		game.camera.position=Vector3(94,21,39)
		game.camera.look_at(Vector3(100,0,5))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-East-Marina-Overview.jpg",.92)
		game.weather.toggle_night()
		game.set_physics_process(true)
		for i in 160:await physics_frame
		game.set_physics_process(false)
		var lit:=0
		for lamp in game.art.street_lights.slots:
			if lamp.visible and (absf(lamp.position.x-92.8)<.1 or absf(lamp.position.x-103.2)<.1):lit+=1
		if lit!=2:
			push_error("East Marina lamps did not claim the existing pool")
			quit(2)
			return
		game.camera.position=Vector3(84,4.5,11.65)
		game.camera.look_at(Vector3(103,1.0,19.35))
		await RenderingServer.frame_post_draw
		print("NIGHT CAPTURE ",root.get_texture().get_image().save_jpg("/tmp/Tevy-Stone-Quay-Verified-Night.jpg",.93))
	if not "--photos-only" in OS.get_cmdline_user_args():
		print("EAST MARINA LIVE PASS: Tidewalk connection both ways, open stone court, and unchanged dock ramp and pontoon")
	quit()
