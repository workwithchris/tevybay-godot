extends SceneTree

func _initialize()->void:call_deferred("run")

func check(ok:bool,message:String)->bool:
	if not ok:
		push_error("NCR RETRY QA: "+message)
		quit(2)
	return ok

func run()->void:
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.coast_mission.save_path=""
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	var m:Node3D=game.coast_mission
	var p:Vector3=m.site("choose").position
	await game.visit_region(["Transfer",p.x,p.z])
	for j in 30:await physics_frame
	if not check(game.flight!=null and game.courier_boat!=null,"both transfer vehicles loaded"):return
	for branch in ["helicopter","boat"]:
		m.stage="arrive"
		m.branch=branch
		m.stranded=true
		var heli:bool=branch=="helicopter"
		var ride:Node3D=game.flight if heli else game.courier_boat
		var body:Node3D=ride.craft if heli else ride.boat
		body.global_position+=Vector3(102,0,-37)
		if heli:body.global_position.y+=30
		ride.aboard=true
		game.player.position=body.global_position
		game.player.collision_layer=0
		game.player.collision_mask=0
		game.player.hide()
		await game.retry_coast_handoff()
		for j in 12:await physics_frame
		var expected:Vector3=m.ride(branch).local
		if not check(not m.stranded and m.stage=="board" and not ride.aboard,branch+" returns to board phase"):return
		if not check(game.player.is_on_floor() and game.player.collision_layer==1 and game.player.position.distance_to(expected)<21,branch+" restores player on dry land at the transfer"):return
		if not check(Vector2(body.position.x,body.position.z).distance_to(Vector2(expected.x,expected.z))<.15,branch+" returns the real vehicle to its original berth or pad"):return
		print("NORTH RETRY PASS ",branch," dry landing ",game.player.position," carrier ",body.position)
	game.queue_free()
	await process_frame
	quit(0)
