extends "res://tests/north_coast_land_drive.gd"

func require(ok:bool,message:String)->bool:
	if not ok:
		push_error("PINECREST LIVE LAP: "+message)
		quit(2)
	return ok

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.people.enabled=false
	game.traffic.enabled=false
	while game.warming:await process_frame
	game.coast_mission.garage_unlocked=true
	var race:Node3D=game.descent
	race.save_path="/tmp/tevy-pinecrest-live-laps.cfg"
	var award_log:Array[int]=[]
	race.paid.connect(func(award:int,_variant:String):award_log.append(award))
	var only_night:bool="--night-lap-only" in OS.get_cmdline_user_args()
	for mode in (["night"] if only_night else ["day","night"]):
		if mode=="night":
			# First run stops at the finish. Test starts the other variant at its board.
			game.entered=false
		var grid:Vector3=race.site("grid").position
		game.stream.prime(grid,2)
		await frames(9)
		grid=race.site("grid").position
		var start:Dictionary=race.site("start")
		var car:CharacterBody3D=game.sedan
		var point:Vector3=start.position
		car.position=point+Vector3.UP*.08
		car.rotation.y=float(start.yaw)
		car.velocity=Vector3.ZERO
		game.speed=0.0
		game.planar=Vector3.ZERO
		game.steering=0.0
		game.entered=true
		game.player.hide()
		game.player.collision_layer=0
		game.player.collision_mask=0
		game.player.position=car.position
		await frames(10)
		race.action(car.position,game.vehicle_state(),mode=="night")
		if not require(race.active and race.variant==mode,mode+" race not started"):return
		for gate in range(7):
			if not race.active:break
			if race.step!=gate:continue
			var target:Vector3=race.site("gate",gate).position
			if only_night and gate==4 and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("/tmp/Tevy-Pinecrest-After-Dark-Live.jpg",.94)
			if not require(await go_gate(car,target,gate),mode+" failed gate "+str(gate+1)):return
		if not require(not race.active and award_log.size()==(1 if mode=="day" or only_night else 2),mode+" race did not complete with reward"):return
		print("PINECREST INDIVIDUAL LAP PASS ",mode," ",race.elapsed," s")
	var check:=ConfigFile.new()
	if not require(award_log==([425] if only_night else [350,425]) and check.load(race.save_path)==OK,"payout and saved run"):return
	print("PINECREST LIVE PASS: rainy-night lap received $425" if only_night else "PINECREST LIVE PASS: 7 gates on day and rainy night; first-run payouts $350/$425 and saved best runs")
	game.queue_free()
	await process_frame
	quit(0)

func go_gate(car:CharacterBody3D,goal:Vector3,step:int)->bool:
	var start:=Vector2(car.position.x,car.position.z)
	var end:=Vector2(goal.x,goal.z)
	game.nav.reset()
	game.nav.update(0,start,end)
	var path:PackedVector2Array=game.nav.path.duplicate()
	if path.size()<2:path=PackedVector2Array([start,end])
	var i:=mini(1,path.size()-1)
	for j in range(1400):
		if not game.descent.active or game.descent.step!=step:
			for action in ["ahead","left","right","brake"]:Input.action_release(action)
			return true
		var now:=Vector2(car.position.x,car.position.z)
		while i<path.size()-1 and now.distance_to(path[i])<5.4:i+=1
		var aim:=path[i] if i<path.size()-1 or now.distance_to(path[i])>6.0 else end
		var d:=aim-now
		var angle:=wrapf(atan2(d.x,d.y)-car.rotation.y,-PI,PI)
		var velocity:=11.0 if absf(angle)<.26 else (5.5 if absf(angle)<.95 else 2.9)
		for action in ["ahead","left","right","brake"]:Input.action_release(action)
		if absf(game.speed)>velocity+1.1:Input.action_press("brake",.40)
		else:Input.action_press("ahead",clampf(velocity/19.0,.14,.8))
		if absf(angle)>.017: Input.action_press("left" if angle>0 else "right",clampf(absf(angle)*2.6,.08,1.0))
		await physics_frame
	for action in ["ahead","left","right","brake"]:Input.action_release(action)
	print("PINECREST FAIL GATE ",step," position ",car.position," end ",end," elapsed ",game.descent.elapsed)
	await stop()
	return false
