extends SceneTree

var game:Node3D

func _initialize()->void:call_deferred("run")

func check(ok:bool,message:String)->bool:
	if not ok:
		push_error("FIRST JOB: "+message)
		quit(2)
	return ok

func pulse(action:String)->void:
	var event:=InputEventAction.new()
	event.action=action
	event.pressed=true
	Input.parse_input_event(event)
	await physics_frame
	await physics_frame
	event=InputEventAction.new()
	event.action=action
	event.pressed=false
	Input.parse_input_event(event)
	await physics_frame
	await physics_frame

func walk(route:Array[Vector2])->bool:
	var ok:bool=await game.smoke_walk(route)
	if not ok:
		for i in game.player.get_slide_collision_count():
			var hit:KinematicCollision3D=game.player.get_slide_collision(i)
			var body:Node=hit.get_collider()
			print("FIRST JOB BLOCKER ",body.get_path() if is_instance_valid(body) else "?", " contact ",hit.get_position(), " normal ",hit.get_normal())
		for d in game.traffic.active:
			if d.body and d.body.position.distance_to(game.player.position)<10:print("FIRST JOB NEAR TRAFFIC ",d.id," ",d.body.position)
	return ok

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	if "--no-test-traffic" in OS.get_cmdline_user_args():game.traffic.enabled=false
	while game.warming:await process_frame
	for j in 14:await physics_frame
	if not check(game.job==0 and game.destination==-1 and not game.starter_panel.visible and not game.active_marker.visible,"fresh profile must start in quiet free roam"):return
	await pulse("job")
	if not check(game.job==0,"remote pickup was accepted"):return
	if not check(await walk([Vector2(16,-8.0),Vector2(3,-8.2),Vector2(-18,-8.2),Vector2(-18,-11)]),"could not walk from the opening spawn to Food Row"):return
	if not check(game.starter_panel.visible and game.starter_heading.text=="OPTIONAL DELIVERY","local Food Row invitation missing"):return
	await pulse("job")
	if not check(game.job==1 and game.destination==1 and game.starter_heading.text.contains("2 / 2"),"pickup did not advance or select Working Quay"):return
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-First-Delivery-In-Game.jpg",.94)
	if not check(await walk([Vector2(-18,-8.2),Vector2(.3,-8.9),Vector2(.3,9.1),Vector2(-2.5,9.08)]),"could not walk from Food Row to Working Quay"):return
	await pulse("job")
	if not check(game.job==2 and game.load_delivery_state()==2 and game.starter_heading.text=="DELIVERY COMPLETE","handover or save failed"):return
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-First-Delivery-Complete-In-Game.jpg",.94)
	var path:String=game.progress_path
	game.queue_free()
	await process_frame
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	if not check(game.job==2 and not game.starter_panel.visible,"completion did not survive a fresh world or onboarding resurfaced"):return
	print("FIRST JOB LIVE PASS: quiet free roam, walked both legs, normal J pickup/handover, persisted completion")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	quit(0)
