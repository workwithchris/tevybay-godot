extends SceneTree

const Traffic:=preload("res://ambient_traffic.gd")
func _initialize()->void:call_deferred("run")

func run()->void:
	var game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	await game.visit_region(["East Marina · Harbour Court",95.6,-17])
	for i in 10:await physics_frame
	game.job=2
	game.destination=-1
	var court=game.marina_forecourt
	if not court or game.atlas.local_walks.size()!=6 or not court.has_node("Boatshed") or not court.has_node("ServiceWorkshop"):
		push_error("Marina frontage not present")
		quit(2)
		return
	# Both lanes yield to someone at the curb, then proceed after they clear it.
	for lane in [-1,1]:
		var d:=Traffic.Driver.new()
		d.dims=Vector3(1.8,1.4,4.5)
		d.fwd=Vector2(lane,0)
		d.current=Vector2(90.1 if lane==1 else 101.1,2.0 if lane==1 else -3.0)
		if game.traffic.crossing_limit(d,Vector2(95.6,-9))>.01 or is_finite(game.traffic.crossing_limit(d,Vector2(95.6,-12))):
			push_error("Marina crossing yield did not stop and release lane "+str(lane))
			quit(2)
			return
		var idle:float=game.traffic.crossing_limit(d,Vector2(95.6,-9),Vector2.ZERO)
		var parallel:float=game.traffic.crossing_limit(d,Vector2(95.6,-9),Vector2(2,0))
		var approach:float=game.traffic.crossing_limit(d,Vector2(95.6,-9),Vector2(0,2))
		var occupied:float=game.traffic.crossing_limit(d,Vector2(95.6,-.5),Vector2.ZERO)
		if is_finite(idle) or is_finite(parallel) or approach>.01 or occupied>.01:
			push_error("Marina crossing failed intent/occupied check "+str(lane))
			quit(2)
			return
	var arrival:Array[Vector2]=[Vector2(91,-19.4),Vector2(83,-19.4),Vector2(91,-19.4),Vector2(95.6,-17),Vector2(95.6,-9.4),Vector2(95.6,7.2),Vector2(95.6,11),Vector2(96,16.9),Vector2(99,16.9),Vector2(103,16.9),Vector2(111,13),Vector2(115.4,8.2),Vector2(120,7)]
	if not await game.smoke_walk(arrival) or not game.on_dry_foot():
		quit(2)
		return
	arrival.reverse()
	if not await game.smoke_walk(arrival) or not game.on_dry_foot():
		quit(2)
		return
	if "--photo" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await game.visit_region(["East Marina · Harbour Court",95.6,-15.6])
		for i in 16:await physics_frame
		game.set_physics_process(false)
		game.player.rotation.y=PI
		game.camera.position=Vector3(106,9.7,22.8)
		game.camera.look_at(Vector3(98,1.2,-13.5))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Sunport-Port-Rebuild.jpg",.93)
		game.camera.position=Vector3(100.7,3.1,-17.4)
		game.camera.look_at(Vector3(95.6,1.0,8))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Sunport-Port-Crossing.jpg",.93)
	print("MARINA FORECOURT LIVE PASS: both traffic directions yield and release, crossed harbour-court-to-pier route both ways")
	quit()
