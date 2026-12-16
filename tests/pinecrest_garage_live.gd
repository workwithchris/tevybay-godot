extends SceneTree

var game: Node3D

func _initialize()->void: call_deferred("run")

func must(ok:bool,name:String)->bool:
	if not ok:
		push_error("GARAGE QA: "+name+" | "+game.atlas_notice)
		quit(2)
	return ok

func wait_ticks(n:int)->void:
	for i in n: await physics_frame

func request_service(tune:bool=false)->void:
	if tune: Input.action_press("sprint")
	Input.action_press("job")
	await wait_ticks(2)
	Input.action_release("job")
	Input.action_release("sprint")
	await wait_ticks(2)

func seat_at(point:Vector3,yaw:float)->void:
	game.stream.prime(point,2)
	await wait_ticks(4)
	var y:float=game.floor_ray(Vector2(point.x,point.z))
	game.sedan.position=Vector3(point.x,y+.12,point.z)
	game.sedan.rotation.y=yaw
	game.sedan.velocity=Vector3.ZERO
	game.planar=Vector3.ZERO
	game.steering=0
	game.speed=0.0
	game.entered=true
	game.player.hide()
	game.player.collision_layer=0
	game.player.collision_mask=0
	await wait_ticks(20)

func pull_in(goal:Vector2,radius:float)->bool:
	for i in 570:
		var delta:=goal-Vector2(game.sedan.position.x,game.sedan.position.z)
		var distance:=delta.length()
		var angle:=wrapf(atan2(delta.x,delta.y)-game.sedan.rotation.y,-PI,PI)
		for action in ["ahead","left","right","brake"]: Input.action_release(action)
		if distance<radius:
			Input.action_press("brake")
			await wait_ticks(12)
			Input.action_release("brake")
			return true
		Input.action_press("ahead",.22 if absf(angle)<.65 else .15)
		if absf(angle)>.025:
			Input.action_press("left" if angle>0 else "right",clampf(absf(angle)*2.8,.07,1.0))
		await physics_frame
	for action in ["ahead","left","right","brake"]: Input.action_release(action)
	print("TURNOUT STOP ",game.sedan.position," yaw ",game.sedan.rotation.y," goal ",goal)
	for i in game.sedan.get_slide_collision_count():print("TURNOUT COLLISION ",game.sedan.get_slide_collision(i).get_normal()," ",game.sedan.get_slide_collision(i).get_collider())
	return false

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming: await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	await seat_at(Vector3(64,0,-17),PI)
	if not must(game.sedan.is_on_floor(),"road test seat grounded"):return
	var wall:=StaticBody3D.new()
	var box:=CollisionShape3D.new()
	box.shape=BoxShape3D.new()
	box.shape.size=Vector3(3,3,.7)
	wall.add_child(box)
	game.add_child(wall)
	wall.position=game.sedan.position+Vector3(0,1.2,-13)
	Input.action_press("ahead")
	await wait_ticks(150)
	Input.action_release("ahead")
	var damaged:float=game.car_condition()
	if not must(damaged<95,"real sedan impact lowers condition"):return
	wall.queue_free()
	var origin:Vector3=game.coast_mission.site("garage").position
	if "--driveway" in OS.get_cmdline_user_args():
		await seat_at(Vector3(-55,0,-1223),2.10)
		for point in [Vector2(-49.3,-1227.0),Vector2(-46.6,-1229.85)]:
			if not must(await pull_in(point,1.0),"normal road to garage turnout steering"):return
		if not must(game.sedan.is_on_floor(),"turnout surface is grounded"):return
		print("PINECREST TURNOUT: road to pad landed ",game.sedan.position)
	else:
		await seat_at(origin,0)
	if not must(game.at_pinecrest_garage() and game.sedan.is_on_floor(),"physical service location accessible"):return
	await request_service()
	if not must("unlock" in game.atlas_notice and game.car_condition()==damaged,"garage remains locked"):return
	game.coast_mission.garage_unlocked=true
	game.coast_mission.earned=1100
	await request_service()
	if not must(game.car_condition()==100.0 and game.garage_balance()==1100,"free repair"):return
	await request_service(true)
	if not must(game.garage.tuned.has("family-sedan") and game.garage_balance()==875,"$225 tune"):return
	await request_service(true)
	if not must(game.garage_balance()==875,"no duplicate charge"):return
	var path:String=game.garage.save_path
	game.queue_free()
	await process_frame
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming: await process_frame
	if not must(game.garage.tuned.has("family-sedan") and game.garage.spent==225,"tune and debit reload"):return
	if DisplayServer.get_name()!="headless" and "--garage-frame" in OS.get_cmdline_user_args():
		game.traffic.enabled=false
		game.coast_mission.garage_unlocked=true
		game.coast_mission.earned=1100
		await seat_at(Vector3(-46.6,0,-1229.85) if "--driveway" in OS.get_cmdline_user_args() else origin,PI)
		game.sedan.set_meta("condition",damaged)
		await request_service()
		await wait_ticks(45)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Native-Pinecrest-Garage.jpg",.93)
	DirAccess.remove_absolute(path)
	print("GARAGE LIVE PASS: impact %.1f%%, real bay save gates, free service, $225 once, reload" % damaged)
	quit()
